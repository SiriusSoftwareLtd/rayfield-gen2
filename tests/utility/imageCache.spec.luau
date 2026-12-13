local requireUtility = (_G :: any).__RAYFIELD_TEST_HELPERS.requireUtility

return function()
    local imageCache = requireUtility("imageCache")
    local filesystem = requireUtility("filesystem")
    local variables = requireUtility("variables")
    local constants = requireUtility("constants")

    describe("utility.imageCache", function()
        local pathUtility = requireUtility("path")

        -- the module's manifest is one entry per unique icon id
        local manifestSize = 0
        do
            local seen = {}
            for _, id in constants.icons do
                if not seen[id] then
                    seen[id] = true
                    manifestSize += 1
                end
            end
        end

        local originalFilesystem
        local originalGetCustomAsset
        local originalAssetResolver
        local originalJsonDecode
        local originalWait
        local originalOnCached
        local files

        beforeEach(function()
            files = {}
            table.clear(imageCache.rewrites)
            originalOnCached = imageCache.onCached
            imageCache.onCached = nil

            originalFilesystem = {
                ensureFolder = filesystem.ensureFolder,
                isfile = filesystem.isfile,
                writefile = filesystem.writefile,
            }
            originalGetCustomAsset = getfenv().getcustomasset
            originalAssetResolver = {
                getAssetContentFromUrl = variables.assetResolver.getAssetContentFromUrl,
            }
            originalJsonDecode = variables.httpService.JSONDecode
            originalWait = task.wait

            filesystem.ensureFolder = function(path)
                files[path] = files[path] or true
            end
            filesystem.isfile = function(path)
                return type(files[path]) == "string"
            end
            filesystem.writefile = function(path, content)
                files[path] = content
            end
            variables.assetResolver.getAssetContentFromUrl = function(_, url)
                -- real icon/avatar bodies are pngs; cacheFile checks the magic before writing
                return "\137PNG\r\n\26\nbody:" .. tostring(url)
            end
            variables.httpService.JSONDecode = function()
                return {
                    data = {
                        {
                            state = "Completed",
                            imageUrl = "https://cdn.example/avatar.png",
                        },
                    },
                }
            end
            task.wait = function() end
        end)

        afterEach(function()
            table.clear(imageCache.rewrites)
            imageCache.onCached = originalOnCached
            filesystem.ensureFolder = originalFilesystem.ensureFolder
            filesystem.isfile = originalFilesystem.isfile
            filesystem.writefile = originalFilesystem.writefile
            getfenv().getcustomasset = originalGetCustomAsset
            variables.assetResolver.getAssetContentFromUrl = originalAssetResolver.getAssetContentFromUrl
            variables.httpService.JSONDecode = originalJsonDecode
            task.wait = originalWait
        end)

        it("only serves a hosted PNG through getcustomasset", function()
            getfenv().getcustomasset = function(file)
                return "custom://" .. file
            end
            local name = tostring(constants.icons.search) .. ".png"
            local file = pathUtility.join(variables.fileSystemManager:getAssetsFolder(), name)
            expect(imageCache.named(name, true)).to.equal("custom://" .. file)
            local suffix = "assets/" .. name
            expect(files[file]:sub(-#suffix)).to.equal(suffix)
            getfenv().getcustomasset = nil
            expect(imageCache.named(name, true)).to.equal(nil)
        end)

        it("returns all failures when custom assets are unavailable", function()
            getfenv().getcustomasset = nil
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            expect(ok).to.equal(false)
            expect(missing).to.equal(settled)
        end)

        it("uses existing cached manifest icons", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            filesystem.isfile = function()
                return true
            end
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            expect(ok).to.equal(true)
            expect(missing).to.equal(0)
            expect(settled).to.equal(0)
            expect(imageCache.rewrites[constants.icons.close]).to.be.ok()
        end)

        it("downloads missing manifest icons and reports settled failures", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            local cachedIds = {}
            imageCache.onCached = function(id)
                cachedIds[id] = true
            end
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            expect(ok).to.equal(false)
            expect(missing).to.equal(manifestSize) -- nothing was on disk, every icon downloaded
            expect(settled).to.equal(0)
            expect(cachedIds[constants.icons.close]).to.equal(true)
            expect(imageCache.rewrites[constants.icons.close]).to.be.ok()
        end)

        it("still settles when the cached callback throws", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            imageCache.onCached = function()
                error("callback blew up")
            end
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            -- a throw used to strand the pending counter, so settle never fired
            expect(ok).to.equal(false)
            expect(missing).to.equal(manifestSize)
            expect(settled).to.equal(0)
        end)

        it("returns all failures when no file API exists", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            filesystem.isfile = nil
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            expect(ok).to.equal(false)
            expect(missing).to.equal(settled)
        end)

        it("returns nothing for avatars when no file API exists", function()
            filesystem.isfile = nil

            expect(imageCache.avatar(42)).to.equal("")
        end)

        it("returns cached avatars from disk", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            filesystem.isfile = function(path)
                return path:match("avatar_42%.png$") ~= nil
            end

            -- the exact custom-asset uri, not just anything ("" is the failure value)
            local expected = "asset://"
                .. pathUtility.join(variables.fileSystemManager:getAssetsFolder(), "avatar_42.png")
            expect(imageCache.avatar(42)).to.equal(expected)
            expect(imageCache.avatar("42")).to.equal("")
        end)

        it("fetches avatars in the background and calls the ready callback", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            local readyUri

            expect(imageCache.avatar(99, function(uri)
                readyUri = uri
            end)).to.equal("")

            expect(readyUri).to.be.ok()
        end)

        it("rejects non-png bodies instead of writing them to disk", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            variables.assetResolver.getAssetContentFromUrl = function()
                return "<html>error page</html>"
            end
            local settled

            local ok, missing = imageCache.preload(function(failed)
                settled = failed
            end)

            expect(ok).to.equal(false)
            expect(settled).to.equal(missing)
            expect(imageCache.rewrites[constants.icons.close]).never.to.be.ok()
        end)

        it("retries past a pending thumbnail response", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            local decodes = 0
            variables.httpService.JSONDecode = function()
                decodes += 1
                return {
                    data = {
                        {
                            state = if decodes == 1 then "Pending" else "Completed",
                            imageUrl = "https://cdn.example/avatar.png",
                        },
                    },
                }
            end
            local readyUri

            expect(imageCache.avatar(77, function(uri)
                readyUri = uri
            end)).to.equal("")

            expect(readyUri).to.be.ok()
            expect(decodes).to.equal(2)
        end)

        it("leaves avatars unresolved when thumbnail polling never completes", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            variables.httpService.JSONDecode = function()
                return {
                    data = {
                        {
                            state = "Pending",
                        },
                    },
                }
            end
            local readyUri = "not-called"

            expect(imageCache.avatar(100, function(uri)
                readyUri = uri
            end)).to.equal("")
            expect(readyUri).to.equal("not-called")
        end)

        it("remembers failed avatar fetches instead of retrying every call", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            local requests = 0
            variables.assetResolver.getAssetContentFromUrl = function()
                requests += 1
                return nil
            end

            expect(imageCache.avatar(555, function() end)).to.equal("")
            expect(requests).to.equal(4)

            -- the miss is cached for the session, so this must not re-burn the retry loop
            expect(imageCache.avatar(555, function() end)).to.equal("")
            expect(requests).to.equal(4)
        end)

        it("shares one in-flight fetch between concurrent calls for a user", function()
            getfenv().getcustomasset = function(path)
                return "asset://" .. path
            end
            local requests = 0
            local yielded = false
            local resume
            variables.assetResolver.getAssetContentFromUrl = function(_, url)
                requests += 1
                if not yielded then
                    yielded = true
                    resume = coroutine.running()
                    coroutine.yield()
                end
                return "\137PNG\r\n\26\nbody:" .. tostring(url)
            end

            local readyCount = 0
            expect(imageCache.avatar(321, function()
                readyCount += 1
            end)).to.equal("")
            expect(imageCache.avatar(321, function()
                readyCount += 1
            end)).to.equal("")
            expect(requests).to.equal(1) -- the second call joined the first pipeline

            coroutine.resume(resume)

            expect(readyCount).to.equal(2)
            expect(requests).to.equal(2) -- one thumbnail lookup, one cdn download
        end)
    end)
end
