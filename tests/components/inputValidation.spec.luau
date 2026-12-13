local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    describe("input validation", function()
        local window, tab

        beforeEach(function()
            window = Window.new({ name = "Input tests", configuration = { autoSave = false, autoLoad = false } })
            tab = window:CreateTab({ name = "Main" })
        end)

        afterEach(function()
            window:Unload()
        end)

        it("checks inclusive bounds after evaluating expressions and reverts invalid edits", function()
            local calls = {}
            local input = tab:CreateInput({
                name = "Amount",
                description = "Number of items",
                min = 0,
                max = 8,
                value = "1",
                callback = function(text)
                    table.insert(calls, text)
                end,
            })
            input.input.Text = "9"
            input.input.FocusLost:Fire()
            expect(input.input.Text).to.equal("1")
            expect(input.value).to.equal("1")
            expect(input.errorLabel.Visible).to.equal(true)
            expect(input.descriptor.titleLabel.Text).to.equal("Number of items")
            expect(input:Set(-1)).to.equal(false)
            expect(input:Set("1e999")).to.equal(false)
            expect(#calls).to.equal(0)
            input.input.Focused:Fire()
            expect(input.errorLabel.Visible).to.equal(false)
            input.input.Text = "2^3"
            input.input.FocusLost:Fire()
            expect(calls[1]).to.equal("8")
            expect(input:Set(0)).to.equal(true)
            expect(calls[2]).to.equal("0")
        end)

        it("counts Unicode codepoints and checks Lua patterns before custom validation", function()
            local checks = 0
            local input = tab:CreateInput({
                MaxLength = 2,
                Pattern = "^a",
                Validate = function(text)
                    checks += 1
                    return text ~= "ab", "Name is taken"
                end,
            })
            expect(input:Set("a界字")).to.equal(false)
            expect(input:Set("bb")).to.equal(false)
            expect(checks).to.equal(0)
            local ok, reason = input:Set("ab")
            expect(ok).to.equal(false)
            expect(reason).to.equal("Name is taken")
            expect(input.errorLabel.Text).to.equal(reason)
            expect(input:Set("a界")).to.equal(true)
            expect(input.errorLabel.Visible).to.equal(false)
            expect(input.value).to.equal("a界")
        end)

        it("ignores invalid config and silent updates without showing an error", function()
            window._loadedConfig = { code = "bad" }
            local input = tab:CreateInput({ name = "Code", flag = "code", value = "A", pattern = "^%u$" })
            expect(input:Set("bad", true)).to.equal(false)
            expect(input.value).to.equal("A")
            expect(input.errorLabel).to.equal(nil)
        end)

        it("rejects malformed patterns and failing validators without exposing exceptions", function()
            local input = tab:CreateInput({ pattern = "[" })
            expect(input:Set("x")).to.equal(false)
            local custom = tab:CreateInput({
                name = "Other",
                validate = function()
                    error("internal")
                end,
            })
            expect(custom:Set("x")).to.equal(false)
            expect(custom.errorLabel.Text).to.equal("Invalid value.")
        end)
    end)
end
