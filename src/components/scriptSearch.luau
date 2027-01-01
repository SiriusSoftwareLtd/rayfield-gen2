--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Script search: a topbar action that opens RoScripts' script search. The popout itself is the
-- shared scriptsearch.lua module (the same one Gen1 loads), fetched and compiled on the first
-- click, then kept for the window's life and destroyed with it.
--
-- Off when the window sets disableScriptSearch, getgenv().RAYFIELD_SCRIPT_SEARCH is false, in
-- secure mode, in Studio, or without a request function. getgenv().RAYFIELD_SCRIPT_SEARCH = true
-- turns it on; otherwise SIA's config share "scripts" (0..1) decides per player, and with SIA off
-- for the run the action never appears.

local utility = script.Parent.Parent.utility
local variables = require(utility.variables)
local network = require(utility.network)
local constants = require(utility.constants)
local action = require(script.Parent.action)
local imageCache = require(utility.imageCache)

local scriptSearch = {}

-- The Rayfield commit that has scriptsearch.lua.
local SCRIPTSEARCH_COMMIT = "93a15484026fa46151d5ad9003c734fcff9303f3"
scriptSearch.URL = "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/"
    .. SCRIPTSEARCH_COMMIT
    .. "/scriptsearch.lua"

local CLIENT = "rayfield-gen2"
-- Central Icons "IconScript" (outline), assets/IconScript.png at this commit. Until it's cached, or
-- without getcustomasset, the action shows Lucide's scroll-text.
local ICON = "lucide:scroll-text"
local ICON_FILE = "IconScript.png"
local ICON_COMMIT = "da17436fe4cb121703d7be5f9624133d24fc02c8"
local iconRest = 0.6

-- ── Pure helpers (tested in tests/components/scriptSearch.spec.luau) ────────────────────────

-- The player's place in the rollout, 0 <= b < 1, the same on every run and in Gen1.
function scriptSearch.bucket(userId)
    local h = 0
    local key = "rs-search:" .. tostring(userId)
    for i = 1, #key do
        h = (h * 31 + string.byte(key, i)) % 4294967296
    end
    return (h % 10000) / 10000
end

-- "on", "off" or "ab" (decided by SIA's share). flag is getgenv().RAYFIELD_SCRIPT_SEARCH.
function scriptSearch.gate(opts)
    if opts.disabled or opts.flag == false then
        return "off"
    end
    if opts.secure or opts.studio or not opts.hasRequest then
        return "off"
    end
    if opts.flag == true then
        return "on"
    end
    return "ab"
end

-- Fetches and compiles the shared module. Returns the ScriptSearch table or nil. Tests swap it.
function scriptSearch.load(request)
    local ok, res = pcall(request, { Url = scriptSearch.URL, Method = "GET" })
    local body = ok and type(res) == "table" and tonumber(res.StatusCode) == 200 and res.Body
    if type(body) ~= "string" or body == "" then
        return nil
    end
    local compile = getfenv().loadstring or loadstring
    local loaded, module = pcall(function()
        return assert(compile(body))()
    end)
    if loaded and type(module) == "table" and type(module.new) == "function" then
        return module
    end
    return nil
end

-- The handle, built on first use. Yields while the module downloads.
local function handleFor(window)
    if window._scriptsHandle then
        return window._scriptsHandle
    end
    local module = scriptSearch.load(window._scriptsRequest)
    if not module or window.unloaded then
        return nil
    end
    local ok, handle = pcall(module.new, {
        client = CLIENT,
        parent = window.screenGui.Parent,
        displayOrder = constants.displayOrder.window + 1,
        notify = function(title, body)
            window:Notify({ title = title, content = body })
        end,
        track = function(name)
            if window._sia then
                window._sia:track(name)
            end
        end,
    })
    if not ok or type(handle) ~= "table" then
        return nil
    end
    window._scriptsHandle = handle
    return handle
end

function scriptSearch.toggle(window)
    if window.unloaded or window._scriptsLoading then
        return
    end
    if window._scriptsHandle then
        window._scriptsHandle:toggle()
        return
    end
    window._scriptsLoading = true
    task.spawn(function()
        local handle = handleFor(window)
        window._scriptsLoading = false
        if handle then
            handle:toggle()
        elseif not window.unloaded then
            window:Notify({ title = "RoScripts", content = "Unable to load script search" })
        end
    end)
end

-- Closes the popout when it's open (the window hiding or minimising).
function scriptSearch.close(window)
    local handle = window._scriptsHandle
    if handle and handle:isOpen() then
        pcall(handle.close, handle)
    end
end

-- The handle lives outside the window's instances, so Unload destroys it here.
function scriptSearch.destroy(window)
    local handle = window._scriptsHandle
    window._scriptsHandle = nil
    if handle then
        pcall(handle.destroy, handle)
    end
end

-- The action. request is the executor's request function.
function scriptSearch.attach(window, request)
    if window.scriptsAction or window.unloaded then
        return
    end
    window._scriptSearch = scriptSearch
    window._scriptsRequest = request

    -- Last in the row (leftmost), beside Search.
    window.scriptsAction = action.new(window, {
        name = "Scripts",
        icon = ICON,
        order = 5,
        callback = function()
            scriptSearch.toggle(window)
        end,
    })
    window.scriptsAction.isLit = function()
        local handle = window._scriptsHandle
        return handle ~= nil and handle:isOpen()
    end
    task.spawn(function()
        local uri = imageCache.pinned(ICON_FILE, ICON_COMMIT)
        local current = window.scriptsAction
        if uri and current and not window.unloaded and current.iconLabel.Parent then
            current.iconLabel.Image = uri
        end
    end)
    if window._sia then
        window._sia:track("roscripts_shown")
    end
    -- built after the window may already be up: the reveal that paints the others has passed
    if window:_settled() then
        window.scriptsAction.iconLabel.ImageTransparency = iconRest
    end
end

-- Decide and, when the player is in, attach. Runs once per window.
function scriptSearch.start(window, properties)
    properties = properties or {}
    local flag
    pcall(function()
        flag = getgenv().RAYFIELD_SCRIPT_SEARCH
    end)
    local request = network.getRequestFn(getfenv())
    local decision = scriptSearch.gate({
        disabled = properties.disableScriptSearch == true or properties.DisableScriptSearch == true,
        flag = flag,
        secure = variables.secureMode,
        studio = variables.runService:IsStudio(),
        hasRequest = request ~= nil,
    })
    if decision == "off" then
        return
    end
    if decision == "on" then
        scriptSearch.attach(window, request)
        return
    end
    local sia = window._sia
    if not sia then
        return -- SIA off for this run: no share to read, no action
    end
    task.spawn(function()
        local userId
        pcall(function()
            userId = game:GetService("Players").LocalPlayer.UserId
        end)
        if not userId then
            return
        end
        for _ = 1, 60 do
            if window.unloaded then
                return
            end
            local cfg, settled = sia:config()
            if cfg then
                if scriptSearch.bucket(userId) < (tonumber(cfg.scripts) or 0) then
                    scriptSearch.attach(window, request)
                end
                return
            elseif settled then
                return
            end
            task.wait(0.25)
        end
    end)
end

return scriptSearch
