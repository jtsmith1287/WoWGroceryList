local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
ns.cdb = {crafted = {}, recipes = {}}
ns.db = {chars = {}, includeBank = false}
ns.IsAllView = function()
    return ns.viewKey == "ALL"
end
local messages = {}
ns.Print = function(message)
    messages[#messages + 1] = message
end

local ids = {101, 102, 103}
local info = {
    [101] = {learned = true, name = "Copper Sword"},
    [102] = {learned = false, name = "Unknown Sword"},
    [103] = {learned = true, name = "No Output"}
}
local schematics = {[101] = {outputItemID = 501}}
local recipeInfo = {}
C_TradeSkillUI = {
    GetAllRecipeIDs = function()
        return ids
    end,
    GetBaseProfessionInfo = function()
        return {professionID = 10}
    end,
    GetRecipeInfo = function(id)
        return info[id] or recipeInfo[id]
    end,
    GetRecipeSchematic = function(id)
        return schematics[id]
    end,
    OpenRecipe = function(id)
        C_TradeSkillUI.opened = id
    end
}

T.LoadAddon("Professions.lua", ns)
local learned, total = ns.IndexProfession()
T.Equal(learned, 2, "profession index counts learned recipes")
T.Equal(total, 3, "profession index reports total recipes")
T.Equal(ns.cdb.crafted[501], 101, "learned recipe is indexed by output item")
T.Equal(ns.cdb.crafted[102], nil, "unlearned recipe is ignored")
T.Equal(#messages, 1, "new craftable outputs are announced")
T.Equal(ns.IndexProfession(), nil, "already-indexed profession is skipped")
T.Equal(ns.IndexProfession(true), 2, "forced scan repeats the index")

local timers = {}
C_Timer = {After = function(delay, callback)
    timers[#timers + 1] = {delay = delay, callback = callback}
end}
ids = {}
ns.ScheduleIndex()
ns.ScheduleIndex()
T.Equal(#timers, 1, "pending profession scans are coalesced")
T.Equal(timers[1].delay, 1, "first profession scan is delayed briefly")
table.remove(timers, 1).callback()
T.Equal(#timers, 1, "unloaded profession data schedules a retry")
T.Equal(timers[1].delay, 2, "retry uses the longer delay")
ids = {201}
info[201] = {learned = true, name = "Iron Buckle"}
schematics[201] = {outputItemID = 601}
table.remove(timers, 1).callback()
T.Equal(ns.cdb.crafted[601], 201, "retry indexes recipes after data loads")
T.Equal(#timers, 0, "successful scan stops retrying")

local preferred = {crafted = {[701] = 302}}
ns.charKey = "Mine"
ns.viewKey = "Bob"
ns.cdb.crafted[701] = 301
ns.db.chars.Bob = {crafted = {[701] = 302}, recipes = {}}
ns.db.chars.Other = {crafted = {[701] = 303}}
T.Equal(ns.FindRecipeID(701, preferred, false), 302, "preferred character recipe is selected first")
T.Equal(ns.FindRecipeID(701, preferred, true), 301, "own-only lookup uses the current character")
T.Equal(ns.FindRecipeID(701, nil, true), 301, "own-only lookup uses the current character")
T.Equal(ns.FindRecipeID(999, nil, false), nil, "unknown item has no recipe")

local targetRecipes = {}
ns.ViewRecipes = function()
    return targetRecipes
end
ns.ReadRetailReagents = function()
    return {[900] = {qty = 2}}
end
ns.GetOwned = function()
    return 2
end
local added
ns.AddTracked = function(...)
    added = {...}
end
recipeInfo[302] = {name = "Iron Buckle"}
schematics[302] = {quantityMin = 3}
ns.AddReagentAsRecipe(701, "Iron Buckle", 7)
T.Equal(added[1], "s302", "item recipe is added from the viewed character")
T.Equal(added[2], 302, "stored recipe spell id is used")
T.Equal(added[7], 2, "shortage accounts for owned output and batch size")
T.Equal(added[8], true, "new recipe is inserted at the top")

targetRecipes.s302 = {count = 1}
added = nil
ns.AddReagentAsRecipe(701, "Iron Buckle", 7)
T.Equal(added, nil, "existing recipe is not added twice")
ns.viewKey = "ALL"
ns.AddReagentAsRecipe(701, "Iron Buckle", 7)
T.True(#messages > 1, "unsupported all-character action explains the limitation")
ns.viewKey = nil

ns.OpenRecipe({spellID = 302, name = "Iron Buckle"})
T.Equal(C_TradeSkillUI.opened, 302, "recipe opens through profession API")
C_TradeSkillUI.OpenRecipe = function()
    error("closed")
end
ns.OpenRecipe({spellID = 302, name = "Iron Buckle"})
T.True(messages[#messages]:find("Can't open Iron Buckle", 1, true) ~= nil, "failed recipe opening gives guidance")

T.Finish("Professions")