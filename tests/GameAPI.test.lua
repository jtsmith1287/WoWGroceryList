local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("GameAPI.lua", ns)
ns.db = {includeBank = true}

C_Item = {
    GetItemCount = function(id, includeBank)
        return id + (includeBank and 100 or 0)
    end,
    GetItemInfo = function(id)
        return "Item " .. id, nil, nil, nil, nil, nil, nil, nil, nil, id + 1000
    end,
    GetItemInfoInstant = function(id)
        return id, nil, nil, nil, id + 2000
    end
}
C_Spell = {GetSpellName = function(id)
    return "Spell " .. id
end}

T.Equal(ns.GetOwned(7), 107, "owned count uses configured bank preference")
T.Equal(ns.GetOwned(7, false), 7, "owned count accepts explicit bank preference")
C_Item.GetItemCount = function()
    error("unavailable")
end
T.Equal(ns.GetOwned(7, true), 0, "owned count safely handles API failures")
T.Equal(ns.GetSpellNameByID(10), "Spell 10", "spell name uses namespaced API")
C_Spell.GetSpellName = function()
    return false
end
GetSpellInfo = function(id)
    return "Legacy spell " .. id
end
T.Equal(ns.GetSpellNameByID(10), nil, "invalid namespaced spell names are rejected")
C_Spell.GetSpellName = nil
T.Equal(ns.GetSpellNameByID(10), "Legacy spell 10", "spell name falls back to legacy API")

local name, icon = ns.ItemNameIcon(5)
T.Equal(name, "Item 5", "item name is loaded")
T.Equal(icon, 1005, "item icon uses the item information response")
C_Item.GetItemInfo = function()
    return nil
end
C_Item.GetItemInfoInstant = function(id)
    return id, nil, nil, nil, "icons\\instant"
end
name, icon = ns.ItemNameIcon(5)
T.Equal(name, nil, "uncached item has no name")
T.Equal(icon, "icons\\instant", "uncached item icon uses instant information")
name, icon = ns.ItemNameIcon("bad")
T.Equal(name, nil, "invalid item id has no name")
T.Equal(icon, nil, "invalid item id has no icon")

local reagents = {}
ns.AddReagent(reagents, 10, 2.8, "Copper", 77)
ns.AddReagent(reagents, 10, 3, "ignored later name", 88)
T.Equal(reagents[10].qty, 5, "reagent quantities are floored and combined")
T.Equal(reagents[10].name, "Copper", "first reagent metadata is retained")
ns.AddReagent(reagents, 0 / 0, 5, "invalid", nil)
ns.AddReagent(reagents, 11, 0, "empty", nil)
T.Equal(reagents[11], nil, "invalid reagent inputs are ignored")

T.Finish("GameAPI")