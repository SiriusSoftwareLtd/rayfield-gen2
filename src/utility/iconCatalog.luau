--!strict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local catalog = {}
local providers: { [string]: string } = { l = "lucide", p = "phosphor", t = "tabler", f = "fluent" }
local codes: { [string]: string } = { lucide = "l", phosphor = "p", ph = "p", tabler = "t", fluent = "f" }
local order = { "l", "p", "t", "f" }
local aliases: { [string]: string } = {
    discord = "brand-discord",
    github = "brand-github",
    youtube = "brand-youtube",
    twitter = "brand-twitter",
    instagram = "brand-instagram",
    facebook = "brand-facebook",
    tiktok = "brand-tiktok",
    twitch = "brand-twitch",
    spotify = "brand-spotify",
}
type Loader = (string) -> string?

function catalog.isProvider(name: string): boolean
    return codes[name] ~= nil
end

function catalog.normalize(name: string): string
    local spaced = name:gsub("(%l)(%u)", "%1-%2"):gsub("(%u)(%u%l)", "%1-%2")
    return (spaced:lower():gsub("[ _%-]+", "-"):gsub("^%-", ""):gsub("%-$", ""))
end

-- One insertion, deletion, substitution or adjacent transposition.
local function near(a: string, b: string): boolean
    if math.abs(#a - #b) > 1 then
        return false
    end
    if #a > #b then
        a, b = b, a
    end
    local i = 1
    while i <= #a and a:byte(i) == b:byte(i) do
        i += 1
    end
    if #a ~= #b then
        return a:sub(i) == b:sub(i + 1)
    end
    return a:sub(i + 1) == b:sub(i + 1)
        or (a:byte(i) == b:byte(i + 1) and a:byte(i + 1) == b:byte(i) and a:sub(i + 2) == b:sub(i + 2))
end

local function exact(index: string, code: string?, name: string): string?
    if code then
        return if index:find("\n" .. code .. name .. "\n", 1, true) then providers[code] .. "/" .. name else nil
    end
    for _, id in order do
        if index:find("\n" .. id .. name .. "\n", 1, true) then
            return providers[id] .. "/" .. name
        end
    end
    return nil
end

-- The first letter selects one small index. Exact lookups scan the raw bytes
-- without allocating a Lua table for each of the 40,000 names.
function catalog.find(provider: string, name: string, load: Loader): string?
    local code = codes[provider]
    if provider ~= "" and not code then
        return nil
    end
    if not name:match("^[a-z0-9][a-z0-9%-]*$") or #name > 72 then
        return nil
    end
    local index = load(name:sub(1, 1))
    if not index then
        return nil
    end
    local match = exact(index, code, name)
    if match then
        return match
    end

    if not code or code == "t" then
        local alias = aliases[name]
        if alias then
            local brands = load("b")
            return if brands then exact(brands, "t", alias) else nil
        end
    end
    if not code or code == "f" then
        local base, style = name:match("^(.*)%-(%a+)$")
        if style ~= "filled" and style ~= "regular" and style ~= "light" then
            base, style = name, "regular"
        end
        for _, size in { "20", "24", "16", "32", "28", "48", "12", "10" } do
            local fluent = exact(index, "f", (base :: string) .. "-" .. size .. "-" .. (style :: string))
            if fluent then
                return fluent
            end
        end
    end

    local key = name:gsub("%-", "")
    local candidate, spelling = nil, nil
    local ambiguous = false
    for _, length in { #key, #key - 1, #key + 1 } do
        local _, first = index:find("\n#" .. length .. "\n", 1, true)
        if not first then
            continue
        end
        local last = index:find("#", first + 1, true) or (#index + 1)
        for id, icon in index:sub(first, last - 1):gmatch("\n([lptf])([a-z0-9%-]+)") do
            if not id or not icon or (code and code ~= id) then
                continue
            end
            local compact = icon:gsub("%-", "")
            if compact == key then
                return providers[id] .. "/" .. icon
            end
            if #key >= 4 and near(compact, key) then
                if not candidate then
                    candidate, spelling = providers[id] .. "/" .. icon, compact
                elseif compact ~= spelling then
                    ambiguous = true
                end
            end
        end
        if #key < 4 or ambiguous then
            break
        end
    end
    return if ambiguous then nil else candidate
end

return catalog
