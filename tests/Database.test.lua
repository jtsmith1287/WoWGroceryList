local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
T.LoadAddon("Database.lua", ns)

GroceryListDB = {
    includeBank = "yes",
    maxRows = 100.9,
    modifier = "super",
    pos = {point = "INVALID", relPoint = "CENTER", x = 1, y = 2},
    iconVersion = 1,
    chars = {
        Good = {
            recipes = {
                z = {
                    name = "Zinc Ring",
                    count = 2.7,
                    spellID = "bad",
                    icon = {},
                    seq = 8,
                    reagents = {
                        [12] = {qty = 1.9, name = 99},
                        [13] = {qty = 0},
                        broken = {qty = 2}
                    }
                },
                a = {name = "No reagents", count = 1, reagents = {}}
            }
        },
        Damaged = {recipes = "not a recipe map"},
        Invalid = {recipes = {x = {name = "Bad", count = 1, reagents = {bad = {qty = 2}}}}}
    }
}
ns.SanitizeDB()

T.Equal(ns.db, GroceryListDB, "saved database is attached to the namespace")
T.Equal(ns.db.includeBank, true, "invalid bank preference defaults on")
T.Equal(ns.db.maxRows, 40, "row count is clamped and floored")
T.Equal(ns.db.modifier, "alt", "invalid modifier defaults to alt")
T.Equal(ns.db.pos, nil, "invalid window position is discarded")
T.Equal(ns.db.iconVersion, 2, "icon cache version is updated")
T.Equal(ns.db.chars.Good.recipes.z.count, 2, "recipe count is floored")
T.Equal(ns.db.chars.Good.recipes.z.spellID, nil, "invalid spell id is removed")
T.Equal(ns.db.chars.Good.recipes.z.icon, nil, "old and invalid icons are reset")
T.Equal(ns.db.chars.Good.recipes.z.reagents[12].qty, 1, "reagent quantity is floored")
T.Equal(ns.db.chars.Good.recipes.z.reagents[12].name, nil, "invalid reagent name is removed")
T.Equal(ns.db.chars.Good.recipes.z.reagents[13], nil, "empty reagent entries are removed")
T.Equal(ns.db.chars.Good.recipes.z.reagents.broken, nil, "malformed reagent entries are removed")
T.Equal(ns.db.chars.Good.recipes.a, nil, "recipes without reagents are removed")
T.Equal(ns.db.chars.Good.recipes.z.seq, 1, "remaining recipe sequence is compacted")
T.Equal(ns.db.chars.Damaged.recipes and next(ns.db.chars.Damaged.recipes), nil, "invalid recipe map is replaced")
T.Equal(next(ns.db.chars.Invalid.recipes), nil, "recipes with no valid reagents are removed")

local defaults = {}
GroceryListDB = defaults
ns.SanitizeDB()
T.Equal(ns.db.includeBank, true, "missing bank preference defaults on")
T.Equal(ns.db.maxRows, 24, "missing row count uses default")
T.Equal(ns.db.pos, nil, "missing position remains unset")

GroceryListDB = false
ns.SanitizeDB()
T.True(type(GroceryListDB) == "table", "damaged top-level saved data is reset")
T.True(type(GroceryListDB.chars) == "table", "character table is initialized")

local character = {recipes = {}}
ns.SanitizeCharacter(character, false)
T.True(type(character.recipes) == "table", "missing character recipes are initialized")

T.Finish("Database")