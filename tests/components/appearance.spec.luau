local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local Window = helpers.requireComponent("window")
    local Rayfield = helpers.requireRayfield()
    local image = helpers.requireUtility("image")
    local variables = helpers.requireUtility("variables")
    describe("tag alignment and named icons", function()
        local window, secure, getAsset
        beforeEach(function()
            getAsset = getfenv().getcustomasset
            secure = variables.secureMode
            variables.secureMode = false
        end)
        afterEach(function()
            if window then
                window:Unload()
                window = nil
            end
            variables.secureMode = secure
            getfenv().getcustomasset = getAsset
        end)
        it("positions default tags beside the action strip", function()
            window = Window.new({ name = "Main" })
            window:CreateTag({ text = "Beta" })
            expect(window.tagContainer.Parent).to.equal(window.topbar)
            expect(window.tagContainer.AnchorPoint.X).to.equal(1)
            window.actionContainer.AbsoluteSize = Vector2.new(111, 24)
            window.actionContainer:GetPropertyChangedSignal("AbsoluteSize"):Fire()
            expect(window.tagContainer.Position.X.Offset).to.equal(-143)
        end)
        it("keeps left tags after the title", function()
            window = Window.new({ name = "Main", tagAlignment = "left", sidebarLayout = true })
            expect(window.tagContainer.Parent).to.equal(window.topContainer)
            expect(window.tagContainer.LayoutOrder).to.equal(2)
        end)
        it("requires getcustomasset even when secure mode is off", function()
            Rayfield:RegisterIcons("pack-a", { music = "icons/music.png" })
            Rayfield:RegisterIcons("pack-b", { music = "other/music.png" })
            getfenv().getcustomasset = nil
            expect(image.resolve("pack-a:music")).to.equal("")
            expect(image.resolve("rayfield:search")).to.equal("")
            expect(image.resolve("pack-a:missing")).to.equal("")
            expect(image.resolve(123)).to.equal("rbxassetid://123")
            getfenv().getcustomasset = function(path)
                return "custom://" .. path
            end
            expect(image.resolve("pack-a:music")).to.equal("custom://icons/music.png")
            variables.secureMode = true
            expect(image.resolve("pack-b:music")).to.equal("custom://other/music.png")
            local label = Instance.new("ImageLabel")
            image.assign(label, "Image", "pack-a:music")
            expect(label.Image).to.equal("custom://icons/music.png")
            getfenv().getcustomasset = nil
            expect(image.resolve("pack-a:music")).to.equal("")
        end)
        it("rejects direct IDs, URIs and traversal in packs", function()
            for _, bad in
                { 123, "rbxassetid://123", "rbxasset://test.png", "../file.png", "https://example.org/icon.png" }
            do
                local ok = pcall(function()
                    Rayfield:RegisterIcons("test", { bad = bad })
                end)
                expect(ok).to.equal(false)
            end
        end)
    end)
end
