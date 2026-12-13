local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    for _, sidebar in { false, true } do
        describe(if sidebar then "sidebar locks" else "top tab locks", function()
            local window
            beforeEach(function()
                window = Window.new({
                    name = "Locks",
                    sidebarLayout = sidebar,
                    configuration = { autoSave = false, autoLoad = false },
                })
            end)
            afterEach(function()
                window:Unload()
            end)

            it("skips locked pages on creation, clicks, navigation and removal", function()
                local locked = window:CreateTab({ name = "Locked", Locked = "Members only" })
                expect(locked:IsLocked()).to.equal(true)
                expect(locked.tabPage.Visible).to.equal(false)
                window:Show()
                expect(window.elementsLayout.CurrentPage).to.equal(window.searchPage)
                local home = window:CreateTab({ name = "Home" })
                local other = window:CreateTab({ name = "Other" })
                expect(locked.topbarItemTitle.TextTransparency).to.equal(0.75)
                locked.topbarItemInteract.MouseButton1Click:Fire()
                locked:Select()
                window:Navigate("Locked")
                window:Navigate(locked)
                expect(window.selectedTab).to.equal(home)
                home:Remove()
                expect(window.selectedTab).to.equal(other)
                other:Lock()
                expect(window.selectedTab).to.equal(nil)
                locked:SetEnabled(false)
                locked:Unlock()
                expect(locked:IsLocked()).to.equal(true)
                locked:SetEnabled(true)
                expect(window.selectedTab).to.equal(locked)
                other:Unlock()
                expect(window.selectedTab).to.equal(locked)
                locked:Lock()
                expect(window.selectedTab).to.equal(other)
            end)

            it("excludes locked groups from live search and blocks child callbacks", function()
                window:CreateTab({ name = "Home" })
                local tab = window:CreateTab({ name = "Other", locked = true })
                local group = tab:CreateGroup()
                local calls = 0
                local toggle = group:CreateToggle({
                    name = "Toggle",
                    callback = function()
                        calls += 1
                    end,
                })
                window:Show()
                window.searchAction.callback()
                expect(group.main.Parent).to.equal(tab.tabPage)
                toggle:Set(true)
                expect(calls).to.equal(0)
                tab:Unlock()
                expect(group.main.Parent).to.equal(window.searchPage)
                toggle:Set(false)
                expect(calls).to.equal(1)
                tab:Lock()
                expect(group.main.Parent).to.equal(tab.tabPage)
                window:Navigate(tab)
                expect(window._searching).to.equal(true)
            end)

            it("applies creation locks before controls are shown", function()
                local tab = window:CreateTab({ name = "Home" })
                local elements = {
                    tab:CreateGroup():CreateButton({ name = "Button", locked = true }),
                    tab:CreateToggle({ name = "Toggle", Locked = true }),
                    tab:CreateSlider({ name = "Slider", range = { 0, 10 }, locked = true }),
                    tab:CreateInput({ name = "Input", locked = true }),
                    tab:CreateKeybind({ name = "Keybind", locked = true }),
                    tab:CreateColorPicker({ name = "Colour", locked = true }),
                    tab:CreateDropdown({ name = "Dropdown", options = { "A" }, locked = true }),
                    tab:CreateCustom({ name = "Custom", value = 0, render = function() end, locked = true }),
                }
                for _, element in elements do
                    expect(element:IsLocked()).to.equal(true)
                    element:Unlock()
                    expect(element:IsLocked()).to.equal(false)
                end
                local button = tab:CreateButton({ name = "Reason", description = "Start", locked = "Wait" })
                expect(button.descriptor.titleLabel.Text).to.equal("Wait")
                button:Unlock()
                expect(button.descriptor.titleLabel.Text).to.equal("Start")
            end)
        end)
    end
end
