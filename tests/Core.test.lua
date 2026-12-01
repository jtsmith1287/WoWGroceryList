local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local output, now = {}, 100
print = function(message)
    output[#output + 1] = message
end
date = function()
    return "12:34:56"
end
GetTime = function()
    return now
end
issecretvalue = function(value)
    return value == 123
end
IsAltKeyDown = function()
    return true
end
IsControlKeyDown = function()
    return false
end
IsShiftKeyDown = function()
    return true
end

local ns = {}
T.LoadAddon("Core.lua", ns)

T.Equal(ns.ROW_HEIGHT, 18, "row height")
T.Equal(ns.MAX_COUNT, 9999, "maximum count")
T.True(ns.IsNum(12), "finite numbers are accepted")
T.False(ns.IsNum(0 / 0), "NaN is rejected")
T.False(ns.IsNum(math.huge), "infinity is rejected")
T.False(ns.IsNum(123), "secret numbers are rejected")
T.True(ns.IsStr("text"), "strings are accepted")
T.False(ns.IsStr(123), "non-strings are rejected")

local a, b = ns.Try(function(x)
    return x + 1, "second"
end, 4)
T.Equal(a, 5, "Try returns the first value")
T.Equal(b, "second", "Try returns additional values")
T.Equal(ns.Try(error, "expected failure"), nil, "Try suppresses API errors")
T.Equal(ns.Try(nil), nil, "Try ignores missing APIs")

local guarded = ns.Guard("test handler", function()
    error("guarded failure", 0)
end)
T.Equal(guarded(), nil, "Guard suppresses handler errors")
T.Equal(#ns.errorLog, 1, "Guard records errors")
T.True(ns.errorLog[1]:find("test handler: guarded failure", 1, true) ~= nil, "error context is recorded")
T.Equal(#output, 1, "first error reports a notice")
guarded()
T.Equal(#output, 1, "repeated errors are throttled")
for i = 1, 11 do
    ns.LogError("overflow", i)
end
T.Equal(#ns.errorLog, 10, "error log is capped")
T.True(ns.errorLog[1]:find("overflow", 1, true) ~= nil, "oldest errors are discarded")

ns.db = {modifier = "ctrl"}
T.Equal(ns.CurrentModifier(), "ctrl", "configured modifier is selected")
T.False(ns.ModifierDown(), "configured control key is checked")
T.Equal(ns.ModifierLabel(), "Ctrl", "modifier label is formatted")
ns.db.modifier = "invalid"
T.Equal(ns.CurrentModifier(), "alt", "invalid modifier falls back to alt")
T.True(ns.ModifierDown(), "fallback modifier is checked")

T.Finish("Core")