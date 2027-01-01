--!strict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local imageCache = require(script.Parent.imageCache)
local variables = require(script.Parent.variables)

type AvatarCallback = imageCache.AvatarCallback
type PreloadCallback = imageCache.PreloadCallback

local constants = require(script.Parent.constants)
local catalog = require(script.Parent.iconCatalog)
local image = {}

type Pack = { [string]: string }
local builtins: Pack = {}
for name, id in constants.icons do
    builtins[name :: string] = tostring(id) .. ".png"
end
local packs: { [string]: Pack } = { rayfield = builtins }

-- Registered providers use local PNGs and never replace a built-in pack.
function image.registerIcons(provider: string, icons: Pack)
    provider = provider:lower()
    assert(
        provider:match("^[%w_%-]+$") and provider ~= "rayfield" and not catalog.isProvider(provider),
        "Invalid or reserved icon provider"
    )
    local pack: Pack = {}
    for name, value in icons do
        assert(type(name) == "string" and name:match("^[%w_%-]+$"), "Invalid icon name")
        assert(
            type(value) == "string" and value:match("^[%w_%-][%w_%.%-/ ]*%.png$") and not value:find("..", 1, true),
            "Expected a relative PNG path"
        )
        pack[name] = value
    end
    packs[provider] = pack
end

local function named(value: unknown): (string?, string?)
    if type(value) ~= "string" or #value > 120 or value == "" then
        return nil, nil
    end
    local provider, name = value:match("^%s*([%w_%-]+):%s*([%w_%- ]+)%s*$")
    if provider and name then
        provider = provider:lower()
        local pack = packs[provider]
        if pack then
            return provider, pack[name]
        end
        if not catalog.isProvider(provider) then
            return provider, nil
        end
    elseif value:match("^[%w_%- ]+$") and not tonumber(value) then
        provider, name = "", value
    else
        return nil, nil
    end
    return provider, catalog.normalize(name :: string)
end

local function resolveNamed(provider: string, file: string): string?
    if provider == "" or catalog.isProvider(provider) then
        return imageCache.provider(provider, file)
    end
    return imageCache.named(file, provider == "rayfield")
end

type Requests = { [string]: string }
local requests: { [Instance]: Requests } = setmetatable({}, { __mode = "k" }) :: any

image.rewrites = imageCache.rewrites
image.onBlock = nil :: ((unknown) -> ())?

-- images that resolve blank in secure mode (their icon isnt cached yet) register here, so the real
-- texture can be dropped in once the background download lands instead of leaving a blank. keyed by
-- instance so re-assigning the same icon cant stack up, and weakly so a destroyed one isnt pinned
type PendingProperties = { [string]: boolean }

image.pending = {} :: { [number]: { [Instance]: PendingProperties } }

-- once preload settles nothing else will ever land, so theres nothing left worth tracking
local settled = false

local imageProperties: { [string]: boolean } = {
    Image = true,
    HoverImage = true,
    PressedImage = true,
}

local function idOf(value: unknown): number?
    if type(value) == "number" then
        return value
    elseif type(value) == "string" then
        return tonumber(string.match(value, "^rbxassetid://(%d+)$"))
    end
    return nil
end

local function blocked(value: unknown): string
    if image.onBlock then
        image.onBlock(value)
    end
    return ""
end

function image.preload(onSettled: PreloadCallback?): (boolean, number)
    settled = false
    return imageCache.preload(function(failed)
        -- everything that cached has already rebound through onCached, and everything else never
        -- will, so drop whats left and stop tracking rather than growing all session
        settled = true
        table.clear(image.pending)
        if onSettled then
            onSettled(failed)
        end
    end)
end

function image.avatar(userId: number, onReady: AvatarCallback?): string
    if not variables.secureMode then
        return `rbxthumb://type=AvatarHeadShot&id={userId}&w=48&h=48`
    end

    return imageCache.avatar(userId, onReady)
end

function image.assign(instance: Instance, property: string, value: unknown)
    local target = instance :: any
    if not imageProperties[property] then
        target[property] = value
        return
    end
    local pending = requests[instance]
    if pending then
        pending[property] = nil
    end
    -- A late download must never replace a newer assignment, including a cleared icon.
    if not settled then
        for _, waiting in image.pending do
            local properties = waiting[instance]
            if properties then
                properties[property] = nil
            end
        end
    end
    local provider, file = named(value)
    if provider then
        target[property] = ""
        if not file or type(getfenv().getcustomasset) ~= "function" then
            return
        end
        local active: Requests = pending or {}
        requests[instance] = active
        active[property] = value :: string
        task.spawn(function()
            local uri = resolveNamed(provider, file)
            if active[property] == value then
                active[property] = nil
                if uri then
                    target[property] = uri
                end
            end
        end)
        return
    end
    target[property] = image.resolve(value)
    -- in secure mode an un-cached icon resolves blank; remember it so it appears once cached
    if variables.secureMode and not settled then
        local id = idOf(value)
        if id and not image.rewrites[id] then
            local waiting = image.pending[id]
            if not waiting then
                waiting = setmetatable({}, { __mode = "k" }) :: any
                image.pending[id] = waiting
            end
            local properties = waiting[instance]
            if not properties then
                properties = {}
                waiting[instance] = properties
            end
            properties[property] = true
        end
    end
end

-- imageCache calls this when a background icon download lands: drop the real texture into every
-- instance that resolved blank waiting for it
imageCache.onCached = function(id: number)
    local waiting = image.pending[id]
    if not waiting then
        return
    end
    local uri = image.rewrites[id]
    if uri then
        for instance, properties in waiting do
            if instance.Parent then
                local target = instance :: any
                for property in properties do
                    target[property] = uri
                end
            end
        end
    end
    image.pending[id] = nil
end

function image.resolve(value: unknown): string
    local provider, file = named(value)
    if provider then
        if not file then
            return ""
        end
        return resolveNamed(provider, file) or ""
    end
    if value == nil or value == 0 or value == "" then
        return ""
    end

    if type(value) == "string" then
        if string.sub(value, 1, 11) == "rbxasset://" then
            return value
        end
        if string.sub(value, 1, 11) == "rbxthumb://" then
            return if variables.secureMode then blocked(value) else value
        end
    end

    local id: number? = nil
    if type(value) == "number" then
        id = value
    elseif type(value) == "string" then
        id = tonumber(string.match(value, "^rbxassetid://(%d+)$"))
    end

    local rewrite = if id then image.rewrites[id] else nil
    if rewrite then
        return rewrite
    end

    if variables.secureMode then
        return blocked(value)
    end

    if type(value) == "number" then
        return "rbxassetid://" .. value
    end
    if type(value) == "string" then
        return value
    end

    return blocked(value)
end

return image
