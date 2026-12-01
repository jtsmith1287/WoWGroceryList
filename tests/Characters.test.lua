local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("Database.lua", ns)
T.LoadAddon("Characters.lua", ns)
T.LoadAddon("List.lua", ns)

local function Recipe(name, count, seq)
    return {
        name = name,
        count = count,
        seq = seq,
        reagents = {[100] = {qty = 1}}
    }
end

GroceryListDB = {
    chars = {
        ["Aelwyn-My Realm"] = {
            shown = false,
            recipes = {s10 = Recipe("Copper Ring", 2, 1), s20 = Recipe("Silver Ring", 1, 2)}
        },
        ["Aelwyn-MyRealm"] = {
            guid = "player-guid",
            class = "WARRIOR",
            shown = true,
            recipes = {s10 = Recipe("Copper Ring", 4, 1), s11 = Recipe("Bronze Ring", 3, 2)}
        },
        ["Bob-Other-Realm"] = {recipes = {s30 = Recipe("Gold Ring", 1, 1)}}
    },
    recipes = {s40 = Recipe("Account Legacy", 1, 1)}
}
GroceryListCharDB = {recipes = {s50 = Recipe("Character Legacy", 2, 1)}}
ns.SanitizeDB()

local playerName, realm, guid = "Unknown", "Unknown", nil
UnitName = function()
    return playerName
end
GetRealmName = function()
    return realm
end
UnitGUID = function()
    return guid
end
UnitClass = function()
    return "Mage", "MAGE"
end
local messages = {}
ns.Print = function(message)
    messages[#messages + 1] = message
end

T.False(ns.SelectCharacter(false), "character selection waits for a usable identity")
playerName, realm, guid = "Aelwyn", "My Realm", "player-guid"
T.True(ns.SelectCharacter(false), "character is selected once identity is available")
T.Equal(ns.charKey, "Aelwyn-My Realm", "canonical character key uses the current realm")
T.Equal(ns.cdb.name, "Aelwyn", "character name is saved")
T.Equal(ns.cdb.guid, "player-guid", "character GUID is saved")
T.Equal(ns.cdb.class, "MAGE", "class token is saved")
T.Equal(ns.cdb.recipes.s10.count, 4, "duplicate recipe keeps the larger count")
T.True(ns.cdb.recipes.s11 ~= nil, "distinct duplicate recipes are merged")
T.True(ns.cdb.recipes.s50 ~= nil, "per-character legacy list is migrated")
T.Equal(ns.cdb.recipes.s40, nil, "character legacy list takes precedence over account legacy data")
T.Equal(ns.db.recipes, nil, "old account-wide recipes are removed after migration")
T.Equal(GroceryListCharDB, nil, "old character saved variable is cleared")
T.Equal(ns.db.chars["Aelwyn-MyRealm"], nil, "duplicate character record is removed")
T.Equal(ns.cdb.shown, false, "existing character window preference is preserved")
T.True(#messages > 0, "migrations produce user feedback")

T.Equal(ns.CountRecipes(ns.cdb), 4, "recipe count includes merged and migrated entries")
T.Equal(ns.CharName("Bob-Other-Realm"), "Bob (Other-Realm)", "other-realm display name is qualified")
T.Equal(ns.CharName(ns.charKey), "Aelwyn", "own character display name omits realm")
RAID_CLASS_COLORS = {MAGE = {r = 1, g = 0, b = 0}}
ns.db.chars["Bob-Other-Realm"].class = "MAGE"
T.Equal(ns.ColoredName("Bob-Other-Realm"), "|cffff0000Bob (Other-Realm)|r", "class color wraps display name")

local keys = ns.CharacterKeys()
T.Equal(keys[1], ns.charKey, "current character sorts first")
T.Equal(keys[2], "Bob-Other-Realm", "other characters follow alphabetically")
T.Equal(ns.ViewRecipes(), ns.cdb.recipes, "own view returns the saved recipe table")
ns.viewKey = "Bob-Other-Realm"
T.Equal(ns.ViewRecipes(), ns.db.chars["Bob-Other-Realm"].recipes, "selected character view returns its recipes")
ns.viewKey = "ALL"
local all = ns.ViewRecipes()
T.True(all["Aelwyn-My Realm|s10"] ~= nil, "all view includes the current character")
T.True(all["Bob-Other-Realm|s30"] ~= nil, "all view includes other characters")
T.Equal(all["Bob-Other-Realm|s30"].owner, "Bob", "all view records recipe owner")
all["Aelwyn-My Realm|s10"].count = 100
T.Equal(ns.cdb.recipes.s10.count, 4, "all view is a read-only copy")
ns.viewKey = "missing"
T.Equal(ns.ViewRecipes(), ns.cdb.recipes, "invalid view falls back to own recipes")
T.Equal(ns.viewKey, nil, "invalid view selection is cleared")

local target = {recipes = {s60 = Recipe("Existing", 1, 1)}}
local source = {recipes = {s60 = Recipe("Existing", 5, 1), s61 = Recipe("New", 1, 2)}, shown = true, class = "DRUID"}
ns.MergeInto(target, source)
T.Equal(target.recipes.s60.count, 5, "MergeInto keeps the higher recipe count")
T.True(target.recipes.s61 ~= nil, "MergeInto transfers new recipes")
T.Equal(target.recipes.s61.seq, 2, "MergeInto appends with a new sequence")
T.Equal(target.shown, true, "MergeInto copies window preference when unset")
T.Equal(target.class, "DRUID", "MergeInto copies class when unset")

T.Finish("Characters")