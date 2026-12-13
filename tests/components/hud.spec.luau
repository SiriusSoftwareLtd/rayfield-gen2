local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local input = helpers.services.UserInputService

    describe("HUD", function()
        local window, tab, hud, toggle
        beforeEach(function()
            window = Window.new({ name = "Controls", configuration = { autoSave = false, autoLoad = false } })
            tab = window:CreateTab({ name = "Main" })
            toggle = tab:CreateToggle({ name = "Collect" })
            hud = window:CreateHUD()
            hud:Bind(toggle, { pinned = true, key = Enum.KeyCode.G })
            hud:CreateSettings(window:CreateTab({ name = "HUD" }))
        end)

        afterEach(function()
            hud:Destroy()
            window:Unload()
        end)

        it("keeps one row per toggle across silent changes, pins and display settings", function()
            window.hidden = false
            local item = hud.bindings[1]
            expect(item.row.Visible).to.equal(true)
            toggle.interact.MouseButton2Click:Fire()
            expect(item.row.Visible).to.equal(false)
            toggle:Set(true, true)
            expect(item.row.Visible).to.equal(true)
            expect(item.keyLabel.Visible).to.equal(true)
            hud.settings.keys:Set(false)
            expect(item.keyLabel.Visible).to.equal(false)
            toggle.interact.MouseButton2Click:Fire()
            hud.settings.pins:Set(false)
            expect(item.dot.Visible).to.equal(true)
            hud.settings.active:Set(false)
            expect(item.row.Visible).to.equal(false)
            hud.settings.show:Set(false)
            expect(hud.main.Visible).to.equal(false)
            hud.settings.brand:Set(false)
            expect(hud.handle.Text == "Rayfield").to.equal(false)
            hud.settings.opacity:Set(50, true)
            expect(hud.main.BackgroundTransparency).to.equal(0.5)
        end)

        it("keeps Studio rows free of pin controls and ignores locked right-clicks", function()
            window.hidden = false
            local item = hud.bindings[1]
            expect(item.pin).to.equal(nil)
            toggle:Lock()
            toggle.interact.MouseButton2Click:Fire()
            expect(item.pinned).to.equal(true)
            toggle:Unlock()
            toggle.interact.MouseButton2Click:Fire()
            expect(item.pinned).to.equal(false)
            expect(toggle.value).to.equal(false)
            expect(item.row.Visible).to.equal(false)
            toggle.interact.MouseButton2Click:Fire()
            expect(item.row.TextTransparency).to.equal(0)
            expect(item.switch.functionContainer.BackgroundTransparency).to.equal(window.theme.ToggleTrackTransparency)
        end)

        it("only enables a loaded pin on hover and removes it on row fade", function()
            local original = getfenv().getcustomasset
            getfenv().getcustomasset = function()
                return "custom://pin"
            end
            local other = tab:CreateToggle({ name = "Other" })
            hud:Bind(other)
            getfenv().getcustomasset = original
            window.hidden = false
            local pin = hud.bindings[2].pin
            expect(pin.Interactable).to.equal(false)
            expect(pin.ImageTransparency).to.equal(1)
            pin.Image = "custom://pin"
            other.main.MouseEnter:Fire()
            expect(pin.Interactable).to.equal(true)
            expect(pin.ImageTransparency).to.equal(0.45)
            pin.MouseButton1Click:Fire()
            expect(pin.ImageTransparency).to.equal(0)
            other.main.MouseLeave:Fire()
            expect(pin.ImageTransparency).to.equal(1)
            other.main.MouseEnter:Fire()
            other:_setShown(false, true)
            expect(pin.Interactable).to.equal(false)
            expect(pin.ImageTransparency).to.equal(1)
            hud:Destroy()
            expect(other._pinHover).to.equal(nil)
        end)

        it("pins on a long press without also switching the control", function()
            local touchEnabled = input.TouchEnabled
            input.TouchEnabled = true
            local other = tab:CreateToggle({ name = "Sell" })
            hud:Bind(other)
            input.TouchEnabled = touchEnabled
            window.hidden = false
            local press = { UserInputType = Enum.UserInputType.Touch }
            other.interact.InputBegan:Fire(press)
            other.interact.TouchLongPress:Fire({}, Enum.UserInputState.Begin)
            other.interact.TouchLongPress:Fire({}, Enum.UserInputState.End)
            other.interact.MouseButton1Click:Fire()
            expect(hud.bindings[2].pinned).to.equal(true)
            expect(other.value).to.equal(false)
            other.interact.InputBegan:Fire(press)
            other.interact.MouseButton1Click:Fire()
            expect(other.value).to.equal(true)
        end)

        it("routes presses to the source and respects locks, typing and cleanup", function()
            local key = { KeyCode = Enum.KeyCode.G, UserInputType = Enum.UserInputType.Keyboard }
            input.InputBegan:Fire(key, true)
            expect(toggle.value).to.equal(false)
            input.InputBegan:Fire(key, false)
            expect(toggle.value).to.equal(true)
            toggle:Lock()
            input.InputBegan:Fire(key, false)
            expect(toggle.value).to.equal(true)
            toggle:Unlock()
            hud.bindings[1].hit.MouseButton1Click:Fire()
            expect(toggle.value).to.equal(false)
            hud:Destroy()
            input.InputBegan:Fire(key, false)
            expect(toggle.value).to.equal(false)
        end)

        it("removes destroyed sources and separates pinned and active rows", function()
            local other = tab:CreateToggle({ name = "Sell", value = true })
            hud:Bind(other)
            expect(hud.divider.Visible).to.equal(true)
            toggle:Destroy()
            expect(#hud.bindings).to.equal(1)
            expect(hud.divider.Visible).to.equal(false)
            other:Destroy()
            expect(#hud.bindings).to.equal(0)
        end)

        it("keeps the tray on screen and hides it behind an open narrow window", function()
            window.hidden = false
            window.minimised = false
            window.screenGui.AbsoluteSize = Vector2.new(380, 680)
            hud:_refresh()
            expect(hud.main.Visible).to.equal(false)
            window.hidden = true
            hud:_visibility()
            expect(hud.main.Visible).to.equal(true)
            local press = { UserInputType = Enum.UserInputType.Touch, Position = Vector2.new(175, 80) }
            hud.handle.InputBegan:Fire(press)
            press.Position = Vector2.new(-800, -800)
            input.InputChanged:Fire(press)
            input.InputEnded:Fire(press)
            expect(hud.main.Position).to.equal(UDim2.fromOffset(8, 48))
        end)
    end)
end
