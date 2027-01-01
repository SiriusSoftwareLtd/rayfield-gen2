--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Search: a pill that takes over the tab strip and searches every page at once. The Search
-- action toggles it; while open the tab selector hides and every content tab's elements are
-- gathered into one results page, filtered as you type. Closing puts everything back exactly
-- where it was. Values ported from the RF2 design (Window.Search).

local utility = script.Parent.Parent.utility
local variables = require(utility.variables)
local constants = require(utility.constants)
local locale = require(utility.locale)
local action = require(script.Parent.action)

local search = {}

-- crossfade between the tab strip and the search pill, and the search parts fading in/out
local swapInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- resting/lit brightness for the Search action icon, matching the other topbar actions
local iconRest = 0.6
local iconLit = 0.2

-- Cache fields when search opens or the metadata changes. Keep them separate so
-- a fuzzy match can't start in one control's name and finish in another's.
local function unitFields(unit)
    local fields = {}
    local function add(text)
        if type(text) == "string" and text ~= "" then
            table.insert(fields, string.lower(text))
        end
    end

    local function localized(source)
        add(source)
        local translated = locale.resolve(source)
        if translated ~= source then
            add(translated)
        end
    end

    local function walk(element)
        if element._effectiveVisible == false then
            return
        end
        localized(element.name)
        localized(element.description)
        if type(element.aliases) == "table" then
            for _, alias in element.aliases do
                add(alias)
            end
        end
        if element.__type == "Group" then
            for _, child in element.elements do
                walk(child)
            end
        end
    end

    localized(unit.tab.name)
    walk(unit)
    return fields
end

-- For longer words, allow one missed, extra, replaced or transposed letter.
-- The first mismatch determines the only possible edit.
local function oneEdit(word, query)
    local delta = #word - #query
    if math.abs(delta) > 1 then
        return false
    end
    for i = 1, #query do
        if string.byte(word, i) ~= string.byte(query, i) then
            if delta == 1 then
                return string.sub(word, i + 1) == string.sub(query, i)
            elseif delta == -1 then
                return string.sub(word, i) == string.sub(query, i + 1)
            end
            return string.sub(word, i + 1) == string.sub(query, i + 1)
                or (
                    string.byte(word, i) == string.byte(query, i + 1)
                    and string.byte(word, i + 1) == string.byte(query, i)
                    and string.sub(word, i + 2) == string.sub(query, i + 2)
                )
        end
    end
    return true
end

-- Match characters in order, e.g. "wlkspd" in "Walk Speed".
local function matches(fields, query, characters, checkTypos)
    for _, field in fields do
        if string.find(field, query, 1, true) then
            return true
        end
        if checkTypos then
            for word in string.gmatch(field, "%a+") do
                if oneEdit(word, query) then
                    return true
                end
            end
        end
        local start = 1
        for index, character in characters do
            local _, last = string.find(field, character, start, true)
            if not last then
                break
            end
            if index == #characters then
                return true
            end
            start = last + 1
        end
    end
    return false
end

