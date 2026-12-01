local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)

local frame = {registered = {}}
function frame:RegisterEvent(event)
    self.registered[event] = true
    return true
end
function frame:SetScript(script, callback)
    self.script = script
    self.callback = callback
end
CreateFrame = function()
    return frame
end
local timers = {}
C_Timer = {After = function(delay, callback)
    timers[#timers + 1] = {delay = delay, callback = callback}
end}

local calls = {}
local function Record(name, ...)
    calls[#calls + 1] = {name, ...}
end
ns.SanitizeDB = function()
    ns.db = {loaded = true}
    Record("sanitize")
end
ns.RegisterSettings = function()
    Record("settings")
end
ns.HookClassicButtons = function()
    Record("hook")
end
ns.SelectCharacter = function(force)
    Record("select", force)
    if force then
        ns.cdb = {recipes = {}}
        return true
    end
    return false
end
ns.CreateMainFrame = function()
    Record("create")
    ns.frame = {}
end
ns.Refresh = function()
    Record("refresh")
end
ns.SetBankOpen = function(open)
    Record("bank", open)
end
ns.OnBankInventoryChanged = function()
    Record("bank-inventory")
end
ns.OnGlobalMouseDown = function(button)
    Record("mouse", button)
end
ns.OnCraftSucceeded = function(spellID)
    Record("craft", spellID)
end
ns.ScheduleIndex = function()
    Record("index")
end

T.LoadAddon("GroceryList.lua", ns)
T.Equal(frame.script, "OnEvent", "event frame receives handler")
T.True(frame.registered.ADDON_LOADED, "addon load event is registered")
T.True(frame.registered.BANKFRAME_OPENED, "bank open event is registered")
T.True(frame.registered.BANKFRAME_CLOSED, "bank close event is registered")
T.True(frame.registered.PLAYERBANKSLOTS_CHANGED, "bank slot event is registered")
T.True(ns.registered.GLOBAL_MOUSE_DOWN, "mouse event registration is recorded")

frame.callback(frame, "BANKFRAME_OPENED")
T.Equal(#calls, 0, "pre-login bank event is ignored without database")

frame.callback(frame, "ADDON_LOADED", "UnrelatedAddon")
T.Equal(#calls, 0, "unrelated addon load does not initialize GroceryList")
frame.callback(frame, "ADDON_LOADED", "Blizzard_CraftUI")
T.Equal(calls[#calls][1], "hook", "loading profession UI hooks classic buttons")
frame.callback(frame, "ADDON_LOADED", "GroceryList")
T.True(ns.db.loaded, "addon load sanitizes saved data")
T.Equal(calls[3][1], "settings", "addon load registers settings")

frame.callback(frame, "PLAYER_LOGIN")
T.Equal(ns.cdb, nil, "login defers when character identity is unavailable")
frame.callback(frame, "PLAYER_ENTERING_WORLD")
T.True(ns.cdb ~= nil, "entering world retries character selection")
T.Equal(calls[#calls - 1][1], "create", "successful selection creates window")
T.Equal(calls[#calls][1], "refresh", "window creation refreshes view")

local beforeBank = #calls
frame.callback(frame, "BANKFRAME_OPENED")
T.Equal(calls[beforeBank + 1][1], "bank", "bank open updates bank lifecycle")
T.Equal(calls[beforeBank + 1][2], true, "bank open sets open state")
T.Equal(calls[beforeBank + 2][1], "refresh", "bank open refreshes the display")
frame.callback(frame, "BANKFRAME_CLOSED")
T.Equal(calls[#calls - 1][2], false, "bank close clears open state")

local beforeBags = #calls
frame.callback(frame, "BAG_UPDATE_DELAYED")
T.Equal(calls[beforeBags + 1][1], "refresh", "bag update refreshes view")
T.Equal(calls[beforeBags + 2][1], "bank-inventory", "bag update advances bank transfer")
frame.callback(frame, "PLAYERBANKSLOTS_CHANGED")
T.Equal(calls[#calls][1], "bank-inventory", "bank slot update advances transfer")

local refreshBeforeItemInfo = 0
for _, call in ipairs(calls) do
    if call[1] == "refresh" then
        refreshBeforeItemInfo = refreshBeforeItemInfo + 1
    end
end
frame.callback(frame, "GET_ITEM_INFO_RECEIVED")
frame.callback(frame, "GET_ITEM_INFO_RECEIVED")
T.Equal(#timers, 1, "item cache refreshes are coalesced")
T.Equal(timers[1].delay, 0.3, "item cache refresh is delayed")
table.remove(timers, 1).callback()
local refreshAfterItemInfo = 0
for _, call in ipairs(calls) do
    if call[1] == "refresh" then
        refreshAfterItemInfo = refreshAfterItemInfo + 1
    end
end
T.Equal(refreshAfterItemInfo, refreshBeforeItemInfo + 1, "item cache callback refreshes once")

frame.callback(frame, "GLOBAL_MOUSE_DOWN", "LeftButton")
T.Equal(calls[#calls][1], "mouse", "global click is forwarded")
frame.callback(frame, "UNIT_SPELLCAST_SUCCEEDED", "target", nil, 99)
T.Equal(calls[#calls][1], "mouse", "non-player craft is ignored")
frame.callback(frame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, 99)
T.Equal(calls[#calls][1], "craft", "player craft is forwarded")
T.Equal(calls[#calls][2], 99, "craft spell id is forwarded")

local beforeIndex = #calls
frame.callback(frame, "TRADE_SKILL_SHOW")
T.Equal(calls[beforeIndex + 1][1], "hook", "opening profession retries classic button hooks")
T.Equal(calls[beforeIndex + 2][1], "index", "opening profession schedules scan")
frame.callback(frame, "TRADE_SKILL_LIST_UPDATE")
T.Equal(calls[#calls][1], "index", "profession update schedules scan")
local beforeHook = #calls
frame.callback(frame, "TRADE_SKILL_UPDATE")
T.Equal(calls[beforeHook + 1][1], "hook", "classic profession update retries button hooks")
frame.callback(frame, "CRAFT_SHOW")
T.Equal(calls[#calls][1], "hook", "classic craft window event retries button hooks")

T.Finish("GroceryList")