--!strict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local filesystem = require(script.Parent.filesystem)
local path = require(script.Parent.path)
local variables = require(script.Parent.variables)
local constants = require(script.Parent.constants)

export type RewriteMap = { [number]: string }
export type CacheSettledCallback = (failed: number) -> ()
export type PreloadCallback = CacheSettledCallback
export type AvatarCallback = (uri: string) -> ()
export type OnCachedCallback = (id: number) -> ()
export type ThumbnailEntry = {
    state: string?,
    imageUrl: string?,
}
export type ThumbnailResponse = {
    data: { ThumbnailEntry }?,
}
local imageCache = {}

local cacheRoot = variables.fileSystemManager:getRootFolder()
local cacheFolder = variables.fileSystemManager:getAssetsFolder()
local assetResolver = variables.assetResolver

-- raw host, not the /blob/ page: that 302s and executors that dont follow redirects
-- would cache the redirect body instead of the png
local assetBase = "https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/main/assets/"
-- Pin the named pack so preview builds can load the same files as releases.
local namedBase =
    "https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/58eb42c957a34cdf9357f2a7a26fb5467762a531/assets/"
local headshotPx = 48
local thumbEndpoint =
    "https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=%d&size=%dx%d&format=Png&isCircular=false"

local manifest: { [number]: string } = {}
for _, id in constants.icons do
    local iconId = id :: number
    manifest[iconId] = assetBase .. tostring(iconId) .. ".png"
end
local manifestSize = 0
for _ in manifest do
    manifestSize += 1
end

imageCache.rewrites = {} :: RewriteMap
imageCache.onCached = nil :: OnCachedCallback? -- image sets this to rebind blank instances when a background download lands

local pngMagic = "\137PNG\r\n\26\n"

local function cacheFile(filePath: string, url: string): string?
    -- no custom assets or no file API means nothing can be cached at all
    if type(getfenv().getcustomasset) ~= "function" or typeof(filesystem.isfile) ~= "function" then
        return nil
    end
    if not filesystem.isfile(filePath) then
        pcall(filesystem.ensureFolder, cacheRoot)
        pcall(filesystem.ensureFolder, cacheFolder)
        -- A rejected response may still be in the resolver cache. Retry from the source.
        local body = assetResolver:getAssetContentFromUrl(url, filePath, true)
        -- never write a non-png body (error page, redirect html) to disk; a poisoned
        -- cache file would shadow the real asset on every later session
        if not body or string.sub(body, 1, 8) ~= pngMagic then
            return nil
        end
        if not pcall(filesystem.writefile, filePath, body) then
            return nil
        end
    end
    local ok, uri = pcall(getfenv().getcustomasset, filePath)
    return if ok and type(uri) == "string" then uri else nil
end

-- The catalogue and the PNGs are pinned together. A new revision gets its own
-- cache namespace, so an older index can never select files from a newer pack.
local revision = "36050844b99dc1a05cb788685dd700d3c771385e"
local base = "https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/" .. revision .. "/"
local prefix = "icons-" .. revision:sub(1, 10) .. "-"
local catalog = require(script.Parent.iconCatalog)
local pending: { [string]: { thread } } = {}
local ready: { [string]: string } = {}

-- Share the whole operation, including the disk write and getcustomasset call.
local function once(key: string, resolve: () -> string?): string?
    if ready[key] then
        return ready[key]
    end
    local waiting = pending[key]
    if waiting then
        table.insert(waiting, coroutine.running())
        return coroutine.yield()
    end
    local queue: { thread } = {}
    pending[key] = queue
    local ok, result = pcall(resolve)
    local value = if ok and type(result) == "string" and result ~= "" then result else nil
    if value then
        ready[key] = value
    end
    pending[key] = nil
    for _, caller in queue do
        coroutine.resume(caller, value)
    end
    return value
end

local function validIndex(body: unknown, initial: string): boolean
    if type(body) ~= "string" or #body > 200000 then
        return false
    end
    local _, offset, size = body:find("^RF2 " .. initial .. " (%d+)\n")
    return offset ~= nil and size ~= nil and tonumber(size) == #body - offset and body:sub(-1) == "\n"
