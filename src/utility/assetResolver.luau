--!strict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local network = require(script.Parent.network)
local log = require(script.Parent.log)

export type AssetId = number | string
export type AssetDownloadUrl = string
export type CacheKey = AssetId
export type ResolvedAsset = AssetId
export type AssetRequestPayload = {
    Url: string,
    Method: string,
}
local assetResolver = {
    Enum = {
        AssetDownloadUrl = {
            RobloxDownloadUrl = "https://assetdelivery.roblox.com/v1/asset/?id=%d" :: AssetDownloadUrl,
            RoProxyDownloadUrl = "https://assetdelivery.roproxy.com/v1/asset?id=%d" :: AssetDownloadUrl,
        },
    },
}
assetResolver.__index = assetResolver
assetResolver.__type = "assetResolver"
type AssetResolverState = {
    contentCache: { [CacheKey]: string }?,
    contentCacheOrder: { CacheKey }?,
    contentDownloadUrl: AssetDownloadUrl,
    pendingRequests: { [CacheKey]: { thread } },
}
export type AssetResolver = AssetResolverState & {
    resolve: (self: AssetResolver, value: unknown) -> ResolvedAsset?,
    getAssetContentFromUrl: (self: AssetResolver, url: string, cacheKey: CacheKey?, forced: boolean?) -> string?,
    getAssetContentFromId: (self: AssetResolver, id: AssetId, forced: boolean?) -> string?,
}
-- example asset ids:
--[[
rbxassetid://12187277209,
rbxassetid://12187293441
]]

-- bodies are whole pngs and ttfs, and every caller gates on isfile, so a cached body is only ever
-- re-read inside a retry loop. keep the last few for that and evict the oldest, rather than pinning
-- a session's worth of assets in memory for readers that never come back
local contentCacheLimit = 8

function assetResolver.new(useCache: boolean?, assetContentDownloadUrl: AssetDownloadUrl?): AssetResolver
    local contentCache: { [CacheKey]: string }? = if useCache then {} else nil
    local self = setmetatable(
        {
            contentCache = contentCache,
            contentCacheOrder = if useCache then {} :: { CacheKey } else nil,
            contentDownloadUrl = assetContentDownloadUrl or assetResolver.Enum.AssetDownloadUrl.RobloxDownloadUrl,
            pendingRequests = {},
        } :: AssetResolverState,
        assetResolver
    ) :: any
    return self
end

function assetResolver.resolve(_self: AssetResolver, value: unknown): ResolvedAsset?
    if type(value) == "number" then
        return value
    end

    if type(value) ~= "string" then
        return nil
    end

    if string.sub(value, 1, 11) == "rbxasset://" or string.sub(value, 1, 11) == "rbxthumb://" then
        return value
    end

    local id = tonumber(string.match(value, "^rbxassetid://(%d+)$"))
    if id then
        return id
    end

    return nil
end

-- executors disagree on response shape, so trust the body only when whatever status
-- info the executor does give us says the request actually succeeded
local function isGoodResponse(response: unknown): boolean
    if type(response) ~= "table" then
        return false
    end
    local shaped = response :: { Body: unknown, StatusCode: unknown, Success: unknown }
    local body = shaped.Body
    if type(body) ~= "string" or #body == 0 then
        return false
    end
    if type(shaped.StatusCode) == "number" then
        local statusCode = shaped.StatusCode :: number
        return statusCode >= 200 and statusCode < 300
    end
    if type(shaped.Success) == "boolean" then
        return shaped.Success :: boolean
    end
    -- no status of any kind: a shape we dont know, so we cant say the body is the asset
    return false
end

function assetResolver.getAssetContentFromUrl(
    self: AssetResolver,
    url: string,
    cacheKey: CacheKey?,
    forced: boolean?
): string?
    -- forced skips the session cache, so retry loops see fresh responses
    local contentCache = self.contentCache
    if cacheKey ~= nil and contentCache and not forced then
        local cachedContent = contentCache[cacheKey]
        if cachedContent then
            return cachedContent
        end
    end

    -- one download per key at a time; late callers wait on the first request's body
    -- instead of racing their own copy down
    local pendingRequests = self.pendingRequests
    if cacheKey ~= nil then
        local pending = pendingRequests[cacheKey]
        if pending then
            table.insert(pending, coroutine.running())
            return coroutine.yield()
        end
        pendingRequests[cacheKey] = {}
    end

    local content: string? = nil
    local requestFn = network.getRequestFn()
    if not requestFn then
        log.warn("No request function available to download asset content.")
    else
        local success, response = pcall(
            requestFn,
            {
                Url = url,
                Method = "GET",
            } :: AssetRequestPayload
        )
        if success and isGoodResponse(response) then
            local body = (response :: { Body: string }).Body
            content = body
            if cacheKey ~= nil and contentCache then
                local order = self.contentCacheOrder
                if order and contentCache[cacheKey] == nil then
                    table.insert(order, cacheKey)
                    local oldest = if #order > contentCacheLimit then table.remove(order, 1) else nil
                    if oldest ~= nil then
                        contentCache[oldest] = nil
                    end
                end
                contentCache[cacheKey] = body
            end
        elseif not forced then
            log.warn("Failed to download asset content for url: " .. tostring(url))
        end
    end

    -- resume waiters with whatever we got, nil included, and always clear the entry.
    -- plain resume, since not every runtime's task.spawn can take a thread
    if cacheKey ~= nil then
        local waiting = pendingRequests[cacheKey]
        pendingRequests[cacheKey] = nil
        if waiting then
            for _, thread in waiting do
                coroutine.resume(thread, content)
            end
        end
    end
    return content
end

function assetResolver.getAssetContentFromId(self: AssetResolver, id: AssetId, forced: boolean?): string?
    local resolvedId = self:resolve(id)
    -- we can only download content for valid asset ids
    if not resolvedId or type(resolvedId) ~= "number" then
        log.warn("Invalid asset id: " .. tostring(resolvedId))
        return nil
    end

    local downloadUrl = string.format(self.contentDownloadUrl, resolvedId)
    return self:getAssetContentFromUrl(downloadUrl, resolvedId, forced)
end

return assetResolver
