local isWindows = package.config:sub(1, 1) == "\\"
local command = isWindows and 'dir /b /a-d "tests\\*.test.lua" 2>NUL' or
                    "find tests -maxdepth 1 -type f -name '*.test.lua' -print 2>/dev/null"
local pipe, openError = io.popen(command, "r")
if not pipe then
    io.stderr:write("Could not discover tests: " .. tostring(openError) .. "\n")
    os.exit(2)
end

local files = {}
for path in pipe:lines() do
    local name = path:match("([^/\\]+)$")
    if name and name:match("^[%w_.%-]+%.test%.lua$") then
        files[#files + 1] = "tests" .. package.config:sub(1, 1) .. name
    end
end
local closeOK, closeReason, closeCode = pipe:close()
if closeOK == nil and closeCode ~= 0 then
    io.stderr:write("Test discovery failed: " .. tostring(closeReason) .. "\n")
    os.exit(2)
end
table.sort(files)
if #files == 0 then
    io.stderr:write("No tests found in the tests folder.\n")
    os.exit(2)
end

local failures = 0
local nativeLoadfile = loadfile
for _, path in ipairs(files) do
    local chunk, loadError = nativeLoadfile(path)
    local ok, err
    if chunk then
        local env = setmetatable({}, {__index = _G})
        env._G = env
        env.loadfile = function(filename, mode)
            local testChunk, err = nativeLoadfile(filename, mode)
            if testChunk then
                setfenv(testChunk, env)
            end
            return testChunk, err
        end
        setfenv(chunk, env)
        ok, err = pcall(chunk)
    else
        ok, err = false, loadError
    end

    if ok then
        print("PASS " .. path)
    else
        failures = failures + 1
        io.stderr:write("FAIL " .. path .. ": " .. tostring(err) .. "\n")
    end
end

print(string.format("Test suite: %d files, %d failures.", #files, failures))
if failures > 0 then
    os.exit(1)
end