-- Every top-level element across the real content pages (the settings page and other
-- neglected tabs aren't pages you search). Sections are headers, so skip them.
local function collectUnits(window)
    local units = {}
    for _, tab in window.tabs do
        if tab.neglectSelector or tab.locked then
            continue
        end
        for _, element in tab.elements do
            if element.__type ~= "Section" then
                table.insert(units, element)
            end
        end
    end
    return units
end

-- Fade the pill's fill, stroke, shadow, icon and field in or out together.
local function setPillShown(window, shown, info)
    variables.tweenService
        :Create(window.searchPill, info, {
            BackgroundTransparency = if shown then 0.9 else 1,
        })
        :Play()
    variables.tweenService:Create(window.searchStroke, info, { Transparency = if shown then 0.85 else 1 }):Play()
    variables.tweenService:Create(window.searchShadow, info, { Transparency = if shown then 0.92 else 1 }):Play()
    variables.tweenService:Create(window.searchIcon, info, { ImageTransparency = if shown then 0.65 else 1 }):Play()
    variables.tweenService:Create(window.searchInput, info, { TextTransparency = if shown then 0.2 else 1 }):Play()
end

-- Show/hide the content tab pills as the strip swaps with the search field. The sidebar rail
-- isn't in the field's way, so it stays put and keeps showing where you were.
local function setTabsShown(window, shown, info)
    if window.layout.mode == "sidebar" then
        return
    end
    for _, tab in window.tabs do
        if not tab.neglectSelector and tab.topbarItem then
            tab:_applyVisual(
                if shown then (if window.selectedTab == tab then "selected" else "unselected") else "hidden",
                info
            )
        end
    end
end

-- Toggle each unit's visibility against the query. Empty query shows everything, so the
-- open field doubles as a browse-all-pages view.
local function applyFilter(window, query)
    query = string.lower(query or "")
    local characters = {}
    for character in string.gmatch(query, utf8.charpattern) do
        table.insert(characters, character)
    end
    local checkTypos = #query >= 5 and string.match(query, "^%a+$") ~= nil
    local anyVisible = false
    for _, entry in window._searchUnits do
        local match = entry.unit._effectiveVisible ~= false
            and (query == "" or matches(entry.fields, query, characters, checkTypos))
        entry.unit.main.Visible = match
        if entry.unit.descriptor then
            entry.unit.descriptor.main.Visible = match
        end
        anyVisible = anyVisible or match
    end
    window.searchEmpty.Visible = not anyVisible and query ~= ""
end

-- Pull every unit into the results page, remembering where each came from, and lay them out
-- grouped by page in creation order.
local function gatherUnits(window)
    window._searchUnits = {}
    local order = 0
    for _, unit in collectUnits(window) do
        order += 1
        local main = unit.main
        table.insert(window._searchUnits, {
            unit = unit,
            fields = unitFields(unit),
            homeParent = main.Parent,
            homeOrder = main.LayoutOrder,
        })

        main.LayoutOrder = order * 10
        main.Parent = window.searchPage
        main.Visible = true
        if unit.descriptor then
            unit.descriptor.main.LayoutOrder = order * 10 + 1
            unit.descriptor.main.Parent = window.searchPage
            unit.descriptor.main.Visible = unit._effectiveVisible ~= false
        end
    end
end

-- Put every unit back in the tab it came from, at its original order. Guards a unit whose
-- element was removed mid-search (its frame is gone).
local function restoreUnits(window)
    for _, entry in window._searchUnits do
        local unit = entry.unit
        if unit.main and unit.main.Parent then
            unit.main.LayoutOrder = entry.homeOrder
            unit.main.Parent = entry.homeParent
            unit.main.Visible = unit._effectiveVisible ~= false
        end
        if unit.descriptor and unit.descriptor.main and unit.descriptor.main.Parent then
            unit.descriptor.main.LayoutOrder = entry.homeOrder + 1
            unit.descriptor.main.Parent = entry.homeParent
            unit.descriptor.main.Visible = unit._effectiveVisible ~= false
        end
    end
    window._searchUnits = {}
end

-- A tab lock changes which controls belong in the results, including whole groups.
function search.regroup(window)
    if window._searching then
        restoreUnits(window)
        gatherUnits(window)
        applyFilter(window, window.searchInput.Text)
    end
end

function search.refresh(window)
    if not window._searching then
        return
    end
    for _, entry in window._searchUnits do
        entry.fields = unitFields(entry.unit)
    end
    applyFilter(window, window.searchInput.Text)
end

function search.open(window)
    -- minimised: the results page would render outside the collapsed bar and steal focus
    if window._searching or window.minimised or not window:_interactive() then
        return
    end
    for _, tab in window.tabs do
        if tab._folding then
            tab._folding:_finishFold()
        end
    end
    window._searching = true

    gatherUnits(window)
    applyFilter(window, "")
    window:_jumpTo(window.searchPage)

    -- strip swaps for the field
    setTabsShown(window, false, swapInfo)
    task.delay(swapInfo.Time, function()
        if window._searching and window.layout.mode ~= "sidebar" then
            window.tabList.Visible = false
        end
    end)

    window.searchPill.Visible = true
    setPillShown(window, true, swapInfo)
    window.searchInput:CaptureFocus()

    variables.tweenService:Create(window.searchAction.iconLabel, swapInfo, { ImageTransparency = iconLit }):Play()
end

-- config.showTabs: fade the tab strip back in (false when the caller hides the window).
-- config.jumpTo: the page to slide back to, or false to leave navigation to the caller.
function search.close(window, config)
    if not window._searching then
        return
    end
    config = config or {}
    window._searching = false

    window.searchInput.Text = ""
    window.searchInput:ReleaseFocus()
    window.searchEmpty.Visible = false

    restoreUnits(window)
    local target = if config.jumpTo == nil then window.selectedTab and window.selectedTab.tabPage else config.jumpTo
    if target then
        window:_jumpTo(target)
    end

    setPillShown(window, false, swapInfo)
    task.delay(swapInfo.Time, function()
        if not window._searching then
            window.searchPill.Visible = false
        end
    end)

    if config.showTabs then
        window.tabList.Visible = true
        setTabsShown(window, true, swapInfo)
    end

    variables.tweenService:Create(window.searchAction.iconLabel, swapInfo, { ImageTransparency = iconRest }):Play()
end

function search.toggle(window)
    if window._searching then
        search.close(window, { showTabs = true })
    else
        search.open(window)
    end
end

-- Keep the field in step with the rail: it sits over the card, so it's as wide as the card is.
function search.railWidth(window, width)
    if window.searchPill then
        window.searchPill.Size = UDim2.new(1, -(width + 30), 0, 35)
    end
end

function search.build(window)
    window._searching = false

    -- Results page: a page like a tab's, holding whatever the search gathers.
    window.searchPage = window:Create("ScrollingFrame", {
        Name = "Search",
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 68),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        LayoutOrder = 2000, -- sits after every tab page

        Parent = window.elements,
    })

    window:Create("UIListLayout", {
        Padding = UDim.new(0, 7),
        FillDirection = Enum.FillDirection.Vertical,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,

        Parent = window.searchPage,
    })

    -- under a sidebar the field floats over the top of the card rather than replacing a strip,
    -- so the results start below where it lands instead of under it
    window:Create("UIPadding", {
        PaddingTop = UDim.new(0, if window.layout.mode == "sidebar" then 53 else 10),
        PaddingBottom = UDim.new(0, 33),

        Parent = window.searchPage,
    })

    -- Empty state, floated over the content area rather than in the results list so it centres
    -- cleanly. Only shown when a query matches nothing.
    window.searchEmpty = window:Create("TextLabel", {
        Name = "NoResults",
        Text = locale.t("No results"),
        FontFace = variables.brandFont(Enum.FontWeight.Medium),
        TextSize = 15,
        TextTransparency = 0.6,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.55, 0),
        Size = UDim2.fromOffset(200, 20),
        Visible = false,
        ZIndex = 3,

        Parent = window.main,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })

    -- Search pill: takes the tab strip's row, or the head of the content card when the tabs
    -- are down the side. Ported from Window.Search.
    local sidebarLayout = window.layout.mode == "sidebar"
    -- the strip's own row in the top layout; a hair inside the card's top edge in the sidebar,
    -- where search.railWidth keeps the width in step with the rail as it collapses
    local top = if sidebarLayout then window.layout.chromeHeight + 8 else window.layout.tabStripTop + 1

    window.searchPill = window:Create("Frame", {
        Name = "SearchBar",
        AnchorPoint = Vector2.new(if sidebarLayout then 1 else 0.5, 0),
        Position = UDim2.new(if sidebarLayout then 1 else 0.5, if sidebarLayout then -15 else 0, 0, top),
        Size = UDim2.new(1, if sidebarLayout then -(window.layout.railWidth + 30) else -35, 0, 35),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 10,

        BackgroundTransparency = 1, -- shown = 0.9
        Visible = false,

        Parent = window.main,
    })

    window:Create("UICorner", {
        CornerRadius = UDim.new(1, 0),
        Parent = window.searchPill,
    })

    window.searchStroke = window:Create("UIStroke", {
        Color = Color3.fromRGB(255, 255, 255),
        Thickness = 1,

        Transparency = 1, -- shown = 0.85

        Parent = window.searchPill,
    })

    window.searchShadow = window:Create("UIShadow", {
        BlurRadius = UDim.new(0, 20),
        Color = Color3.fromRGB(255, 255, 255),
        ZIndex = -1,

        Transparency = 1, -- shown = 0.92

        Parent = window.searchPill,
    })

    window.searchIcon = window:Create("ImageLabel", {
        Image = "rbxassetid://" .. tostring(constants.icons.search),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 15, 0.5, 1),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ZIndex = 10,

        ImageTransparency = 1, -- shown = 0.65

        Parent = window.searchPill,
    }, { ImageColor3 = "ContentColor" })

    window.searchInput = window:Create("TextBox", {
        Text = "",
        PlaceholderText = locale.t("Search all pages"),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 40, 0.5, 0),
        Size = UDim2.new(1, -110, 0, 18),
        BackgroundTransparency = 1,
        TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        ClipsDescendants = true,
        ZIndex = 10,

        TextTransparency = 1, -- shown = 0.2

        Parent = window.searchPill,
    }, { TextColor3 = "ContentColor", FontFace = "Font", PlaceholderColor3 = "PlaceholderColor" })

    window:Connect(window.searchInput:GetPropertyChangedSignal("Text"), function()
        if window._searching then
            applyFilter(window, window.searchInput.Text)
        end
    end)

    -- Search action: last in the row (leftmost), toggles the field.
    window.searchAction = action.new(window, {
        name = "Search",
        icon = constants.icons.search,
        order = 4,

        callback = function()
            search.toggle(window)
        end,
    })
    -- keep the icon lit while the field is open, the way the settings cog stays lit on its page
    window.searchAction.isLit = function()
        return window._searching
    end
end

return search
