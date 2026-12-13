local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS
return function()
    local Window = helpers.requireComponent("window")
    describe("developer controls", function()
        local w, tab
        beforeEach(function()
            w = Window.new({ name = "Developer", configuration = { autoSave = false, autoLoad = false } })
            tab = w:CreateTab({ name = "Main" })
            w.hidden = false
        end)
        afterEach(function()
            if not w.unloaded then
                w:Unload()
            end
        end)

        it("combines manual visibility, dependencies, search and section state", function()
            local source = tab:CreateToggle({ name = "Effects" })
            local section = tab:CreateSection({ name = "Audio", collapsible = true })
            local child = tab:CreateSlider({ name = "Gain", description = "Level", visibleWhen = source })
            expect(child.main.Visible).to.equal(false)
            w.searchAction.callback()
            w.searchInput.Text = "gain"
            expect(child.main.Visible).to.equal(false)
            source:Set(true, true)
            expect(child.main.Visible).to.equal(true)
            child:SetName("Volume")
            expect(child.main.Visible).to.equal(false)
            child:SetVisible(false)
            w.searchAction.callback()
            expect(child.main.Visible).to.equal(false)
            section:Collapse()
            child:SetVisible(true)
            expect(child.main.Visible).to.equal(false)
            section:Expand()
            expect(child.descriptor.main.Visible).to.equal(true)
            expect(child.title.Text).to.equal("Volume")
            expect(w.controls.Gain).to.equal(child)
        end)

        it("keeps explicit locks independent of enabledWhen and SetEnabled", function()
            local source = tab:CreateSlider({ value = 1, range = { 0, 10 } })
            local child = tab:CreateButton({
                enabledWhen = {
                    source = source,
                    test = function(n)
                        return n > 3
                    end,
                },
            })
            expect(child:IsLocked()).to.equal(true)
            child:Lock("Wait")
            source:Set(6, true)
            expect(child:IsLocked()).to.equal(true)
            child:Unlock()
            expect(child:IsLocked()).to.equal(false)
            child:SetEnabled(false)
            source:Reset()
            source:Set(5)
            expect(child:IsLocked()).to.equal(true)
            child:SetEnabled(true)
            expect(child:IsLocked()).to.equal(false)
        end)

        it("updates captions and drops grouped controls and listeners once", function()
            local group = tab:CreateGroup({ direction = "column" })
            local child = group:CreateToggle({ name = "First" })
            local connection = child:OnChanged(function() end)
            child:SetDescription("New")
            expect(child.descriptor.titleLabel.Text).to.equal("New")
            child:Lock("Locked")
            child:SetDescription("Revised")
            child:Unlock()
            expect(child.descriptor.titleLabel.Text).to.equal("Revised")
            child:SetDescription(nil)
            expect(child.descriptor).to.equal(nil)
            child:SetIcon(123)
            expect(child.iconLabel.Visible).to.equal(true)
            child:SetIcon(nil)
            expect(child.iconLabel.Visible).to.equal(false)
            group:Destroy()
            group:Destroy()
            expect(connection.Connected).to.equal(false)
            expect(w.controls.First).to.equal(nil)
            expect(#tab.elements).to.equal(0)
        end)

        it("tears down active results and observers before later changes", function()
            local source = tab:CreateToggle({ name = "Music" })
            local child = tab:CreateInput({ name = "Track", visibleWhen = source, description = "Song" })
            w.searchAction.callback()
            child:Destroy()
            source:Set(true)
            expect(w._searching).to.equal(false)
            expect(#source._valueEvents.observers).to.equal(0)
            expect(w.controls.Track).to.equal(nil)
            expect(#tab.elements).to.equal(1)
        end)

        it("updates custom values on restore, reset and theme changes and cleans up on unload", function()
            local clean, updates = 0, 0
            local connection
            w._loadedConfig = { speed = 5 }
            local custom = tab:CreateCustom({
                name = "Speed",
                value = 1,
                flag = "speed",
                height = 55,
                render = function(frame, control)
                    connection = control:Connect(frame:GetPropertyChangedSignal("Name"), function() end)
                    return function()
                        clean += 1
                    end
                end,
                update = function(frame, value, theme)
                    frame.Name = tostring(value)
                    frame.BackgroundColor3 = theme.ContentColor
                    updates += 1
                end,
            })
            expect(custom.value).to.equal(5)
            expect(custom.main.Size.Y.Offset).to.equal(55)
            custom:Reset()
            expect(custom.main.Name).to.equal("1")
            w:ChangeTheme("frost")
            expect(updates).to.equal(4)
            w:Unload()
            expect(clean).to.equal(1)
            expect(connection.Connected).to.equal(false)
        end)

        it("compares dropdown choices using the callback value and preserves manual hiding", function()
            local choices = tab:CreateDropdown({ name = "Mode", options = { "A", "B" }, value = "A" })
            local text = tab:CreateText({
                name = "Caption",
                visibleWhen = {
                    source = choices,
                    test = function(v)
                        return v == "B"
                    end,
                },
            })
            expect(text.main.Visible).to.equal(false)
            choices:Set("B", true)
            expect(text.main.Visible).to.equal(true)
            text:SetIcon(100)
            text:SetName("New")
            expect(text.title.Text).to.equal("New")
            text:SetIcon(nil)
            text:SetVisible(false)
            choices:Reset()
            choices:Set("B")
            expect(text.main.Visible).to.equal(false)
        end)

        it("keeps numeric-only legacy inputs at the original height", function()
            local input = tab:CreateInput({ numeric = true, value = "2" })
            input:Set("invalid")
            expect(input.value).to.equal("2")
            expect(input.errorLabel).to.equal(nil)
        end)

        it("releases progress and console descriptors on either removal API", function()
            local progress = tab:CreateProgress({ description = "Download", indeterminate = true })
            local console = tab:CreateConsole({ description = "Output" })
            progress:Remove()
            console:Remove()
            expect(#tab.elements).to.equal(0)
            expect(progress._sweep).to.equal(nil)
        end)

        it("rolls back a failed custom render", function()
            local before = #w.instances
            local ok = pcall(function()
                tab:CreateCustom({
                    value = false,
                    flag = "bad",
                    render = function()
                        error("render")
                    end,
                })
            end)
            expect(ok).to.equal(false)
            expect(#w.instances).to.equal(before)
            expect(w.controls.bad).to.equal(nil)
        end)
    end)
end
