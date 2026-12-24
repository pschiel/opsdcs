-- Mission/SSE filesystem write test. Run with a DO SCRIPT FILE trigger.
local filename = "test-io-saving.txt"
local prefix = "test-io-saving: "

env.info(prefix .. "script loaded")

-- The default mission sandbox may remove both libraries; fail with a precise setup diagnostic.
if type(lfs) ~= "table" or type(lfs.writedir) ~= "function" then
    env.error(prefix .. "lfs.writedir is unavailable; lfs is sanitized")
    return
end

if type(io) ~= "table" or type(io.open) ~= "function" then
    env.error(prefix .. "io.open is unavailable; io is sanitized")
    return
end

local path = lfs.writedir() .. filename
env.info(prefix .. "attempting to write " .. path)

local file, openError = io.open(path, "w")
if not file then
    env.error(prefix .. "io.open failed: " .. tostring(openError))
    return
end

local payload = "Mission Lua filesystem write succeeded.\n"
-- Protect write and close calls so I/O failures are logged instead of aborting the script.
local writeOk, writeError = pcall(file.write, file, payload)
if not writeOk then
    file:close()
    env.error(prefix .. "file write failed: " .. tostring(writeError))
    return
end

local closeOk, closeError = pcall(file.close, file)
if not closeOk then
    env.error(prefix .. "file close failed: " .. tostring(closeError))
    return
end

-- Reopen the file and compare its complete contents before reporting success.
local verifyFile, verifyError = io.open(path, "r")
if not verifyFile then
    env.error(prefix .. "could not reopen file for verification: " .. tostring(verifyError))
    return
end

local savedPayload = verifyFile:read("*a")
verifyFile:close()
if savedPayload ~= payload then
    env.error(prefix .. "verification failed: saved content differs")
    return
end

env.info(prefix .. "successfully wrote " .. path)