end

local function loadIndex(initial: string): string?
    if not initial:match("^[a-z123]$") then
        return nil
    end
    return once("index:" .. initial, function()
        local file = path.join(cacheFolder, prefix .. initial .. ".txt")
        if filesystem.isfile(file) then
            local ok, data = pcall(filesystem.readfile, file)
            if ok and validIndex(data, initial) then
                return data
            end
        end
        local data = assetResolver:getAssetContentFromUrl(base .. "index/" .. initial .. ".txt", nil, false)
        if not data or not validIndex(data, initial) then
            return nil
        end
        pcall(filesystem.ensureFolder, cacheRoot)
        pcall(filesystem.ensureFolder, cacheFolder)
        pcall(filesystem.writefile, file, data)
        return data
    end)
end

function imageCache.provider(provider: string, name: string): string?
    if type(getfenv().getcustomasset) ~= "function" or typeof(filesystem.isfile) ~= "function" then
        return nil
    end
    return once("query:" .. provider .. ":" .. name, function()
        local found = catalog.find(provider, name, loadIndex)
        if not found then
            return nil
        end
        local pack, icon = found:match("^([a-z]+)/([a-z0-9%-]+)$")
        if not pack or not icon then
            return nil
        end
        local file = path.join(cacheFolder, prefix .. pack .. "-" .. icon .. ".png")
        return once(file, function()
            return cacheFile(file, base .. "assets/" .. pack .. "/" .. icon:sub(1, 1) .. "/i-" .. icon .. ".png")
        end)
    end)
end

-- Both hosted and local named icons require getcustomasset in every mode.
local namedUris: { [string]: string } = {}
function imageCache.named(file: string, builtin: boolean): string?
    local getAsset = getfenv().getcustomasset
    if type(getAsset) ~= "function" then
        return nil
    end
    local location = if builtin then path.join(cacheFolder, file) else file
    if namedUris[location] then
        return namedUris[location]
    end
    local ok, uri = pcall(function()
        if builtin then
            return cacheFile(location, namedBase .. file)
        end
        return getAsset(location)
    end)
    if ok and type(uri) == "string" and uri ~= "" then
        namedUris[location] = uri
        return uri
    end
    return nil
end

