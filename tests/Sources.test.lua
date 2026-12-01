local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("GameAPI.lua", ns)
local added, removed, messages = {}, {}, {}
local modifierDown = true
ns.ModifierDown = function()
    return modifierDown
end
ns.CurrentModifier = function()
    return "alt"
end
ns.AddTracked = function(...)
    added[#added + 1] = {...}
end
ns.RemoveTracked = function(...)
    removed[#removed + 1] = {...}
end
ns.Print = function(message)
    messages[#messages + 1] = message
end
C_Item = {GetItemInfo = function(id)
    return "Item " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, id + 1000
end}
Enum = {CraftingReagentType = {Basic = 1}}
C_TradeSkillUI = {
    GetRecipeSchematic = function(id)
        if id ~= 77 then
            return nil
        end
        return {
            reagentSlotSchematics = {
                {reagents = {{itemID = 100}}, quantityRequired = 2, reagentType = 1},
                {reagents = {{itemID = 200}}, quantityRequired = 5, reagentType = 2},
                {reagents = {{itemID = 100}}, quantityRequired = 1, reagentType = 1},
                {reagents = {{itemID = 300}}, quantityRequired = 0, reagentType = 1}
            }
        }
    end
}

local parent = {}
local child = {
    GetElementData = function()
        return {recipeInfo = {recipeID = 77, name = "Retail Recipe"}}
    end,
    GetParent = function()
        return parent
    end
}
GetMouseFoci = function()
    return {child}
end
T.LoadAddon(T.Path("Sources", "Retail.lua"), ns)
ns.OnGlobalMouseDown("LeftButton")
T.Equal(added[1][1], "s77", "retail left click tracks recipe")
T.Equal(added[1][3], "Retail Recipe", "retail source uses recipe display name")
T.Equal(added[1][4][100].qty, 3, "retail basic duplicate reagent quantities combine")
T.Equal(added[1][4][200], nil, "retail optional reagents are excluded")
T.Equal(added[1][4][300], nil, "retail invalid reagent quantities are excluded")
ns.OnGlobalMouseDown("RightButton")
T.Equal(removed[1][1], "s77", "retail right click removes recipe")
modifierDown = false
ns.OnGlobalMouseDown("LeftButton")
T.Equal(#added, 1, "retail click without modifier is ignored")
modifierDown = true
ns.OnGlobalMouseDown("MiddleButton")
T.Equal(#added, 1, "retail unsupported mouse button is ignored")
GetMouseFoci = nil
GetMouseFocus = function()
    return {GetElementData = function()
        return {recipeInfo = {recipeID = 78, name = "Unloaded"}}
    end}
end
ns.OnGlobalMouseDown("LeftButton")
T.Equal(#added, 1, "retail click without readable reagents does not add")
T.True(messages[#messages]:find("Couldn't read reagents", 1, true) ~= nil, "retail missing schematic gives guidance")

local classicButton = {id = 1}
function classicButton:RegisterForClicks(...)
    self.clicks = {...}
end
function classicButton:HookScript(script, callback)
    self.script = script
    self.callback = callback
end
function classicButton:GetID()
    return self.id
end
TradeSkillSkill1 = classicButton
TradeSkillSkill2 = setmetatable({id = 2}, {__index = classicButton})
GetTradeSkillInfo = function(id)
    if id == 2 then
        return "Category", "header"
    end
    return "Classic Recipe", "optimal"
end
GetTradeSkillRecipeLink = function()
    return "|Hspell:88|h[Classic Recipe]|h"
end
GetTradeSkillNumReagents = function()
    return 1
end
GetTradeSkillReagentInfo = function()
    return "Linen Cloth", 55, 4
end
GetTradeSkillReagentItemLink = function()
    return "|Hitem:900|h[Linen Cloth]|h"
end
T.LoadAddon(T.Path("Sources", "Classic.lua"), ns)
ns.HookClassicButtons()
T.Equal(classicButton.script, "OnClick", "classic source hooks profession button")
T.Equal(classicButton.clicks[1], "LeftButtonUp", "classic source registers left click")
T.Equal(classicButton.clicks[2], "RightButtonUp", "classic source registers right click")
classicButton.callback(classicButton, "LeftButton")
T.Equal(added[2][1], "s88", "classic recipe link identifies spell key")
T.Equal(added[2][4][900].qty, 4, "classic reagent data is collected")
modifierDown = false
classicButton.callback(classicButton, "LeftButton")
T.Equal(#added, 2, "classic click without modifier is ignored")
modifierDown = true
classicButton.callback(classicButton, "RightButton")
T.Equal(removed[2][1], "s88", "classic right click removes spell recipe")
TradeSkillSkill2.callback(TradeSkillSkill2, "LeftButton")
T.Equal(#added, 2, "classic category rows are ignored")
local registeredClicks = #classicButton.clicks
ns.HookClassicButtons()
T.Equal(#classicButton.clicks, registeredClicks, "classic button hooks are idempotent")

T.Finish("Sources")