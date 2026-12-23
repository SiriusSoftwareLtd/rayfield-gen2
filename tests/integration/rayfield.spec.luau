local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Rayfield = helpers.requireRayfield()
    local image = helpers.requireUtility("image")
    local variables = helpers.requireUtility("variables")

    describe("Rayfield init and themes", function()
        local originalSecureMode
        local originalPreload
        local originalLoadFont
        local window

        beforeEach(function()
            originalSecureMode = variables.secureMode
            originalPreload = image.preload
            originalLoadFont = variables.fontManager.loadFont
        end)

        afterEach(function()
            if window and not window.unloaded then
                window:Unload()
            end
            window = nil
            variables.secureMode = originalSecureMode
            image.preload = originalPreload
            variables.fontManager.loadFont = originalLoadFont
        end)

        it("closes the window a previous run of the same script left open", function()
            local properties = {
                name = "Rerun Hub",
                configuration = { autoSave = true, fileName = "Rerun", customFolder = "rerunFolder" },
            }
            -- the library is loaded once per run; the spec has one copy, so it relabels what the
            -- earlier windows registered as another load's
            local function nextRun()
                for _, entries in (_G :: any).__RAYFIELD_GEN2_WINDOWS or {} do
                    for _, entry in entries do
                        entry.owner = {}
                    end
                end
            end

            local first = Rayfield:CreateWindow(properties)
            local twin = Rayfield:CreateWindow(properties)
            expect(first.unloaded).never.to.equal(true)

            nextRun()
            local otherName = Rayfield:CreateWindow({ name = "Other Hub", configuration = properties.configuration })
            local otherFile = Rayfield:CreateWindow({
                name = "Rerun Hub",
                configuration = { autoSave = true, fileName = "Else", customFolder = "rerunFolder" },
            })
            local unsaved = Rayfield:CreateWindow({ name = "Rerun Hub" })
            expect(first.unloaded).never.to.equal(true)
            expect(twin.unloaded).never.to.equal(true)

            nextRun()
            window = Rayfield:CreateWindow(properties)
            expect(first.unloaded).to.equal(true)
            expect(twin.unloaded).to.equal(true)
            expect(window.unloaded).never.to.equal(true)
            expect(otherName.unloaded).never.to.equal(true)
            expect(otherFile.unloaded).never.to.equal(true)
            expect(unsaved.unloaded).never.to.equal(true)

            for _, other in { otherName, otherFile, unsaved } do
                other:Unload()
            end
        end)

        it("requires every built-in theme", function()
            for _, name in { "default", "amethyst", "cobalt", "ember", "frost", "rose" } do
                local theme = helpers.requireTheme(name)
                expect(type(theme)).to.equal("table")
                expect(theme.WindowColor).to.be.ok()
                expect(theme.AccentColor).to.be.ok()
            end
        end)

        it("pings a window's heartbeat only while the window is up", function()
            local heartbeat = helpers.requireUtility("heartbeat")
            local originalStart = heartbeat.start
            local started = {}
            heartbeat.start = function(target, alive)
                table.insert(started, { target = target, alive = alive })
                return true
            end

            local ok, err = pcall(function()
                variables.secureMode = false
                window = Rayfield:CreateWindow({ name = "Plain" })
                expect(#started).to.equal(0)
                window:Unload()

                local link = "https://www.sentivel.com/api/heartbeat/" .. string.rep("a", 64)
                window = Rayfield:CreateWindow({ name = "Monitored", heartbeat = link })
                expect(#started).to.equal(1)
                expect(started[1].target).to.equal(link)
                expect(started[1].alive()).to.equal(true)
                window:Unload()
                expect(started[1].alive()).to.equal(false)

                -- a gui torn down from outside, as a re-executed script does to the old copy
                window = Rayfield:CreateWindow({ name = "Monitored", heartbeat = link })
                expect(started[2].alive()).to.equal(true)
                window.screenGui.Parent = nil
                expect(started[2].alive()).to.equal(false)
                window:Unload()

                -- every window prop takes either casing
                window = Rayfield:CreateWindow({ Name = "Monitored", Heartbeat = link } :: any)
                expect(#started).to.equal(3)
                expect(started[3].target).to.equal(link)
            end)
            heartbeat.start = originalStart
            assert(ok, err)
        end)

        it("still flags a bad heartbeat link in Studio, and survives props that aren't a table", function()
            local log = helpers.requireUtility("log")
            local originalWarn = log.warn
            local warnings = {}
            log.warn = function(message)
                table.insert(warnings, message)
            end

            local ok, err = pcall(function()
                variables.secureMode = false
                window = Rayfield:CreateWindow({ name = "Heartbeat", heartbeat = string.rep("a", 64) })
                expect(#warnings).to.equal(0)
                window:Unload()

                window = Rayfield:CreateWindow({ name = "Heartbeat", heartbeat = "https://example.com/ping" })
                expect(#warnings).to.equal(1)
                expect(string.find(warnings[1], "only pings Sentivel", 1, true)).to.be.ok()
                window:Unload()

                window = Rayfield:CreateWindow(true :: any)
                expect(window).to.be.ok()
            end)
            log.warn = originalWarn
            assert(ok, err)
        end)

        it("creates a window through the public init module", function()
            variables.secureMode = false

            window = Rayfield:CreateWindow({
                name = "Init Window",
                subtitle = "Normal",
                configuration = {
                    autoSave = false,
                    autoLoad = false,
                },
            })

            expect(window.name).to.equal("Init Window")
            expect(window.hidden).to.equal(false)
            expect(window.hasShownOnce).to.equal(true)
        end)

        it("runs the secure-mode preload and font-swap branches deterministically", function()
            local preloadCalled = false
            local loadedWeights = {}

            variables.secureMode = true
            image.preload = function(onSettled)
                preloadCalled = true
                if onSettled then
                    onSettled(0)
                end
            end
            variables.fontManager.loadFont = function(_, _asset, weight)
                table.insert(loadedWeights, weight)
                return Font.new("font://secure", weight, Enum.FontStyle.Normal)
            end

            window = Rayfield:CreateWindow({
                name = "Secure Window",
                fallbackFont = Enum.Font.SourceSans,
                configuration = {
                    autoSave = false,
                    autoLoad = false,
                },
            })

            expect(preloadCalled).to.equal(true)
            expect(#loadedWeights).to.equal(2)
            expect(window.name).to.equal("Secure Window")
            expect(window.hidden).to.equal(false)
        end)

        it("keeps the cursor override off and locked under secure mode", function()
            local function cursorToggle()
                for _, element in window.rfSettings.elements do
                    if element.name == "Unlock cursor while open" then
                        return element
                    end
                end
                return nil
            end

            variables.secureMode = false
            window = Rayfield:CreateWindow({ name = "Plain" })
            local plain = cursorToggle()
            expect(plain).to.be.ok()
            expect(plain:IsLocked()).to.equal(false)
            expect(plain.value).to.equal(window.settings.mouseOverride)
            window:Unload()

            variables.secureMode = true
            image.preload = function(onSettled)
                if onSettled then
                    onSettled(0)
                end
            end
            variables.fontManager.loadFont = function(_, _asset, weight)
                return Font.new("font://secure", weight, Enum.FontStyle.Normal)
            end
            window = Rayfield:CreateWindow({ name = "Secure" })
            window.settings.mouseOverride = true
            local secure = cursorToggle()
            expect(secure).to.be.ok()
            expect(secure:IsLocked()).to.equal(true)
            expect(secure.value).to.equal(false)

            -- the game locks the mouse; secure mode must leave it locked
            local uis = variables.userInputService
            local before = uis.MouseBehavior
            uis.MouseBehavior = Enum.MouseBehavior.LockCenter
            window._freeMouse()
            local after = uis.MouseBehavior
            uis.MouseBehavior = before
            expect(after).to.equal(Enum.MouseBehavior.LockCenter)
        end)
    end)
end
