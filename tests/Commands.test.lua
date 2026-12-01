local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
ns.db = {modifier = "alt", skin = "classic", chars = {}}
ns.charKey = "Me-Realm"
ns.cdb = {recipes = {s10 = {name = "Copper Sword", spellID = 10, count = 2}}, crafted = {[100] = 10}}
ns.viewKey = nil
ns.SKIN_LAYOUTS = {forever = {}}
ns.CurrentSkin = function()
    return ns.db.skin or "classic"
end
ns.ReskinAll = function()
    return true
end
ns.CharacterKeys = function()
    local keys = {ns.charKey}
    for key in pairs(ns.db.chars) do
        if key ~= ns.charKey then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys, function(a, b)
        if a == b then
            return false
        end
        if a == ns.charKey then
            return true
        end
        if b == ns.charKey then
            return false
        end
        return a < b
    end)
    return keys
end
ns.CountRecipes = function(data)
    local count = 0
    for _ in pairs(data.recipes or {}) do
        count = count + 1
    end
    return count
end
ns.MergeInto = function(target, source)
    target.merged = source
end
ns.SanitizeCharacter = function()
    ns.sanitized = true
end
ns.IndexProfession = function()
    return 2, 3
end
ns.RecipeIconSources = function(id)
    return {item = id + 1, spell = id + 2, info = id + 3}
end
ns.registered = {GLOBAL_MOUSE_DOWN = true}
local messages, printed = {}, {}
ns.Print = function(message)
    messages[#messages + 1] = message
end
print = function(message)
    printed[#printed + 1] = message
end
local function HasMessage(fragment)
    for _, message in ipairs(messages) do
        if message:find(fragment, 1, true) then
            return true
        end
    end
    return false
end
local shown = false
ns.frame = {
    IsShown = function()
        return shown
    end,
    SetShown = function(_, value)
        shown = value
    end
}
local refreshes = 0
ns.Refresh = function()
    refreshes = refreshes + 1
end
wipe = function(tableValue)
    for key in pairs(tableValue) do
        tableValue[key] = nil
    end
end
GetBuildInfo = function()
    return "", "", "", 16001
end
date = function()
    return "12:34:56"
end
GetTime = function()
    return 100
end

SlashCmdList = {}
T.LoadAddon("Commands.lua", ns)
local command = SlashCmdList.GROCERYLIST
T.Equal(SLASH_GROCERYLIST1, "/grocerylist", "long slash command is registered")
T.Equal(SLASH_GROCERYLIST2, "/gl", "short slash command is registered")

ns.db = nil
command("show")
T.True(messages[#messages]:find("Still loading", 1, true) ~= nil, "commands handle loading state")
ns.db = {modifier = "alt", skin = "classic", chars = {}}
ns.cdb = {recipes = {s10 = {name = "Copper Sword", spellID = 10, count = 2}}, crafted = {[100] = 10}}
ns.db.chars[ns.charKey] = ns.cdb
command("  SHOW  ")
T.True(shown, "show command is trimmed and case-insensitive")
command("hide")
T.False(shown, "hide command hides the window")
command("")
T.True(shown, "empty command toggles the window")
command("toggle")
T.False(shown, "toggle command changes window visibility")

command("clear")
T.Equal(next(ns.cdb.recipes), nil, "clear removes every saved recipe")
T.True(refreshes > 0, "clear refreshes the list")
T.True(messages[#messages]:find("List cleared", 1, true) ~= nil, "clear confirms its action")

command("modifier shift")
T.Equal(ns.db.modifier, "shift", "modifier command updates preference")
T.True(messages[#messages]:find("Shift", 1, true) ~= nil, "modifier command reports the selected key")
command("modifier meta")
T.True(messages[#messages]:find("Usage", 1, true) ~= nil, "invalid modifier prints usage")
command("skin forever")
T.Equal(ns.db.skin, "forever", "skin command updates preference")
T.True(messages[#messages]:find("style set", 1, true) ~= nil, "skin command reports successful change")
command("skin unknown")
T.True(messages[#messages]:find("Usage", 1, true) ~= nil, "invalid skin prints usage")

ns.db.chars["Other-Realm"] = {recipes = {s20 = {name = "Other", count = 1}}}
command("chars")
T.Equal(#ns.errorLog, 0, "character command runs without errors: " .. tostring(ns.errorLog[1]))
T.True(#printed > 0, "character command prints saved lists")
command("merge invalid")
T.True(messages[#messages]:find("/gl chars", 1, true) ~= nil, "invalid merge index explains how to list characters")
command("merge 1")
T.True(messages[#messages]:find("own list", 1, true) ~= nil, "current character cannot be merged into itself")
ns.viewKey = "Other-Realm"
command("merge 2")
T.Equal(ns.db.chars["Other-Realm"], nil, "merge removes the source character after combining")
T.Equal(ns.cdb.merged ~= nil, true, "merge transfers source character data")
T.True(ns.sanitized, "merged character data is sanitized")
T.Equal(ns.viewKey, nil, "merge resets a view of the removed character")

ns.db.chars["Delete-Realm"] = {recipes = {s30 = {name = "Delete", count = 1}}}
command("forget 2")
T.Equal(ns.db.chars["Delete-Realm"], nil, "forget removes another character list")
T.True(messages[#messages]:find("Deleted", 1, true) ~= nil, "forget confirms deletion")

command("recipes")
T.True(messages[#messages - 1]:find("2 of its 3", 1, true) ~= nil, "recipes command reports scan results")
T.True(messages[#messages]:find("craftable items remembered", 1, true) ~= nil, "recipes command counts known outputs")
ns.cdb.recipes.s10 = {name = "Copper Sword", spellID = 10, count = 1}
command("icons")
T.True(messages[#messages]:find("item=11", 1, true) ~= nil, "icons command prints icon candidates")
command("trace")
T.True(ns.trace, "trace command toggles tracing on")
command("trace")
T.False(ns.trace, "trace command toggles tracing off")
command("debug")
T.True(HasMessage("Interface 16001"), "debug command reports client interface")
command("errors")
T.True(messages[#messages]:find("No errors", 1, true) ~= nil, "empty error log is reported")
command("unknown")
T.True(messages[#messages]:find("Commands:", 1, true) ~= nil, "unknown command prints help")

T.Finish("Commands")