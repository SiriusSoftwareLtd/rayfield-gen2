local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rayfield = require(ReplicatedStorage.Rayfield)

-- Let the viewport settle before opening, so the window fits to the full screen size.
task.wait(2)

-- Localization. Keys are the English source strings exactly as they read in the UI. A partial table
-- is fine, anything left out stays in English. German is added at runtime to show that path too.
local translations = {
    fr = {
        ["Gameplay"] = "Jeu",
        ["Interface"] = "Interface",
        ["Auto Sprint"] = "Sprint auto",
        ["Reduced Motion"] = "Animations réduites",
        ["Field of View"] = "Champ de vision",
        ["Player Name"] = "Nom du joueur",
    },
    es = {
        ["Gameplay"] = "Juego",
        ["Interface"] = "Interfaz",
        ["Auto Sprint"] = "Sprint automático",
        ["Reduced Motion"] = "Movimiento reducido",
        ["Field of View"] = "Campo de visión",
        ["Player Name"] = "Nombre del jugador",
    },
}

local window = Rayfield:CreateWindow({
    name = "Rayfield",
    -- Uptime monitoring: pings your Sentivel heartbeat while the window is open. Skipped in Studio.
    -- See https://docs.sirius.menu/rayfield-gen2/heartbeat
    -- heartbeat = "https://www.sentivel.com/api/heartbeat/<your token>",
    subtitle = "1.3.0 preview",
    translations = translations,
    sidebarLayout = true, -- flip this for tabs across the top instead of down the left
    configuration = {
        autoSave = true,
        autoLoad = true,
        fileName = "ExampleConfigFile",
    },
})

-- Rail sections group the tabs under them. Sidebar layout only - on the top strip they do
-- nothing. This one heads the list, so it carries no space above it.
window:CreateSection({ name = "General" })

