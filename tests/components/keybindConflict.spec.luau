local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    describe("keybind conflicts", function()
        local window, tab, bind, notice, changes

        beforeEach(function()
            window = Window.new({ name = "Keys", configuration = { autoSave = false, autoLoad = false } })
            window.Notify = function(_, properties)
                notice = properties
            end
            notice = nil
            changes = 0
            tab = window:CreateTab({ name = "Main" })
            bind = tab:CreateKeybind({
                name = "Fly",
                value = Enum.KeyCode.F,
                onChanged = function()
                    changes += 1
                end,
            })
        end)

        afterEach(function()
            window:Unload()
        end)

        local function record(key, inputType)
            bind.box.MouseButton1Click:Fire()
            helpers.services.UserInputService.InputBegan:Fire({
                UserInputType = inputType or Enum.UserInputType.Keyboard,
                KeyCode = key,
            }, false)
        end

        it("keeps both bindings and names the other action across tabs", function()
            local other = window:CreateTab({ name = "Tools" })
            local jump = other:CreateKeybind({ name = "Jump", value = Enum.KeyCode.J })
            record(Enum.KeyCode.J)
            expect(notice.title).to.equal("Keybind unavailable")
            expect(notice.content).to.equal("J is bound to Jump. Kept F.")
            expect(bind.recording).to.equal(false)
            expect(bind.keyLabel.Text).to.equal("F")
            expect(bind.value).to.equal(Enum.KeyCode.F)
            expect(jump.value).to.equal(Enum.KeyCode.J)
            expect(changes).to.equal(0)
        end)

        it("rejects an occupied mouse button", function()
            local zoom = tab:CreateKeybind({ name = "Zoom", value = Enum.UserInputType.MouseButton2 })
            record(Enum.KeyCode.Unknown, Enum.UserInputType.MouseButton2)
            expect(notice.content).to.equal(zoom.keyLabel.Text .. " is bound to Zoom. Kept F.")
            expect(bind.value).to.equal(Enum.KeyCode.F)
        end)

        it("keeps the menu key exclusive in both directions", function()
            local toggle = window.settings.toggleKeybind
            record(toggle)
            expect(bind.value).to.equal(Enum.KeyCode.F)
            expect(notice.content).to.equal(toggle.Name .. " is the menu toggle key. Kept F.")
            bind = tab:CreateKeybind({ name = "Menu", isMenuToggle = true, value = toggle })
            record(Enum.KeyCode.F)
            expect(bind.value).to.equal(toggle)
            expect(notice.content).to.equal("F is bound to Fly. Kept " .. toggle.Name .. ".")
        end)

        it("allows the current key and keys freed by another action", function()
            record(Enum.KeyCode.F)
            local jump = tab:CreateKeybind({ name = "Jump", value = Enum.KeyCode.J })
            jump:Set(Enum.KeyCode.Unknown)
            record(Enum.KeyCode.J)
            expect(notice).to.equal(nil)
            expect(bind.value).to.equal(Enum.KeyCode.J)
        end)

        it("preserves intentional sharing through scripts and config restores", function()
            local jump = tab:CreateKeybind({ name = "Jump", value = Enum.KeyCode.J })
            bind:Set("J")
            expect(bind.value).to.equal(jump.value)
            bind:Set("F")
            bind:_deserialize(jump:_serialize())
            expect(bind.value).to.equal(jump.value)
            expect(notice).to.equal(nil)
        end)
    end)
end
