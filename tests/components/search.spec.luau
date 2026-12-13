local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local locale = helpers.requireUtility("locale")

    describe("window search", function()
        local window

        beforeEach(function()
            window = Window.new({ name = "Search Spec", configuration = { autoSave = false, autoLoad = false } })
        end)

        afterEach(function()
            window:Unload()
            locale.strings["zz-search"] = nil
            locale.setActive("en")
        end)

        local function open()
            window:Show()
            window.searchAction.callback()
        end

        local function filter(query)
            window.searchInput.Text = query
            window.searchInput:GetPropertyChangedSignal("Text"):Fire()
        end

        it("finds abbreviations and single typos in longer words", function()
            local tab = window:CreateTab({ name = "Audio" })
            local control = tab:CreateButton({ name = "Music Volume" })
            open()
            for _, query in { "MsCvl", "voluem", "volime", "volumee", "volme", "volxume" } do
                filter(query)
                expect(control.main.Visible).to.equal(true)
            end
            for _, query in { "vouxxe", "axio", ".*", "[", "musicau" } do
                filter(query)
                expect(window.searchEmpty.Visible).to.equal(true)
            end
        end)

        it("searches source and localized names, descriptions and tab names", function()
            window:RegisterTranslations({
                ["zz-search"] = { Audio = "Klang", Music = "Melodie", Volume = "Lautstärke" },
            })
            local tab = window:CreateTab({ name = "Audio" })
            local control = tab:CreateButton({ name = "Music", description = "Volume" })
            local other = window:CreateTab({ name = "Display" }):CreateToggle({ name = "Brightness" })
            open()
            filter("Klang")
            expect(control.main.Visible).to.equal(false)
            window:SetLocale("zz-search")
            expect(control.main.Visible).to.equal(true)
            for _, query in { "Audio", "Music", "Volume", "Melodie", "Lautstärke" } do
                filter(query)
                expect(control.main.Visible).to.equal(true)
                expect(control.descriptor.main.Visible).to.equal(true)
                expect(other.main.Visible).to.equal(false)
            end
            control:SetDescription("Balance")
            expect(control.main.Visible).to.equal(false)
            filter("Spatial")
            control:SetName("Spatial")
            expect(control.main.Visible).to.equal(true)
        end)

        it("only matches visible nested controls and never joins sibling fields", function()
            local tab = window:CreateTab({ name = "Home" })
            local group = tab:CreateGroup()
            local column = group:CreateGroup({ direction = "column" })
            local child = column:CreateButton({ name = "Alpha", aliases = { "Sprint", "Dash" } })
            column:CreateButton({ name = "Beta" })
            open()
            filter("AlphaBeta")
            expect(group.main.Visible).to.equal(false)
            filter("DASH")
            expect(group.main.Visible).to.equal(true)
            child:SetVisible(false)
            expect(group.main.Visible).to.equal(false)
            child:SetVisible(true)
            expect(group.main.Visible).to.equal(true)
        end)
    end)
end