-- One PNG from this repo at a pinned commit (a file added after the named pack's pin), cached on
-- disk and returned as a getcustomasset uri. Nil without getcustomasset or file access, or when
-- the download isn't a PNG.
local pinnedUris: { [string]: string } = {}
function imageCache.pinned(file: string, commit: string): string?
    local key = commit .. "/" .. file
    if pinnedUris[key] then
        return pinnedUris[key]
    end
    local ok, uri = pcall(function()
        return cacheFile(
            path.join(cacheFolder, "pin-" .. commit:sub(1, 10) .. "-" .. file),
            "https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/" .. commit .. "/assets/" .. file
        )
    end)
    if ok and type(uri) == "string" and uri ~= "" then
        pinnedUris[key] = uri
        return uri
    end
    return nil
end

local function avatarPath(userId: number): string
    return path.join(cacheFolder, "avatar_" .. tostring(userId) .. ".png")
end

local function decodeThumbnailUrl(body: string): string?
    local decodeOk, parsed = pcall(function()
        return variables.httpService:JSONDecode(body)
    end)
    if not decodeOk or type(parsed) ~= "table" then
        return nil
    end

    local data = (parsed :: ThumbnailResponse).data
    if type(data) ~= "table" then
        return nil
    end

    local entry = data[1]
    if type(entry) ~= "table" then
        return nil
    end

    local thumbnail = entry :: ThumbnailEntry
    if thumbnail.state == "Completed" and type(thumbnail.imageUrl) == "string" then
        return thumbnail.imageUrl
    end

    return nil
end

local function fetchAvatar(userId: number): string?
    local cdnUrl: string? = nil
    for attempt = 1, 4 do
        -- retries must bypass the session cache or a cached "Pending" response wins forever
        local body = assetResolver:getAssetContentFromUrl(
            string.format(thumbEndpoint, userId, headshotPx, headshotPx),
            "avatar:" .. tostring(userId),
            attempt > 1
        )
        if body then
            local imageUrl = decodeThumbnailUrl(body)
            if imageUrl then
                cdnUrl = imageUrl
                break
            end
        end
        if attempt < 4 then
            task.wait(0.3)
        end
    end
    if not cdnUrl then
        return nil
    end

    return cacheFile(avatarPath(userId), cdnUrl)
end

-- one fetch pipeline per user, and a miss is remembered for the session so the same
-- broken avatar doesnt re-burn the retry loop on every call
local pendingAvatars: { [number]: { AvatarCallback } } = {}
local failedAvatars: { [number]: boolean } = {}

-- onSettled(failed) fires once every background download has finished, with the count that never
-- cached (a genuine failure), so callers can surface it without spamming per-icon.
function imageCache.preload(onSettled: PreloadCallback?): (boolean, number)
    local env = getfenv()
    if type(env.getcustomasset) ~= "function" or typeof(filesystem.isfile) ~= "function" then
        if onSettled then
            -- defer so a caller that assigns state right after calling preload still sees this
            task.defer(onSettled, manifestSize)
        end
        return false, manifestSize
    end

    local rewrites = imageCache.rewrites
    table.clear(rewrites) -- drop stale entries before remapping (no-op on the fixed built-in manifest)

    local function settle()
        if not onSettled then
            return
        end
        local failed = 0
        for id in manifest do
            if not rewrites[id] then
                failed += 1
            end
        end
        onSettled(failed)
    end

    local pending, missing = 0, 0
    local spawning = true -- keep a synchronously-finishing download from settling mid-loop
    for id, url in manifest do
        local filePath = path.join(cacheFolder, tostring(id) .. ".png")
        local uri: string? = nil
        if filesystem.isfile(filePath) then
            local ok, res = pcall(env.getcustomasset, filePath)
            uri = if ok and type(res) == "string" then res else nil
        end
        if uri then
            -- already on disk from a past session: use it right away
            rewrites[id] = uri
        else
            -- not cached yet: fetch it in the background and swap it in once it lands
            missing += 1
            pending += 1
            task.spawn(function()
                local cached = cacheFile(filePath, url)
                if cached then
                    rewrites[id] = cached
                    if imageCache.onCached then
                        -- a throw in here would strand the counter and settle would never fire
                        pcall(imageCache.onCached, id)
                    end
                end
                pending -= 1
                if pending == 0 and not spawning then
                    settle()
                end
            end)
        end
    end

    spawning = false
    if pending == 0 then
        settle()
    end

    return missing == 0, missing
end

function imageCache.avatar(userId: unknown, onReady: AvatarCallback?): string
    if type(userId) ~= "number" then
        return ""
    end

    -- no file API means no local avatar cache; secure mode just goes without the headshot
    if typeof(filesystem.isfile) ~= "function" then
        return ""
    end

    local filePath = avatarPath(userId)
    if filesystem.isfile(filePath) then
        local ok, uri = pcall(getfenv().getcustomasset, filePath)
        if ok and type(uri) == "string" then
            return uri
        end
    end

    -- this user already failed this session; dont spend another retry loop on them
    if failedAvatars[userId] then
        return ""
    end

    -- a fetch already in flight for this user takes our callback along instead of
    -- racing a duplicate pipeline
    local waiting = pendingAvatars[userId]
    if waiting then
        if onReady then
            table.insert(waiting, onReady)
        end
        return ""
    end

    if onReady then
        pendingAvatars[userId] = { onReady }
        task.spawn(function()
            local uri = fetchAvatar(userId)
            local callbacks = pendingAvatars[userId]
            pendingAvatars[userId] = nil
            if not uri then
                failedAvatars[userId] = true
                return
            end
            if callbacks then
                for _, callback in callbacks do
                    -- one bad callback must not starve the rest
                    pcall(callback, uri)
                end
            end
        end)
    end

    return ""
end

return imageCache
