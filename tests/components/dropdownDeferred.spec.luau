local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")

    local function options(count)
        local names = {}
        for index = 1, count do
            names[index] = "Choice " .. index
        end
        return names
    end

    describe("large dropdowns", function()
        local window, tab
        beforeEach(function()
            window = Window.new({ name = "Options", configuration = { autoSave = false, autoLoad = false } })
            tab = window:CreateTab({ name = "Main" })
        end)
        afterEach(function()
            window:Unload()
        end)

        it("keeps selection and search current before building the rows", function()
            local changes = {}
            local drop = tab:CreateDropdown({
                name = "Choice",
                options = options(100),
                value = "Choice 90",
                forgetState = true,
                callback = function(value)
                    table.insert(changes, value)
                end,
            })
            expect(#drop._optionFrames).to.equal(0)
            expect(drop.selectedLabel.Text).to.equal("Choice 90")
            drop:Set("Pending", true)
            drop:_applyFilter("pend")
            expect(drop.emptyLabel.Visible).to.equal(true)
            drop:Add("Pending")
            expect(changes[1]).to.equal("Pending")
            expect(drop.emptyLabel.Visible).to.equal(false)
            drop:Remove("Choice 1")
            expect(#drop._optionFrames).to.equal(0)
            expect(#drop:_visibleOptions()).to.equal(1)
            drop:_open()
            expect(#drop._optionFrames).to.equal(100)
            expect(drop._optionFrames[1].frame.Visible).to.equal(false)
            local last = drop._optionFrames[100]
            expect(last.name).to.equal("Pending")
            expect(last.frame.Visible).to.equal(true)
            expect(last.title.TextTransparency).to.equal(0)
            drop:_close()
            drop:_open()
            expect(drop._optionFrames[100]).to.equal(last)
        end)

        it("drops the initial rows when Add grows a closed list past the limit", function()
            local drop = tab:CreateDropdown({ options = options(32), forgetState = true })
            expect(#drop._optionFrames).to.equal(32)
            drop:Add("Extra")
            expect(#drop._optionFrames).to.equal(0)
            drop:Refresh(options(2))
            expect(#drop._optionFrames).to.equal(2)
            drop:_open()
            drop:Add("Last")
            expect(drop._optionFrames[3].name).to.equal("Last")
        end)

        it("defers long lists loaded by Refresh and reuses mounted rows after closing", function()
            local drop = tab:CreateDropdown({ options = { "A" }, multiSelect = true, forgetState = true })
            drop:Set({ "Choice 10", "Choice 64" }, true)
            drop:Refresh(options(64))
            expect(#drop.value).to.equal(2)
            expect(#drop._optionFrames).to.equal(0)
            drop:Remove("Choice 10")
            drop:Refresh(options(65))
            expect(drop.selectedLabel.Text).to.equal("Choice 64")
            drop:_open()
            local row = drop._optionFrames[64]
            row.interact.MouseButton1Click:Fire()
            expect(#drop.value).to.equal(0)
            drop:_close()
            drop:Refresh(options(70))
            expect(drop._optionFrames[64]).to.equal(row)
            expect(#drop._optionFrames).to.equal(70)
        end)
    end)
end
