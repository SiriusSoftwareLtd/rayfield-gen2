local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local input = helpers.services.UserInputService
    local frame = helpers.services.RunService.RenderStepped

    describe("priority", function()
        local window, tab, items
        beforeEach(function()
            window = Window.new({ name = "Inventory", configuration = { autoSave = false, autoLoad = false } })
            tab = window:CreateTab({ name = "Inventory" })
            items = { { Name = "Sword", Value = "Keep", Id = 1 }, { Name = "Coin", Value = "Sell", Id = 2 } }
        end)
        afterEach(function()
            window:Unload()
        end)

        it("uses the dropdown header and search and opens native value choices", function()
            local list = tab:CreatePriority({
                Name = "Loot",
                Items = items,
                ValueType = "dropdown",
                ValueOptions = {
                    "Keep",
                    "Sell",
                },
            })
            local dropdown = tab:CreateDropdown({ name = "Mode", options = { "Test" } })
            expect(list.top.Size).to.equal(dropdown.top.Size)
            expect(list.chevron.Image).to.equal(dropdown.chevron.Image)
            expect(list.searchInput.FontFace).to.equal(dropdown.searchInput.FontFace)
            list.interact.MouseButton1Click:Fire()
            expect(list.chevron.Rotation).to.equal(0)
            list:_applyFilter("keep")
            expect(list._optionFrames[2].frame.Visible).to.equal(false)
            list._optionFrames[1].pick.MouseButton1Click:Fire()
            expect(#list._optionFrames).to.equal(4)
            list._optionFrames[4].interact.MouseButton1Click:Fire()
            expect(list:Get()[1].Value).to.equal("Sell")
            expect(#list._optionFrames).to.equal(2)
            list:UpdateValueOptions({ "Ignore" })
            list:_applyFilter("")
            list:_pick(2)
            list:_close()
            expect(#list._optionFrames).to.equal(2)
            expect(list.chevron.Rotation).to.equal(180)
        end)

        it("keeps config, callbacks and reset independent of the caller", function()
            local calls = 0
            local list = tab:CreatePriority({
                name = "Loot",
                items = items,
                callback = function(value)
                    calls += 1
                    value[1].Name = "Changed"
                end,
            })
            items[1].Name = "Other"
            list:Add("Chest", "Keep")
            list:SetValue("Coin", "Ignore")
            list:Remove("Chest")
            expect(calls).to.equal(3)
            expect(window.controls.Loot).to.equal(list)
            expect(list:Get()[1].Name).to.equal("Sword")
            expect(list:Get()[2].Value).to.equal("Ignore")
            list:Reset(true)
            expect(list:Get()[2].Value).to.equal("Sell")
            expect(calls).to.equal(3)
            list:Visible(false)
            expect(list.main.Visible).to.equal(false)
            list:Destroy()
            expect(window.controls.Loot).to.equal(nil)
        end)

        it("uses native input fields and respects the lock and editing settings", function()
            local list = tab:CreatePriority({ items = items, locked = true })
            list:_open()
            expect(list._isOpen).to.equal(false)
            list:Unlock()
            list:_open()
            local row = list._optionFrames[1]
            row.editor.Text = "Ignore"
            row.editor.FocusLost:Fire(true)
            expect(list:Get()[1].Value).to.equal("Ignore")
            list.addInput.Text = "Chest"
            list.addButton.MouseButton1Click:Fire()
            expect(#list.value).to.equal(3)
            list:Lock()
            row.remove.MouseButton1Click:Fire()
            expect(#list.value).to.equal(3)
            list:Unlock()
            row.remove.MouseButton1Click:Fire()
            expect(list.value[1].Id).to.equal(2)
            local fixed =
                tab:CreatePriority({ name = "Fixed", items = items, AllowAddRemove = false, ShowValue = false })
            expect(fixed._optionFrames[1].editor).to.equal(nil)
            expect(fixed._optionFrames[1].remove).to.equal(nil)
            expect(fixed.addInput).to.equal(nil)
        end)

        it("commits once on release and ignores a second finger", function()
            local calls = 0
            local list = tab:CreatePriority({
                items = items,
                callback = function()
                    calls += 1
                end,
            })
            list:_open()
            local row = list._optionFrames[1]
            row.frame.AbsoluteSize = Vector2.new(320, 38)
            local finger = { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(5, 10, 0) }
            row.interact.InputBegan:Fire(finger)
            finger.Position = Vector3.new(5, 53, 0)
            frame:Fire()
            input.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch })
            expect(calls).to.equal(0)
            input.InputEnded:Fire(finger)
            expect(calls).to.equal(1)
            expect(list.value[1].Id).to.equal(2)
            expect(list._dragConnection).to.equal(nil)
        end)
    end)
end
