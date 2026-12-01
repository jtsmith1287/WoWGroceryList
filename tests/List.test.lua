local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("List.lua", ns)

ns.cdb = {recipes = {}}
ns.db = {}
ns.viewKey = nil
ns.IsAllView = function()
    return ns.viewKey == "ALL"
end
ns.ViewRecipes = function()
    return ns.viewKey and ns.viewKey ~= "ALL" and ns.db.chars[ns.viewKey].recipes or ns.cdb.recipes
end
ns.db.chars = {}
local refreshes, messages, shown = 0, {}, false
ns.Refresh = function()
    refreshes = refreshes + 1
end
ns.Print = function(message)
    messages[#messages + 1] = message
end
ns.frame = {
    Show = function()
        shown = true
    end
}

local reagents = {[100] = {name = "Ore", qty = 2}}
ns.AddTracked("s1", 1, "First", reagents, 11)
ns.AddTracked("s2", 2, "Second", reagents, 22)
T.Equal(ns.cdb.recipes.s1.seq, 1, "new recipes append with sequence")
T.Equal(ns.cdb.recipes.s2.seq, 2, "sequences increase for appended recipes")
T.Equal(ns.cdb.recipes.s1.count, 1, "new recipes default to one craft")
T.Equal(ns.cdb.shown, true, "adding a recipe opens the list")
T.True(shown, "adding a recipe shows the frame")
T.Equal(ns.viewKey, nil, "own-list changes select the own view")

ns.AddTracked("s3", 3, "Top", reagents, nil, nil, 2, true)
T.Equal(ns.cdb.recipes.s3.seq, 1, "insert-at-top receives first sequence")
T.Equal(ns.cdb.recipes.s1.seq, 2, "existing sequence shifts down")
T.Equal(ns.cdb.recipes.s2.seq, 3, "all existing sequences shift down")
T.Equal(ns.cdb.recipes.s3.count, 2, "new count argument is honored")

ns.AddTracked("s1", 1, "First", {}, 33)
T.Equal(ns.cdb.recipes.s1.count, 2, "adding an existing recipe increments its count")
T.Equal(ns.cdb.recipes.s1.icon, 11, "existing icon is not overwritten")
ns.cdb.recipes.s1.count = ns.MAX_COUNT
local refreshBeforeMax = refreshes
ns.AddTracked("s1", 1, "First", reagents)
T.Equal(ns.cdb.recipes.s1.count, ns.MAX_COUNT, "recipe count cannot exceed maximum")
T.Equal(refreshes, refreshBeforeMax, "maximum count rejection does not redraw")

local beforeEmpty = #messages
ns.AddTracked("s4", 4, "Empty", {})
T.Equal(ns.cdb.recipes.s4, nil, "recipe with no reagents is not tracked")
T.True(#messages > beforeEmpty, "empty recipe gives a message")
ns.AddTracked(99, 1, "Invalid", reagents)
T.Equal(ns.cdb.recipes[99], nil, "invalid recipe key is ignored")

ns.AdjustCount("s3", 2)
T.Equal(ns.cdb.recipes.s3.count, 4, "count adjustment adds crafts")
ns.AdjustCount("s3", -4)
T.Equal(ns.cdb.recipes.s3, nil, "count adjustment removes a depleted recipe")
ns.AdjustCount("s2", 99999)
T.Equal(ns.cdb.recipes.s2.count, ns.MAX_COUNT, "count adjustment is capped")
local refreshBeforeAll = refreshes
ns.viewKey = "ALL"
ns.AdjustCount("s2", 1)
T.Equal(ns.cdb.recipes.s2.count, ns.MAX_COUNT, "all-character list cannot be adjusted")
T.Equal(refreshes, refreshBeforeAll, "read-only all view does not redraw on adjustment")

ns.viewKey = nil
ns.RemoveTracked("s2", "Second")
T.Equal(ns.cdb.recipes.s2, nil, "tracked recipe can be removed")
ns.cdb.recipes.s5 = {name = "Ore only", count = 1, seq = 4, reagents = {[100] = {qty = 1}}}
ns.cdb.recipes.s6 = {name = "Mixed", count = 1, seq = 5, reagents = {[100] = {qty = 1}, [200] = {qty = 1}}}
ns.RemoveReagent(100)
T.Equal(ns.cdb.recipes.s5, nil, "removing the only reagent removes its recipe")
T.Equal(ns.cdb.recipes.s6.reagents[100], nil, "reagent is removed from mixed recipe")
T.True(ns.cdb.recipes.s6.reagents[200] ~= nil, "other reagents remain tracked")

ns.cdb.recipes = {
    a = {name = "A", count = 1, seq = 1, reagents = reagents},
    b = {name = "B", count = 1, seq = 2, reagents = reagents},
    c = {name = "C", count = 1, seq = 3, reagents = reagents}
}
ns.MoveRecipe("c", "a", false)
T.Equal(ns.SortedRecipes()[1].key, "c", "recipe can move before another")
ns.MoveRecipe("c", "b", true)
local sorted = ns.SortedRecipes()
T.Equal(sorted[2].key, "b", "recipe can move after another")
T.Equal(sorted[3].key, "c", "moved recipe follows destination")
ns.MoveRecipe("a", "a", false)
T.Equal(ns.SortedRecipes()[1].key, "a", "invalid move leaves ordering unchanged")

T.True(refreshes > 0, "list mutations refresh the view")
T.Finish("List")