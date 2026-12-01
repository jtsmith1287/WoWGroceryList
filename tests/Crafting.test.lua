local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
ns.cdb = {
    recipes = {
        s10 = {name = "Copper Sword", spellID = 10, count = 2},
        custom = {name = "Old Recipe", count = 1},
        s12 = {name = "Single Craft", spellID = 12, count = 1}
    }
}
local refreshes = 0
ns.Refresh = function()
    refreshes = refreshes + 1
end
ns.GetSpellNameByID = function(id)
    return id == 11 and "Old Recipe" or nil
end

T.LoadAddon("Crafting.lua", ns)
ns.OnCraftSucceeded("10")
T.Equal(ns.cdb.recipes.s10.count, 2, "non-numeric craft id is ignored")
ns.OnCraftSucceeded(99)
T.Equal(refreshes, 0, "unknown recipe does not refresh")
ns.OnCraftSucceeded(10)
T.Equal(ns.cdb.recipes.s10.count, 1, "successful craft decrements queued count")
ns.OnCraftSucceeded(10)
T.Equal(ns.cdb.recipes.s10, nil, "last craft removes recipe")
ns.OnCraftSucceeded(11)
T.Equal(ns.cdb.recipes.custom, nil, "recipe can be found by spell name")
ns.OnCraftSucceeded(12)
T.Equal(ns.cdb.recipes.s12, nil, "single-craft recipe is removed")
T.Equal(refreshes, 4, "each completed tracked craft refreshes once")

T.Finish("Crafting")