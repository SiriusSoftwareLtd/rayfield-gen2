local helpers = (_G :: any).__RAYFIELD_TEST_HELPERS

return function()
    local catalog = helpers.requireUtility("iconCatalog")
    local image = helpers.requireUtility("image")
    local filesystem = helpers.requireUtility("filesystem")
    local variables = helpers.requireUtility("variables")
    local resolver = variables.assetResolver
    local function index(initial, rows)
        return "RF2 " .. initial .. " " .. #rows .. "\n" .. rows
    end
    local indexes = {
        d = index("d", "#3\nldog\n"),
        h = index("h", "#5\nlhouse\nphouse\nthouse\n#9\npheart-fill\n"),
        s = index("s", "#6\nlsearch\n#8\nlsettings\ntsettings\n#16\nfsettings-20-filled\n"),
        b = index("b", "#12\ntbrand-discord\n"),
        c = index("c", "#4\nlcord\nlcard\n"),
        z = index("z", "#4\nlzoom\n"),
    }
    local function load(initial)
        return indexes[initial]
    end
    describe("icon providers", function()
        it("prefers exact names and respects explicit providers", function()
            expect(catalog.find("", "house", load)).to.equal("lucide/house")
            expect(catalog.find("ph", "house", load)).to.equal("phosphor/house")
            expect(catalog.find("tabler", "house", load)).to.equal("tabler/house")
            expect(catalog.find("fluent", "settings-filled", load)).to.equal("fluent/settings-20-filled")
            expect(catalog.find("", "discord", load)).to.equal("tabler/brand-discord")
            expect(catalog.find("unknown", "house", load)).to.equal(nil)
            expect(catalog.find("lucide", "heart-fill", load)).to.equal(nil)
            expect(catalog.find("", "../x", load)).to.equal(nil)
            expect(catalog.find("", "missing", load)).to.equal(nil)
        end)
        it("normalizes common spelling styles and declines ambiguous typos", function()
            for _, raw in { "HeartFill", "HEART_FILL", " heart fill " } do
                expect(catalog.normalize(raw)).to.equal("heart-fill")
            end
            expect(catalog.find("", "heartfill", load)).to.equal("phosphor/heart-fill")
            expect(catalog.find("", "setings", load)).to.equal("lucide/settings")
            expect(catalog.find("", "setttings", load)).to.equal("lucide/settings")
            expect(catalog.find("", "serach", load)).to.equal("lucide/search")
            expect(catalog.find("", "cird", load)).to.equal(nil)
            expect(catalog.find("", "car", load)).to.equal(nil)
        end)
        local files, downloads, calls, oldAsset, oldRequest, oldFS
        beforeEach(function()
            files, downloads, calls = {}, {}, 0
            oldAsset = getfenv().getcustomasset
            oldRequest = resolver.getAssetContentFromUrl
            oldFS = table.clone(filesystem)
            filesystem.ensureFolder = function() end
            filesystem.isfile = function(path)
                return files[path] ~= nil
            end
            filesystem.writefile = function(path, data)
                files[path] = data
            end
            filesystem.readfile = function(path)
                return files[path]
            end
            getfenv().getcustomasset = function(path)
                calls += 1
                return "custom://" .. path
            end
            resolver.getAssetContentFromUrl = function(_, url)
                table.insert(downloads, url)
                local initial = url:match("/index/(%w)%.txt$")
                if initial then
                    return load(initial)
                end
                return "\137PNG\r\n\26\nimage"
            end
        end)
        afterEach(function()
            getfenv().getcustomasset = oldAsset
            resolver.getAssetContentFromUrl = oldRequest
            for key, val in oldFS do
                filesystem[key] = val
            end
        end)
        it("downloads only the required index and PNG, sharing the local asset across aliases", function()
            local asset = getfenv().getcustomasset
            getfenv().getcustomasset = nil
            expect(image.resolve("house")).to.equal("")
            expect(#downloads).to.equal(0)
            getfenv().getcustomasset = asset
            local uri = image.resolve("house")
            expect(uri:sub(1, 9)).to.equal("custom://")
            expect(image.resolve("Lucide:House")).to.equal(uri)
            expect(#downloads).to.equal(2)
            expect(downloads[2]:match("assets/.*$")).to.equal("assets/lucide/h/i-house.png")
            expect(calls).to.equal(1)
            expect(image.resolve("Phosphor:HeartFill"):match("phosphor%-heart%-fill%.png$") ~= nil).to.equal(true)
            expect(#downloads).to.equal(3)
            getfenv().getcustomasset = nil
            expect(image.resolve("house")).to.equal("")
        end)
        it("shares pending requests and never overwrites a newer assignment", function()
            local fetch = resolver.getAssetContentFromUrl
            local thread
            resolver.getAssetContentFromUrl = function(self, url)
                if url:match("%.png$") then
                    thread = coroutine.running()
                    coroutine.yield()
                end
                return fetch(self, url)
            end
            local first, second = { Image = "" }, { Image = "" }
            image.assign(first, "Image", "zoom")
            image.assign(second, "Image", "zoom")
            image.assign(first, "Image", "rbxasset://other")
            assert(coroutine.resume(thread))
            expect(first.Image).to.equal("rbxasset://other")
            expect(second.Image:sub(1, 9)).to.equal("custom://")
            expect(calls).to.equal(1)
        end)
        it("retries invalid indexes and rejects non-PNG responses", function()
            resolver.getAssetContentFromUrl = function()
                return "<html>"
            end
            expect(image.resolve("card")).to.equal("")
            resolver.getAssetContentFromUrl = function(_, url)
                return if url:match("%.txt$") then indexes.c else "bad"
            end
            expect(image.resolve("card")).to.equal("")
            expect(calls).to.equal(0)
            resolver.getAssetContentFromUrl = function(_, _, _, forced)
                return if forced then "\137PNG\r\n\26\nimage" else "bad"
            end
            expect(image.resolve("card"):sub(1, 9)).to.equal("custom://")
            expect(image.resolve("unknown:card")).to.equal("")
        end)
    end)
end
