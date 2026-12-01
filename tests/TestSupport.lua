local checks = 0
local separator = package.config:sub(1, 1)

local T = {}

function T.Path(...)
    local parts = {...}
    return table.concat(parts, separator)
end

function T.LoadAddon(path, ns)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    setfenv(chunk, getfenv(1))
    chunk("GroceryList", ns)
end

function T.Equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, (message or "values differ") .. ": expected " .. tostring(expected) .. ", got " ..
                                   tostring(actual))
end

function T.True(value, message)
    T.Equal(value, true, message)
end

function T.False(value, message)
    T.Equal(value, false, message)
end

function T.Finish(name)
    print(string.format("%s tests passed (%d checks).", name, checks))
end

return T