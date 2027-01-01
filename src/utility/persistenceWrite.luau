--!strict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Crash-safe writes for the persistence layer.

local filesystem = require(script.Parent.filesystem)

local persistenceWrite = {}

local parkedExtension = ".saving"

-- Where a save parks its new copy while it works.
function persistenceWrite.tempPathFor(fullPath: string): string
    return fullPath .. parkedExtension
end

function persistenceWrite.writeVerified(path: string, contents: string)
    filesystem.writefile(path, contents)
    if filesystem.readfile(path) ~= contents then
        error("file did not write cleanly")
    end
end

-- Recovery starts here. Rewriting the parked copy could destroy the only intact file.
function persistenceWrite.restore(fullPath: string, contents: string)
    persistenceWrite.writeVerified(fullPath, contents)
    pcall(filesystem.delfile, persistenceWrite.tempPathFor(fullPath))
end

function persistenceWrite.write(dir: string, fullPath: string, contents: string)
    filesystem.ensureDir(dir)
    persistenceWrite.writeVerified(persistenceWrite.tempPathFor(fullPath), contents)
    persistenceWrite.restore(fullPath, contents)
end

return persistenceWrite
