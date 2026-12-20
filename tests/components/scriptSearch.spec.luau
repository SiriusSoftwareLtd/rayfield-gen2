local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local scriptSearch = helpers.requireComponent("scriptSearch")

    describe("script search helpers", function()
        it("buckets a player the same way every time, inside 0..1", function()
            local a = scriptSearch.bucket(1)
            expect(scriptSearch.bucket(1)).to.equal(a)
            expect(a >= 0 and a < 1).to.equal(true)
            expect(scriptSearch.bucket(2) ~= a).to.equal(true)
        end)

        it("gates on the option, the flag and the executor", function()
            local base = { secure = false, studio = false, hasRequest = true }
            local function gate(extra)
                local opts = table.clone(base)
                for k, v in extra do
                    opts[k] = v
                end
                return scriptSearch.gate(opts)
            end
            expect(gate({})).to.equal("ab")
            expect(gate({ flag = true })).to.equal("on")
            expect(gate({ flag = false })).to.equal("off")
            expect(gate({ disabled = true, flag = true })).to.equal("off")
            expect(gate({ secure = true, flag = true })).to.equal("off")
            expect(gate({ studio = true, flag = true })).to.equal("off")
            expect(gate({ hasRequest = false, flag = true })).to.equal("off")
        end)
    end)

    describe("script search action", function()
        local Window = helpers.requireComponent("window")
        local variables = helpers.requireUtility("variables")
        local window, secure, load

        beforeEach(function()
            secure = variables.secureMode
            variables.secureMode = false
            load = scriptSearch.load
        end)
        afterEach(function()
            if window then
                window:Unload()
                window = nil
            end
            scriptSearch.load = load
            variables.secureMode = secure
        end)

        it("pins the module URL to the Rayfield repo", function()
            expect(string.match(scriptSearch.URL, "^https://raw%.githubusercontent%.com/SiriusSoftwareLtd/Rayfield/")).to.be.ok()
            expect(string.match(scriptSearch.URL, "/scriptsearch%.lua$")).to.be.ok()
        end)

        it("loads the shared module once, toggles it and destroys it with the window", function()
            local loads, made, toggles, destroyed = 0, nil, 0, false
            local open = false
            scriptSearch.load = function()
                loads += 1
                return {
                    new = function(opts)
                        made = opts
                        return {
                            toggle = function()
                                toggles += 1
                                open = not open
                            end,
                            isOpen = function()
                                return open
                            end,
                            close = function()
                                open = false
                            end,
                            destroy = function()
                                destroyed = true
                            end,
                        }
                    end,
                }
            end
            window = Window.new({ name = "Main" })
            scriptSearch.attach(window, function() end)
            expect(window.scriptsAction).to.be.ok()

            scriptSearch.toggle(window)
            scriptSearch.toggle(window)
            expect(loads).to.equal(1)
            expect(toggles).to.equal(2)
            expect(made.client).to.equal("rayfield-gen2")
            expect(made.parent).to.equal(window.screenGui.Parent)
            expect(made.displayOrder > window.screenGui.DisplayOrder).to.equal(true)
            expect(type(made.notify)).to.equal("function")
            expect(type(made.track)).to.equal("function")

            scriptSearch.toggle(window)
            expect(window.scriptsAction.isLit()).to.equal(true)
            scriptSearch.close(window)
            expect(open).to.equal(false)

            window:Unload()
            window = nil
            expect(destroyed).to.equal(true)
        end)

        it("reports roscripts_shown on attach and passes the popout's events to SIA", function()
            local seen, made = {}, nil
            scriptSearch.load = function()
                return {
                    new = function(opts)
                        made = opts
                        return {
                            toggle = function() end,
                            isOpen = function()
                                return false
                            end,
                            close = function() end,
                            destroy = function() end,
                        }
                    end,
                }
            end
            window = Window.new({ name = "Main" })
            window._sia = {
                track = function(_, name)
                    table.insert(seen, name)
                end,
            }
            scriptSearch.attach(window, function() end)
            expect(seen[1]).to.equal("roscripts_shown")
            scriptSearch.toggle(window)
            made.track("roscripts_open")
            made.track("roscripts_search")
            expect(table.concat(seen, ",")).to.equal("roscripts_shown,roscripts_open,roscripts_search")
            window._sia = nil
            made.track("roscripts_run") -- no SIA: nothing to throw
        end)

        it("keeps the Lucide icon when the Central icon can't be cached", function()
            scriptSearch.load = load
            window = Window.new({ name = "Main" })
            scriptSearch.attach(window, function() end)
            expect(window.scriptsAction.iconLabel.Image).to.be.ok()
        end)

        it("makes no handle when the module can't load", function()
            scriptSearch.load = function()
                return nil
            end
            window = Window.new({ name = "Main" })
            scriptSearch.attach(window, function() end)
            scriptSearch.toggle(window)
            expect(window._scriptsHandle).never.to.be.ok()
        end)
    end)
end