-- Studio prototypes built with CreateCustom. These are local to this example.
local function mountPreview(window)
    local input = game:GetService("UserInputService")
    local http = game:GetService("HttpService")
    local tween = game:GetService("TweenService")
    local rgb = Color3.fromRGB
    local white, muted, green = rgb(244, 244, 245), rgb(166, 166, 170), rgb(91, 232, 185)
    local function box(parent, kind, x, y, w, h, bg, r, z)
        local o = Instance.new(kind)
        o.BorderSizePixel = 0
        o.BackgroundTransparency = if bg then 0 else 1
        if bg then
            o.BackgroundColor3 = bg
        end
        o.Position = UDim2.new(if x < 0 then 1 else 0, x, 0, y)
        o.Size = UDim2.new(if w <= 0 then 1 else 0, w, 0, h)
        o.ZIndex = z or parent.ZIndex + 1
        if r then
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, r)
            corner.Parent = o
        end
        o.Parent = parent
        return o
    end
    local function text(parent, kind, title, x, y, w, h, size, color, center, bg, r, z)
        local o = box(parent, kind, x, y, w, h, bg, r, z)
        o.Text = title
        o.Font = Enum.Font.GothamMedium
        o.TextSize = size
        o.TextColor3 = color or white
        o.TextXAlignment = if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
        o.TextTruncate = Enum.TextTruncate.AtEnd
        if kind == "TextBox" then
            o.ClearTextOnFocus = false
            o.PlaceholderColor3 = muted
        end
        return o
    end
    local function button(p, ...)
        return text(p, "TextButton", ...)
    end
    local function caption(p, ...)
        return text(p, "TextLabel", ...)
    end
    local function animate(o, props)
        tween
            :Create(
                o,
                TweenInfo.new(
                    if window.settings.reducedMotion then 0 else 0.22,
                    Enum.EasingStyle.Quart,
                    Enum.EasingDirection.Out
                ),
                props
            )
            :Play()
    end
    local drag
    local function draggable(o, start)
        o.Active = true
        o.InputBegan:Connect(function(i)
            if
                drag
                or (i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch)
            then
                return
            end
            local move, finish = start()
            if move then
                drag = { finger = i, origin = i.Position, move = move, finish = finish }
            end
        end)
    end
    window:Connect(input.InputChanged, function(i)
        if
            drag
            and (
                i == drag.finger
                or (
                    drag.finger.UserInputType == Enum.UserInputType.MouseButton1
                    and i.UserInputType == Enum.UserInputType.MouseMovement
                )
            )
        then
            drag.move(i.Position - drag.origin)
        end
    end)
    local function stop(cancel)
        local d = drag
        drag = nil
        if d and d.finish then
            d.finish(cancel)
        end
    end
    window:Connect(input.InputEnded, function(i)
        if
            drag
            and (
                i == drag.finger
                or (
                    drag.finger.UserInputType == Enum.UserInputType.MouseButton1
                    and i.UserInputType == Enum.UserInputType.MouseButton1
                )
            )
        then
            stop(i.UserInputState == Enum.UserInputState.Cancel)
        end
    end)
    window:Connect(input.WindowFocusReleased, function()
        stop(true)
    end)
    local inventory = window:CreateTab({ name = "Inventory", icon = 125823673784681 })
    inventory:CreateSection({ name = "Loot" })
    local defaults = {
        { Name = "Mythic Chest", Value = "Keep" },
        { Name = "Gold Coin", Value = "Sell" },
        { Name = "Crystal Shard", Value = "Keep" },
        { Name = "Iron Ore", Value = "Ignore" },
    }
    local redraw
    local priority = inventory:CreateCustom({
        name = "Loot priority",
        flag = "PreviewLootOrder",
        height = 286,
        value = http:JSONEncode(defaults),
        callback = function(raw)
            local items = http:JSONDecode(raw)
            print("Loot priority", items)
        end,
        update = function(_, raw)
            redraw(http:JSONDecode(raw))
        end,
        render = function(frame, control)
            local card = box(frame, "Frame", 0, 0, 0, 286, rgb(35, 35, 36), 13, 2)
            card.Size = UDim2.fromScale(1, 1)
            card.ClipsDescendants = true
            local header = button(card, "Loot priority", 16, 0, -16, 41, 15)
            local count = caption(card, "", -107, 0, 70, 41, 12, muted)
            count.TextXAlignment = Enum.TextXAlignment.Right
            local arrow = box(card, "Frame", -29, 15, 12, 12)
            for j = 0, 1 do
                local line = box(arrow, "Frame", j * 5, 5, 8, 2, muted, 1)
                line.Rotation = if j == 0 then -40 else 40
            end
            local search = box(card, "Frame", 10, 42, -20, 32, rgb(26, 26, 27), 10)
            local query = text(search, "TextBox", "", 12, 0, -24, 32, 13)
            query.PlaceholderText = "Search items"
            local list = box(card, "ScrollingFrame", 8, 78, -16, 164)
            list.ScrollBarThickness = 2
            list.ScrollBarImageColor3 = muted
            list.ScrollingDirection = Enum.ScrollingDirection.Y
            local addBar = box(card, "Frame", 10, 245, -20, 32, rgb(48, 48, 49), 10)
            local add = text(addBar, "TextBox", "", 12, 0, -54, 32, 13)
            add.PlaceholderText = "Add item"
            local plus = button(addBar, "+", -36, 0, 36, 32, 21, white, true)
            local items, menu = {}, nil
            local expanded = true
            local function closeMenu()
                if menu then
                    menu:Destroy()
                    menu = nil
                end
            end
            local function save()
                control:Set(http:JSONEncode(items))
            end
            local function render()
                closeMenu()
                list:ClearAllChildren()
                count.Text = tostring(#items) .. (if #items == 1 then " item" else " items")
                local indices = {}
                local q = string.lower(query.Text)
                for n, v in items do
                    if string.find(string.lower(v.Name .. " " .. v.Value), q, 1, true) then
                        table.insert(indices, n)
                    end
                end
                list.CanvasSize = UDim2.fromOffset(0, #indices * 41)
                if #indices == 0 then
                    caption(list, if q == "" then "No items" else "No results", 0, 50, 0, 40, 13, muted, true)
                end
                for pos, index in indices do
                    local item = items[index]
                    local y = (pos - 1) * 41
                    local row = box(list, "Frame", 0, y, -3, 40, rgb(35, 35, 36))
                    local grip = button(row, "", 0, 0, 34, 40, 14)
                    for j = 0, 5 do
                        box(grip, "Frame", 13 + (j % 2) * 5, 14 + math.floor(j / 2) * 5, 3, 3, muted, 2)
                    end
                    caption(row, "#" .. index, 35, 0, 32, 40, 12, muted)
                    caption(row, item.Name, 65, 0, -188, 40, 13)
                    local choice =
                        button(row, item.Value .. "  ▾", -118, 6, 80, 28, 12, white, true, rgb(49, 49, 50), 14)
                    local remove = button(row, "×", -37, 0, 37, 40, 19, muted, true)
                    if pos > 1 then
                        box(row, "Frame", 8, 0, -16, 1, rgb(48, 48, 49))
                    end
                    remove.Activated:Connect(function()
                        table.remove(items, index)
                        save()
                    end)
                    choice.Activated:Connect(function()
                        if menu then
                            closeMenu()
                            return
                        end
                        menu = box(
                            card,
                            "Frame",
                            -133,
                            math.clamp(78 + y - list.CanvasPosition.Y + 30, 44, 178),
                            91,
                            102,
                            rgb(56, 56, 58),
                            10,
                            20
                        )
                        for k, v in { "Keep", "Sell", "Ignore" } do
                            local option = button(
                                menu,
                                v,
                                5,
                                3 + (k - 1) * 32,
                                -10,
                                32,
                                13,
                                if v == item.Value then green else white,
                                true
                            )
                            option.Activated:Connect(function()
                                closeMenu()
                                item.Value = v
                                save()
                            end)
                        end
                    end)
                    draggable(grip, function()
                        closeMenu()
                        local target = pos

                        list.ScrollingEnabled = false
                        row.BackgroundColor3 = rgb(44, 64, 59)
                        for _, child in row:GetDescendants() do
                            if child:IsA("GuiObject") then
                                child.ZIndex += 8
                            end
                        end
                        row.ZIndex += 8
                        return function(delta)
                            local offset = delta.Y * 164 / math.max(1, list.AbsoluteSize.Y)
                            local py = y + offset
                            local top = py - list.CanvasPosition.Y
                            if top < 0 or top > 124 then
                                list.CanvasPosition = Vector2.new(
                                    0,
                                    math.clamp(py - math.clamp(top, 0, 124), 0, math.max(0, #indices * 41 - 164))
                                )
                            end
                            target = math.clamp(pos + math.round(offset / 41), 1, #indices)
                            row.Position = UDim2.fromOffset(0, math.clamp(py, 0, (#indices - 1) * 41))
                        end, function(cancel)
                            list.ScrollingEnabled = true
                            if not cancel and target ~= pos and items[index] == item then
                                table.remove(items, index)
                                table.insert(items, indices[target], item)
                                save()
                            else
                                render()
                            end
                        end
                    end)
                end
            end
            redraw = function(nextItems)
                items = nextItems
                render()
            end
            query:GetPropertyChangedSignal("Text"):Connect(function()
                list.CanvasPosition = Vector2.zero
                render()
            end)
            header.Activated:Connect(function()
                closeMenu()
                expanded = not expanded
                animate(frame, { Size = UDim2.new(1, -20, 0, if expanded then 286 else 41) })
                animate(arrow, { Rotation = if expanded then 0 else 180 })
            end)
            local function append()
                local name = add.Text:match("^%s*(.-)%s*$")
                if name == "" then
                    return
                end
                table.insert(items, { Name = name, Value = "Keep" })
                add.Text = ""
                query.Text = ""
                save()
                list.CanvasPosition = Vector2.new(0, math.max(0, #items * 41 - 164))
            end
            plus.Activated:Connect(append)
            add.FocusLost:Connect(function(enter)
                if enter then
                    append()
                end
            end)
        end,
    })
    local settings = window:CreateTab({ name = "HUD", icon = 129180860773723 })
    settings:CreateSection({ name = "Display" })
    local refresh
    local function option(name)
        return settings:CreateToggle({
            name = name,
            flag = "Preview" .. name,
            value = true,
            callback = function()
                if refresh then
                    refresh()
                end
            end,
        })
    end
    local show = option("Show HUD")
    local pins = option("Pinned controls")
    local active = option("Active features")
    local keys = option("Keybinds")
    local brand = option("Rayfield branding")
    local opacity = settings:CreateSlider({
        name = "Opacity",
        range = { 35, 100 },
        increment = 1,
        value = 92,
        suffix = "%",
        flag = "PreviewOpacity",
        callback = function()
            if refresh then
                refresh()
            end
        end,
    })
    local tray = box(window.screenGui, "Frame", -224, 58, 206, 42, rgb(17, 18, 20), 15, 40)
    tray.Name = "Rayfield HUD"
    local handle = button(tray, "Rayfield", 13, 0, -53, 38, 14)
    handle.AutoButtonColor = false
    local gear = button(tray, "⚙", -40, 0, 40, 38, 19, muted, true)
    gear.Activated:Connect(function()
        if window.hidden then
            window:Show()
        elseif window.minimised then
            window:ToggleMinimise()
        end
        window:Navigate(settings)
    end)
    local body = box(tray, "Frame", 0, 38, 0, 1)
    local moved = false
    local function constrain(x, y)
        local screen = window.screenGui.AbsoluteSize
        tray.Position = UDim2.fromOffset(
            math.clamp(x, 8, math.max(8, screen.X - 214)),
            math.clamp(y, 48, math.max(48, screen.Y - tray.Size.Y.Offset - 10))
        )
    end
    draggable(handle, function()
        local start = tray.AbsolutePosition
        return function(delta)
            moved = true
            constrain(start.X + delta.X, start.Y + delta.Y)
        end
    end)
    local features = {}
    local function feature(name, state, pinned, key)
        local toggle = inventory:CreateToggle({ name = name, value = state, flag = "Preview" .. name })
        local pin = button(toggle.main, "", -110, 0, 40, 41, 17, green, true, nil, nil, 11)
        local record = { toggle = toggle, pin = pin, pinned = pinned, key = key }
        table.insert(features, record)
        pin.Activated:Connect(function()
            record.pinned = not record.pinned
            refresh()
        end)
        toggle:OnChanged(function()
            if refresh then
                refresh()
            end
        end)
    end
    feature("Auto collect", true, true, Enum.KeyCode.G)
    feature("Auto sell", false, false, Enum.KeyCode.V)
    feature("Full brightness", false, true, Enum.KeyCode.B)
    feature("Player names", true, false, Enum.KeyCode.N)
    feature("Double jump", false, false, Enum.KeyCode.J)
    refresh = function()
        local narrow = window.screenGui.AbsoluteSize.X < 990
        tray.Visible = show.value and (not narrow or window.hidden or window.minimised)
        tray.BackgroundTransparency = 1 - opacity.value / 100
        handle.Text = if brand.value then "Rayfield" else "  · · ·"
        handle.TextColor3 = if brand.value then white else muted
        body:ClearAllChildren()
        local y = 0
        for _, f in features do
            f.pin.Text = if f.pinned then "★" else "☆"
            f.pin.TextColor3 = if f.pinned then green else muted
            local t = f.toggle
            if pins.value and f.pinned then
                local row = button(body, "   " .. t.name, 10, y, -20, 33, 13)
                local track =
                    box(row, "Frame", -43, 7, 39, 19, if t.value then rgb(23, 121, 92) else rgb(55, 56, 59), 10)
                box(track, "Frame", if t.value then 22 else 3, 3, 13, 13, if t.value then green else muted, 8)
                row.Activated:Connect(function()
                    if not t.locked then
                        t:Set(not t.value)
                    end
                end)
                y += 33
            end
        end
        local first = true
        for _, f in features do
            local t = f.toggle
            if active.value and t.value and not (pins.value and f.pinned) then
                if first and y > 0 then
                    box(body, "Frame", 14, y + 4, -28, 1, rgb(55, 55, 57))
                    y += 9
                end
                first = false
                box(body, "Frame", 16, y + 13, 6, 6, green, 3)
                caption(body, t.name, 31, y, -69, 32, 13)
                if keys.value then
                    caption(body, f.key.Name, -39, y + 6, 23, 20, 12, muted, true, rgb(48, 49, 51), 6)
                end
                y += 32
            end
        end
        body.Size = UDim2.new(1, 0, 0, y)
        tray.Size = UDim2.fromOffset(206, y + 44)
        if moved then
            constrain(tray.Position.X.Offset, tray.Position.Y.Offset)
        end
    end
    window:Connect(input.InputBegan, function(i, processed)
        if processed or input:GetFocusedTextBox() then
            return
        end
        for _, f in features do
            if i.KeyCode == f.key and not f.toggle.locked then
                f.toggle:Set(not f.toggle.value)
            end
        end
    end)
    window:Connect(window.screenGui:GetPropertyChangedSignal("AbsoluteSize"), refresh)
    window:Connect(window.main:GetPropertyChangedSignal("Visible"), refresh)
    window:Connect(window.main:GetPropertyChangedSignal("Size"), function()
        if window.screenGui.AbsoluteSize.X < 990 then
            tray.Visible = show.value and (window.hidden or window.minimised)
        end
    end)
    refresh()
    return inventory, priority, tray
end

local inventory = mountPreview(window)

-- Home ----------------------------------------------------------------------
local home = window:CreateTab({ name = "Home", icon = 93364949241311 })

-- Set DeveloperControls to false to hide the developer examples.
if script:GetAttribute("DeveloperControls") ~= false then
    window:CreateTag({ text = "Preview" })
    window:CreateTab({ name = "Locked", locked = "This tab is locked" })
    home:CreateSection({ name = "Audio", collapsible = true, flag = "AudioCollapsed" })
    local music = home:CreateToggle({ name = "Music", value = true })
    local volume = home:CreateInput({ name = "Volume", value = "80", min = 0, max = 100, visibleWhen = music })
    volume:OnChanged(function(value)
        print("Volume", value)
    end)
    home:CreateButton({
        name = "Reset volume",
        enabledWhen = music,
        callback = function()
            volume:Reset()
        end,
    })

    local demo = window:CreateTab({ name = "Developer", icon = 100604009889706 })
    demo:CreateSection({ name = "Custom control" })
    local counterButton
    local counter = demo:CreateCustom({
        name = "Counter",
        value = 0,
        flag = "DemoCounter",
        height = 42,
        render = function(frame, control)
            counterButton = Instance.new("TextButton")
            counterButton.Size = UDim2.fromScale(1, 1)
            counterButton.TextSize = 16
            counterButton.Parent = frame
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 16)
            corner.Parent = counterButton
            control:Connect(counterButton.Activated, function()
                control:Set(control.value + 1)
            end)
            return nil
        end,
        update = function(_, value, theme)
            counterButton.Text = "Count  ·  " .. tostring(value)
            counterButton.FontFace = theme.Font
            counterButton.TextColor3 = theme.ContentColor
            counterButton.BackgroundColor3 = theme.StatBackground
        end,
    })
    demo:CreateButton({
        name = "Reset counter",
        callback = function()
            counter:Reset()
        end,
    })
    demo:CreateSection({ name = "Element updates" })
    local sample
    local function createSample()
        sample = demo:CreateToggle({ name = "Sample toggle", description = "Original description", forgetState = true })
    end
    demo:CreateButton({
        name = "Update label and icon",
        callback = function()
            if sample then
                sample:SetName("Updated toggle")
                sample:SetDescription("Updated description")
                sample:SetIcon(93364949241311)
            end
        end,
    })
    demo:CreateButton({
        name = "Remove sample",
        callback = function()
            if sample then
                sample:Destroy()
                sample = nil
            end
        end,
    })
    demo:CreateButton({
        name = "Restore sample",
        callback = function()
            if not sample then
                createSample()
            end
        end,
    })
    createSample()
end

home:CreateSection({ name = "Gameplay" })

home:CreateToggle({
    name = "Auto Sprint",
    value = true,
    callback = function(value)
        print("Auto Sprint:", value)
    end,
})

home:CreateToggle({
    name = "Reduced Motion",
    description = "Disables screen shake and camera effects for a smoother experience.",
    callback = function(value)
        print("Reduced Motion:", value)
    end,
})

home:CreateSlider({
    name = "Field of View",
    aliases = { "FOV", "Camera zoom" },
    range = { 70, 120 },
    increment = 1,
    value = 90,
    suffix = "°",
    callback = function(value)
        workspace.CurrentCamera.FieldOfView = value
    end,
})

home:CreateSection({ name = "Interface" })

home:CreateToggle({ name = "Show FPS Counter" })

home:CreateDropdown({
    name = "Quality",
    options = { "Low", "Medium", "High", "Ultra" },
    value = "High",
    callback = function(value)
        print("Quality:", value)
    end,
})

home:CreateSection({ name = "Feedback" })

home:CreateButton({
    name = "Send Notification",
    icon = 93364949241311,
    callback = function()
        window:Notify({
            title = "Auto-saved",
            content = "Your configuration was saved.",
            icon = 125823673784681,
        })
    end,
})

home:CreateButton({
    name = "Send Toast",
    icon = 125823673784681,
    callback = function()
        window:Toast({ title = "Saved", icon = 125823673784681 })
    end,
})

home:CreateButton({
    name = "Open Popup",
    icon = 83277910885129,
    callback = function()
        window:Popup({
            title = "Reset everything?",
            content = "This clears every saved value and puts the menu back to its defaults. You can't undo it.",
            icon = 83277910885129,
            options = {
                { text = "Cancel" },
                { text = "Reset", style = "danger" },
            },
        })
    end,
})

-- Combat --------------------------------------------------------------------
local combat = window:CreateTab({ name = "Combat", icon = 84750991656135 })

combat:CreateSection({ name = "Aiming" })

combat:CreateToggle({ name = "Aimbot", value = true })

combat:CreateSlider({ name = "Smoothness", range = { 0, 100 }, value = 40, suffix = "%" })

combat:CreateDropdown({
    name = "Modules",
    description = "Pick any combination of modules to load.",
    multiSelect = true,
    options = { "Aimbot", "ESP", "Triggerbot", "Fly" },
    value = { "ESP" },
    placeholder = "None selected",
})

-- Fields --------------------------------------------------------------------
local fields = window:CreateTab({ name = "Fields", icon = 100604009889706 })

fields:CreateSection({ name = "Setup" })

fields:CreateInput({ name = "Player Name", placeholder = "Enter a name" })

fields:CreateInput({
    name = "Max Players",
    description = "Numeric only, commits when you click away or press enter.",
    numeric = true,
    value = "16",
})

fields:CreateKeybind({ name = "Sprint", value = Enum.KeyCode.LeftShift })

fields:CreateKeybind({
    name = "Zoom",
    description = "Hold mode: fires true once held, false on release.",
    value = Enum.KeyCode.C,
    hold = true,
    callback = function(holding)
        print("Zoom:", holding)
    end,
})

fields:CreateColorPicker({ name = "Highlight", color = Color3.fromRGB(96, 205, 255) })

-- Stats ---------------------------------------------------------------------
local stats = window:CreateTab({ name = "Stats", icon = 85925158736685 })

stats:CreateSection({ name = "Session" })

local revenue = stats:CreateStat({ name = "Revenue", prefix = "$", value = 12400 })
local kills = stats:CreateStat({ name = "Kills", value = 128 })

stats:CreateButton({
    name = "Simulate Round",
    callback = function()
        revenue:Set(revenue.value + math.random(500, 3000))
        kills:Set(kills.value + math.random(1, 20))
    end,
})

-- Layout --------------------------------------------------------------------
local layout = window:CreateTab({ name = "Layout", icon = 84750991656135 })

layout:CreateSection({ name = "Loadout" })

local grid = layout:CreateGroup()

local leftColumn = grid:CreateGroup({ direction = "column" })
-- own flag: "Aimbot" is taken by the Combat toggle and derived flags must stay unique
leftColumn:CreateToggle({ name = "Aimbot", flag = "LoadoutAimbot", value = true })
leftColumn:CreateToggle({ name = "Triggerbot" })

local rightColumn = grid:CreateGroup({ direction = "column" })
rightColumn:CreateToggle({ name = "ESP", value = true })
rightColumn:CreateToggle({ name = "Tracers" })

-- Text ----------------------------------------------------------------------
-- this one follows tabs, so it sits with a gap above it
window:CreateSection({ name = "Reference" })

local text = window:CreateTab({ name = "Text", icon = 100604009889706 })

text:CreateSection({ name = "Text" })

-- a title and a body, the usual shape
text:CreateText({
    name = "Read this first",
    text = "Text carries a title, a body, or both. Either half can be left out and the card closes up around what's left.",
})

-- title only, for a heading that isn't a section
text:CreateText({ name = "Heading on its own" })

-- body only, evenly padded with no room held for the missing title
text:CreateText({
    text = "Body on its own, for a note that doesn't need a heading over it.",
})

-- with an icon beside the title
text:CreateText({
    name = "Worth knowing",
    text = "An icon sits to the left of the title.",
    icon = 93364949241311,
})

local live = text:CreateText({ name = "Changes at runtime", text = "Waiting." })

text:CreateButton({
    name = "Rewrite the body",
    callback = function()
        live:Set("Rewritten at " .. os.date("%H:%M:%S") .. ".")
    end,
})

text:CreateButton({
    name = "Rewrite the title",
    callback = function()
        live:SetTitle("Retitled")
    end,
})

text:CreateSection({ name = "Dividers" })

text:CreateText({ text = "A plain rule, with the default room around it." })
text:CreateDivider()

text:CreateText({ text = "A rule with a word in the middle." })
text:CreateDivider({ text = "or" })

text:CreateText({ text = "More room above and below." })
text:CreateDivider({ text = "spaced", spacing = 24 })

text:CreateText({ text = "No rule at all, just the room. A spacer." })
text:CreateDivider({ line = false, spacing = 20 })

text:CreateText({ text = "The one below starts bare and gains a word." })
local divider = text:CreateDivider()

text:CreateButton({
    name = "Give the divider a word",
    callback = function()
        divider:Set("added later")
    end,
})

text:CreateButton({
    name = "Take it back off",
    callback = function()
        divider:Set("")
    end,
})

-- Language ------------------------------------------------------------------
local language = window:CreateTab({ name = "Language", icon = 100604009889706 })

language:CreateSection({ name = "Localization" })

local localeIds = { English = "en", ["Français"] = "fr", ["Español"] = "es", ["Deutsch"] = "de" }

language:CreateDropdown({
    name = "Language",
    description = "Switches every localized label in place. Untranslated strings stay in English.",
    options = { "English", "Français", "Español", "Deutsch" },
    value = "English",
    forgetState = true,
    callback = function(value)
        if value == "Deutsch" then
            window:RegisterTranslations({
                de = {
                    ["Gameplay"] = "Spiel",
                    ["Interface"] = "Benutzeroberfläche",
                    ["Auto Sprint"] = "Auto-Sprint",
                    ["Field of View"] = "Sichtfeld",
                    ["Player Name"] = "Spielername",
                },
            })
        end
        window:SetLocale(localeIds[value] or "en")
    end,
})

-- What's new -----------------------------------------------------------------
local whatsNew = window:CreateTab({ name = "What's New", icon = 93364949241311 })

whatsNew:CreateSection({ name = "Progress" })

local download = whatsNew:CreateProgress({
    name = "Download",
    description = "Takes a range like a slider does. The readout is a percentage unless you give it a line of your own.",
    range = { 0, 100 },
    value = 35,
    format = function(value, _, max)
        return string.format("%d of %d MB", value, max)
    end,
})

whatsNew:CreateProgress({
    name = "Setup",
    description = "A stepped bar counts stages instead of distance.",
    steps = 5,
    value = 2,
})

whatsNew:CreateProgress({
    name = "Syncing",
    text = "Please wait",
    indeterminate = true, -- a sweep, for work with no known length
})

whatsNew:CreateSlider({
    name = "Download progress",
    description = "Drives the bar above. The slider now tells its callback whether you are still dragging.",
    range = { 0, 100 },
    value = 35,
    suffix = "%",
    forgetState = true,
    callback = function(value, dragging)
        download:Set(value)
        download:SetText(if dragging then "Downloading" else nil)
    end,
})

whatsNew:CreateSection({ name = "Output" })

local console = whatsNew:CreateConsole({
    name = "Console",
    text = "-- output lands here",
    height = 130,
    follow = true, -- pins itself to the newest line
    maxLines = 50, -- past this the oldest roll off the top
})

whatsNew:CreateButton({
    name = "Log a line",
    description = "The block holds its height and scrolls inside itself, so the page never grows.",
    callback = function()
        console:Append(string.format("[%s] player joined", os.date("%H:%M:%S")))
    end,
})

local group = whatsNew:CreateGroup()

group:CreateButton({
    name = "Copy",
    callback = function()
        window:Notify({
            title = if console:Copy() then "Copied" else "No clipboard here",
            content = "Copy needs an executor that provides setclipboard.",
        })
    end,
})

group:CreateButton({
    name = "Clear",
    callback = function()
        console:Clear()
    end,
})

whatsNew:CreateSection({ name = "Locking" })

local lockable = whatsNew:CreateToggle({
    name = "Auto Farm",
    description = "Lock this and it dims, stops taking input, and never fires its callback.",
    value = false,
    forgetState = true,
    callback = function(state)
        print("this never runs while the toggle is locked", state)
    end,
})

whatsNew:CreateToggle({
    name = "Lock Auto Farm",
    description = "Locking is what a key check or a missing dependency should do to an element.",
    value = false,
    forgetState = true,
    callback = function(state)
        if state then
            lockable:Lock("Needs a premium key")
        else
            lockable:Unlock()
        end
    end,
})

window:Navigate(inventory)
