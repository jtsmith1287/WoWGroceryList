local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("GameAPI.lua", ns)
T.LoadAddon("List.lua", ns)
ns.db = {includeBank = true}
ns.cdb = {recipes = {}}
ns.IsAllView = function()
    return false
end
ns.ViewRecipes = function()
    return ns.cdb.recipes
end

local names = {[100] = "Copper Ore", [200] = "Silver Bar", [500] = "Copper Sword"}
local icons = {[100] = 1100, [200] = 1200, [500] = 1500}
local owned = {[100] = {bags = 6, bank = 8}, [200] = {bags = 1, bank = 2}}
C_Item = {
    GetItemCount = function(id, includeBank)
        local item = owned[id]
        return item and (includeBank and item.bank or item.bags) or 0
    end,
    GetItemInfo = function(id)
        return names[id], nil, nil, nil, nil, nil, nil, nil, nil, icons[id]
    end
}
C_Spell = {GetSpellTexture = function(id)
    return "spell-" .. id
end}
C_TradeSkillUI = {
    GetRecipeSchematic = function(id)
        if id == 101 then
            return {outputItemID = 500}
        end
    end,
    GetRecipeInfo = function(id)
        return {icon = "info-" .. id}
    end
}

ns.cdb.recipes = {
    s101 = {
        name = "Copper Sword",
        spellID = 101,
        count = 2,
        seq = 1,
        reagents = {[100] = {name = "Old Copper", qty = 2}, [200] = {qty = 1}}
    },
    s102 = {
        name = "Silver Blade",
        spellID = 102,
        count = 2,
        seq = 2,
        reagents = {[100] = {name = "Copper", qty = 3}}
    }
}

T.LoadAddon("Display.lua", ns)
local display, firstRecipe = ns.BuildDisplay()
T.Equal(firstRecipe.key, "s101", "first recipe follows saved order")
T.Equal(firstRecipe.craftable, 2, "craftability uses all required reagents")
T.Equal(firstRecipe.icon, 1500, "produced item icon has first priority")
T.Equal(display[1].kind, "header", "display begins with recipe header")
T.Equal(display[2].key, "s101", "recipe order is retained")
T.Equal(display[3].craftable, 1, "earlier recipes reserve shared reagents")
T.Equal(display[3].icon, "spell-102", "spell icon is used when output item is unavailable")
T.Equal(display[4].text, "Reagents", "reagent header is included")
T.Equal(display[5].id, 100, "reagents sort alphabetically")
T.Equal(display[5].need, 10, "shared reagent requirements are combined")
T.Equal(display[5].have, 8, "bank-inclusive owned quantity is shown")
T.Equal(display[5].done, false, "insufficient total inventory is incomplete")
T.Equal(#display[5].uses, 2, "shared reagent use details are retained")
T.Equal(display[6].id, 200, "second reagent is displayed")
T.Equal(display[6].need, 2, "single-recipe reagent need is calculated")
T.Equal(display[6].done, true, "bank-inclusive inventory can complete a reagent")
T.Equal(display[6].needsBank, true, "reagent marks bank-only completion")

ns.db.includeBank = false
display, firstRecipe = ns.BuildDisplay()
T.Equal(firstRecipe.craftable, 1, "craftability excludes bank when configured")
T.Equal(display[5].have, 6, "reagent ownership excludes bank when configured")
T.Equal(display[6].done, false, "bank-only stock no longer marks the reagent complete")
T.Equal(display[6].needsBank, false, "bank marker follows the setting")

ns.cdb.recipes = {}
local empty, top = ns.BuildDisplay()
T.Equal(#empty, 0, "empty list has no display rows")
T.Equal(top, nil, "empty list has no top recipe")
T.Equal(ns.RecipeIconSources("invalid").item, nil, "invalid recipe id has no icon candidates")

T.Finish("Display")