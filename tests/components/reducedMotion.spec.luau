local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local input = helpers.services.UserInputService
    local tweens = helpers.requireUtility("variables").tweenService
    local create = tweens.Create

    describe("Reduced motion", function()
        local w, toggle, mouse

        beforeEach(function()
            mouse = input:GetMouseLocation()
            w = Window.new({ name = "Motion" })
            w.SaveSettings = function() end
            for _, control in w.rfSettings.elements do
                if control.name == "Reduced motion" then
                    toggle = control
                end
            end
        end)

        afterEach(function()
            tweens.Create = create
            input._setMouseLocation(mouse)
            w:Unload()
            toggle = nil
        end)

        it("leaves animation on by default and saves both choices", function()
            local saved = {}
            w.SaveSettings = function()
                table.insert(saved, w.settings.reducedMotion)
            end
            expect(toggle.value).to.equal(false)
            toggle:Set(true)
            expect(saved[1]).to.equal(true)
            expect(w.elementsLayout.Animated).to.equal(false)
            toggle:Set(false)
            expect(saved[2]).to.equal(false)
            expect(w.elementsLayout.Animated).to.equal(true)
        end)

        it("opens, folds and restores without tweening the frame or section", function()
            toggle:Set(true)
            local tab = w:CreateTab({ name = "Main" })
            local section = tab:CreateSection({ name = "Audio", collapsible = true })
            local row = tab:CreateToggle({ name = "Music" })
            local moves = 0
            tweens.Create = function(service, instance, info, props)
                if instance == w.main or instance == section.chevron or instance == w.drag.drag then
                    moves += 1
                end
                return create(service, instance, info, props)
            end
            w:Show()
            expect(w:_interactive()).to.equal(true)
            expect(w.main.Visible).to.equal(true)
            expect(w.main.Size).to.equal(w.size)
            expect(w.main.BackgroundTransparency).to.equal(0)
            section:Collapse()
            expect(row.main.Visible).to.equal(false)
            section:Expand()
            expect(row.main.Visible).to.equal(true)
            w:ToggleMinimise()
            expect(w.elements.Visible).to.equal(false)
            w:ToggleMinimise()
            expect(w.elements.Visible).to.equal(true)
            w:Hide()
            expect(w.collapsedInteract.Visible).to.equal(true)
            expect(w.topbar.Visible).to.equal(false)
            w:Show()
            expect(w:_interactive()).to.equal(true)
            expect(w.topbar.Visible).to.equal(true)
            expect(w.main.Size).to.equal(w.size)
            expect(moves).to.equal(0)
        end)

        it("keeps the bottom handle and window together on each frame", function()
            toggle:Set(true)
            w:Show()
            w.settings.keepOnScreen = false
            input._setMouseLocation(Vector2.new(100, 80))
            local press = { UserInputType = Enum.UserInputType.MouseButton1 }
            w.drag.dragInteract.InputBegan:Fire(press)
            helpers.services.RunService.RenderStepped:Fire(1 / 60)
            local start = w.main.Position.X.Offset
            input._setMouseLocation(Vector2.new(300, 80))
            helpers.services.RunService.RenderStepped:Fire(1 / 60)
            expect(w.main.Position.X.Offset).to.equal(start + 200)
            expect(w.drag.drag.Position.X.Offset).to.equal(start + 200)
            input.InputEnded:Fire(press)
        end)
    end)
end
