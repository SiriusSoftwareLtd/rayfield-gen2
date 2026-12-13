local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")

    describe("collapsible sections", function()
        local window, tab

        beforeEach(function()
            window = Window.new({ name = "Sections" })
            window.hidden = false
            tab = window:CreateTab({ name = "Main" })
        end)

        afterEach(function()
            window:Unload()
        end)

        it("keeps plain headings passive and outside the flag registry", function()
            local section = tab:CreateSection({ name = "General", flag = "unused" })
            section:Toggle()
            expect(section.main.ClassName).to.equal("Frame")
            expect(section:IsCollapsed()).to.equal(false)
            expect(window.controls.unused).to.equal(nil)
        end)

        it("folds only the following elements up to the next heading", function()
            local before = tab:CreateText({ title = "Before" })
            local section = tab:CreateSection({ name = "General", collapsed = true })
            local inside = tab:CreateText({ title = "Inside" })
            local boundary = tab:CreateSection({ name = "Other" })
            local after = tab:CreateText({ title = "After" })
            expect(before.main.Visible).to.equal(true)
            expect(section.main.Visible).to.equal(true)
            expect(inside.main.Visible).to.equal(false)
            expect(boundary.main.Visible).to.equal(true)
            expect(after.main.Visible).to.equal(true)
            section.main.MouseButton1Click:Fire()
            expect(inside.main.Visible).to.equal(true)
            expect(section.chevron.Rotation).to.equal(180)
            section:Collapse()
            expect(inside.main.Visible).to.equal(false)
            expect(section.chevron.Rotation).to.equal(0)
            inside:MoveToBottom()
            expect(inside.main.Visible).to.equal(true)
        end)

        it("keeps a nested section inside its column and hides descriptions with controls", function()
            local column = tab:CreateGroup({ direction = "column" })
            local section = column:CreateSection({ name = "Display", collapsible = true })
            local toggle = column:CreateToggle({ name = "Labels", description = "Label text" })
            local outside = tab:CreateText({ title = "Outside" })
            section:Toggle()
            expect(toggle.main.Visible).to.equal(false)
            expect(toggle.descriptor.main.Visible).to.equal(false)
            expect(outside.main.Visible).to.equal(true)
            section:Expand()
            expect(toggle.descriptor.main.Visible).to.equal(true)
        end)

        it("reveals folded controls and drops the flag when the heading is removed", function()
            local section = tab:CreateSection({ name = "Audio", collapsed = true, flag = "fold" })
            local inside = tab:CreateText({ title = "Music" })
            expect(inside.main.Visible).to.equal(false)
            section:Destroy()
            expect(inside.main.Visible).to.equal(true)
            expect(window.controls.fold).to.equal(nil)
        end)

        describe("section motion", function()
            local service = helpers.requireUtility("variables").tweenService
            local create = service.Create
            local pending

            beforeEach(function()
                pending = {}
                service.Create = function(svc, instance, info, targets)
                    local tween = create(svc, instance, info, targets)
                    if instance.Name == "SectionFold" or targets.Rotation ~= nil then
                        tween.Play = function()
                            pending[instance] = tween
                        end
                    end
                    return tween
                end
            end)

            afterEach(function()
                service.Create = create
            end)

            it("animates the full height including gaps and reverses from the current position", function()
                local section = tab:CreateSection({ name = "Audio", collapsible = true })
                local child = tab:CreateToggle({ name = "Music", description = "Level" })
                local nextHeader = tab:CreateSection({ name = "Gameplay" })
                child.main.AbsoluteSize = Vector2.new(320, 41)
                child.descriptor.main.AbsoluteSize = Vector2.new(320, 27)
                section:Collapse()
                local clip = child.main.Parent
                expect(clip.ClipsDescendants).to.equal(true)
                expect(clip.Size.Y.Offset).to.equal(20 + 7 + 41 + 7 + 27)
                expect(child.descriptor.main.Parent).to.equal(clip)
                expect(child.main.Visible).to.equal(true)
                expect(nextHeader.main.Parent).to.equal(tab.tabPage)
                local old = pending[clip]
                expect(old._targetProperties.Size.Y.Offset).to.equal(20)
                expect(pending[section.chevron]._targetProperties.Rotation).to.equal(0)
                clip.Size = UDim2.fromOffset(320, 56)
                section.chevron.Rotation = 72
                section:Expand()
                expect(clip.Size.Y.Offset).to.equal(56)
                expect(section.chevron.Rotation).to.equal(72)
                expect(pending[section.chevron]._targetProperties.Rotation).to.equal(180)
                expect(pending[clip]._targetProperties.Size.Y.Offset).to.equal(102)
                old.Completed:Fire(Enum.PlaybackState.Completed)
                expect(child.main.Parent).to.equal(clip)
                pending[clip].Completed:Fire(Enum.PlaybackState.Completed)
                expect(child.main.Parent).to.equal(tab.tabPage)
                expect(child.descriptor.main.Parent).to.equal(tab.tabPage)
                expect(child.main.Visible).to.equal(true)
                expect(section.chevron.Rotation).to.equal(180)
                expect(tab._folding).to.equal(nil)
            end)

            it("settles the fold before search or destruction can reparent a row", function()
                local section = tab:CreateSection({ name = "Audio", collapsible = true })
                local row = tab:CreateToggle({ name = "Music" })
                section:Collapse()
                window.searchAction.callback()
                expect(tab._folding).to.equal(nil)
                expect(row.main.Visible).to.equal(false)
                window.searchAction.callback()
                section:Expand()
                expect(row.main.Parent.Name).to.equal("SectionFold")
                section:Destroy()
                expect(row.main.Parent).to.equal(tab.tabPage)
                expect(row.main.Visible).to.equal(true)
            end)
        end)

        it("restores late headings and tracks changes through Flags", function()
            window._loadedConfig = { section_General = true, private = true }
            local section = tab:CreateSection({ name = "General", collapsible = true })
            expect(section:IsCollapsed()).to.equal(true)
            section:Expand()
            expect(window.Flags.section_General).to.equal(false)
            window.Flags.section_General = true
            expect(section:IsCollapsed()).to.equal(true)
            section:Set("false")
            expect(section:IsCollapsed()).to.equal(true)
            local private = tab:CreateSection({ Collapsible = true, Flag = "private", ForgetState = true })
            expect(private:IsCollapsed()).to.equal(false)
            expect(window.controls.private).to.equal(nil)
        end)
    end)
end
