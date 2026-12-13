local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local events = helpers.requireUtility("valueEvents")

    describe("control changes and defaults", function()
        local window
        local tab

        beforeEach(function()
            window = Window.new({ name = "Events", configuration = { autoSave = false, autoLoad = false } })
            tab = window:CreateTab({ name = "Main" })
        end)

        afterEach(function()
            if not window.unloaded then
                window:Unload()
            end
        end)

        it("keeps dependencies current on silent changes and disconnects listeners", function()
            local toggle = tab:CreateToggle({ name = "Enabled", forgetState = true })
            local calls, updates = 0, 0
            local internal = events.observe(toggle, function()
                updates += 1
            end)
            local connection = toggle:OnChanged(function()
                calls += 1
            end)
            toggle:_performToggle()
            toggle:Set(true)
            toggle:Reset(true)
            expect(toggle.value).to.equal(false)
            expect(calls).to.equal(1)
            expect(updates).to.equal(2)
            connection:Disconnect()
            connection:Disconnect()
            toggle:Set(true)
            expect(calls).to.equal(1)
            expect(updates).to.equal(3)
            window:Unload()
            expect(internal.Connected).to.equal(false)
            expect(connection.Connected).to.equal(false)
        end)

        it("compares snapped values and supports disconnecting during a callback", function()
            local slider = tab:CreateSlider({ value = 17, increment = 10 })
            local values = {}
            local connection
            connection = slider:OnChanged(function(value)
                table.insert(values, value)
                connection:Disconnect()
            end)
            slider:Set(21)
            slider:Set(41)
            slider:Reset()
            expect(slider.value).to.equal(20)
            expect(#values).to.equal(1)
            expect(values[1]).to.equal(40)
        end)

        it("restores deferred options and isolates each copy of the selection", function()
            local dropdown = tab:CreateDropdown({ options = { "A", "B" }, value = { "A", "C" }, multiSelect = true })
            dropdown:OnChanged(function(selection)
                table.clear(selection)
            end)
            local last
            dropdown:OnChanged(function(selection)
                last = table.concat(selection, ",")
            end)
            dropdown:Set({ "B" })
            expect(last).to.equal("B")
            dropdown:Reset()
            expect(last).to.equal("A")
            dropdown:Add("C")
            expect(last).to.equal("A,C")
            dropdown:Remove("A")
            expect(last).to.equal("C")
            expect(dropdown.value[1]).to.equal("C")
        end)

        it("reports a single dropdown option or nil", function()
            local dropdown = tab:CreateDropdown({ options = { "A" } })
            local last
            dropdown:OnChanged(function(value)
                last = value
            end)
            dropdown:Set("A")
            expect(last).to.equal("A")
            dropdown:Reset()
            expect(last).to.equal(nil)
        end)

        it("restores alpha and color in one event", function()
            local red = Color3.fromRGB(255, 0, 0)
            local picker = tab:CreateColorPicker({ color = red, alpha = 0.25 })
            local calls = 0
            local color, opacity
            picker:OnChanged(function(value, alpha)
                calls += 1
                color, opacity = value, alpha
            end)
            picker:SetAlpha(0.75)
            expect(opacity).to.equal(0.75)
            picker:Set(Color3.fromRGB(0, 255, 0), true)
            picker:Reset()
            expect(color).to.equal(red)
            expect(opacity).to.equal(0.25)
            expect(calls).to.equal(2)
        end)

        it("preserves the keybind change property and restores an empty numeric input", function()
            local bound, observed
            local keybind = tab:CreateKeybind({
                value = Enum.KeyCode.H,
                OnChanged = function(key)
                    bound = key
                end,
            })
            keybind:OnChanged(function(key)
                observed = key
            end)
            keybind:_bind(Enum.KeyCode.L)
            expect(observed).to.equal(Enum.KeyCode.L)
            expect(bound).to.equal(observed)
            keybind:Reset()
            expect(observed).to.equal(Enum.KeyCode.H)
            local input = tab:CreateInput({ numeric = true })
            local text
            input:OnChanged(function(value)
                text = value
            end)
            input:Set("42")
            expect(text).to.equal("42")
            input:Reset()
            expect(text).to.equal("")
        end)
    end)
end
