-- Live bank inventory planning and controlled withdrawals for the current view.
local _, ns = ...

local BANK_BAGS = {6, 7, 8, 9, 10, 11, 12, 13, 14}
local PLAYER_BAGS = {0, 1, 2, 3, 4}

local activeRun, nextRun = nil, 0
local waitingForUpdates = false
local waitGeneration = 0
local inventoryEventGeneration = 0
local expectedUpdate
local transferred = 0

local function ContainerAPI(name)
    if C_Container and type(C_Container[name]) == "function" then
        return C_Container[name]
    end
    local fn = _G[name]
    if type(fn) == "function" then
        return fn
    end
end

local function ContainerSlots(bag)
    local fn = ContainerAPI("GetContainerNumSlots")
    if not fn then
        return 0
    end
    local ok, slots = pcall(fn, bag)
    return ok and ns.IsNum(slots) and math.max(0, math.floor(slots)) or 0
end

local function ContainerItem(bag, slot)
    local itemID
    local getItemID = ContainerAPI("GetContainerItemID")
    if getItemID then
        local ok, id = pcall(getItemID, bag, slot)
        if ok and ns.IsNum(id) then
            itemID = id
        end
    end

    local getInfo = ContainerAPI("GetContainerItemInfo")
    if not getInfo then
        return itemID and {id = itemID, count = 1} or nil
    end

    local ok, a, b, c, d, e, f, g, h, i, j = pcall(getInfo, bag, slot)
    if not ok then
        return nil
    end
    if type(a) == "table" then
        itemID = itemID or (ns.IsNum(a.itemID) and a.itemID or nil)
        local count = ns.IsNum(a.stackCount) and a.stackCount or (itemID and 1 or nil)
        return {
            id = itemID,
            count = count,
            locked = a.isLocked == true
        }
    end

    itemID = itemID or (ns.IsNum(j) and j or nil)
    return {
        id = itemID,
        count = ns.IsNum(b) and b or (itemID and 1 or nil),
        locked = c == true
    }
end

local function BankStacks(itemID)
    local stacks = {}
    for _, bag in ipairs(BANK_BAGS) do
        for slot = 1, ContainerSlots(bag) do
            local item = ContainerItem(bag, slot)
            if item and item.id == itemID and not item.locked and ns.IsNum(item.count) and item.count > 0 then
                stacks[#stacks + 1] = {
                    bag = bag,
                    slot = slot,
                    count = math.floor(item.count)
                }
            end
        end
    end
    return stacks
end

local function ItemMaxStack(itemID)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" then
        return nil
    end
    local ok, name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack = pcall(fn, itemID)
    return ok and ns.IsNum(maxStack) and math.max(1, math.floor(maxStack)) or nil
end

local function BagAcceptsItem(itemID, bag)
    local getFreeSlots = ContainerAPI("GetContainerNumFreeSlots")
    if not getFreeSlots then
        return bag == 0
    end
    local ok, _, bagFamily = pcall(getFreeSlots, bag)
    if not ok or not ns.IsNum(bagFamily) then
        return bag == 0
    end
    if bagFamily == 0 then
        return true
    end

    local getItemFamily = (C_Item and C_Item.GetItemFamily) or GetItemFamily
    if type(getItemFamily) ~= "function" then
        return false
    end
    local itemOK, itemFamily = pcall(getItemFamily, itemID)
    if not itemOK or not ns.IsNum(itemFamily) then
        return false
    end

    local bitLibrary = bit or bit32
    if bitLibrary and type(bitLibrary.band) == "function" then
        return bitLibrary.band(bagFamily, itemFamily) ~= 0
    end
    while bagFamily > 0 and itemFamily > 0 do
        if bagFamily % 2 == 1 and itemFamily % 2 == 1 then
            return true
        end
        bagFamily = math.floor(bagFamily / 2)
        itemFamily = math.floor(itemFamily / 2)
    end
    return false
end

local function BagDestination(itemID, sourceCount, wanted)
    local maxStack = ItemMaxStack(itemID)
    local empty
    for _, bag in ipairs(PLAYER_BAGS) do
        for slot = 1, ContainerSlots(bag) do
            local item = ContainerItem(bag, slot)
            if not (item and item.locked) then
                if item and item.id == itemID and maxStack and ns.IsNum(item.count) then
                    local space = maxStack - item.count
                    if space > 0 then
                        return {bag = bag, slot = slot, capacity = math.min(space, sourceCount, wanted)}
                    end
                elseif not (item and item.id) and not empty and BagAcceptsItem(itemID, bag) then
                    empty = {bag = bag, slot = slot, capacity = math.min(sourceCount, wanted)}
                end
            end
        end
    end
    return empty
end

local function CursorState()
    local occupied = false
    local known = false
    local checks = {}
    if type(CursorHasItem) == "function" then
        checks[#checks + 1] = CursorHasItem
    end
    if type(CursorHasMoney) == "function" then
        checks[#checks + 1] = CursorHasMoney
    end
    if type(CursorHasSpell) == "function" then
        checks[#checks + 1] = CursorHasSpell
    end
    for _, fn in ipairs(checks) do
        local ok, value = pcall(fn)
        if not ok then
            return nil
        end
        known = true
        if value then
            occupied = true
        end
    end
    if type(GetCursorInfo) == "function" then
        local ok, cursorType = pcall(GetCursorInfo)
        if not ok then
            return nil
        end
        known = true
        if cursorType then
            occupied = true
        end
    end
    if not known then
        return nil
    end
    return occupied
end

local function InCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, inCombat = pcall(InCombatLockdown)
    return not ok or inCombat == true
end

function ns.SetBankOpen(isOpen)
    ns.bankOpen = isOpen == true
    if not ns.bankOpen then
        nextRun = nextRun + 1
        activeRun = nil
        waitingForUpdates = false
        waitGeneration = waitGeneration + 1
        inventoryEventGeneration = inventoryEventGeneration + 1
        expectedUpdate = nil
    end
end

function ns.GetWithdrawPlan(display)
    if type(display) ~= "table" then
        display = ns.BuildDisplay()
    end

    local needed = {}
    for _, row in ipairs(type(display) == "table" and display or {}) do
        if row.kind == "reagent" and ns.IsNum(row.id) and ns.IsNum(row.need) and row.need > 0 then
            needed[row.id] = (needed[row.id] or 0) + math.floor(row.need)
        end
    end

    local itemIDs = {}
    for itemID in pairs(needed) do
        itemIDs[#itemIDs + 1] = itemID
    end
    table.sort(itemIDs)

    local plan = {}
    for _, itemID in ipairs(itemIDs) do
        local carried = ns.GetOwned(itemID, false)
        carried = ns.IsNum(carried) and math.max(0, math.floor(carried)) or 0
        local shortage = math.max(0, needed[itemID] - carried)
        if shortage > 0 then
            local stacks = BankStacks(itemID)
            local bankCount = 0
            for _, stack in ipairs(stacks) do
                bankCount = bankCount + stack.count
            end
            local amount = math.min(shortage, bankCount)
            if amount > 0 then
                plan[#plan + 1] = {
                    id = itemID,
                    need = needed[itemID],
                    carried = carried,
                    bank = bankCount,
                    amount = amount,
                    stacks = stacks
                }
            end
        end
    end
    return plan
end

function ns.ShouldShowWithdrawButton(display)
    return ns.bankOpen == true and #ns.GetWithdrawPlan(display) > 0
end

local function Finish(run, message)
    if activeRun ~= run then
        return
    end
    activeRun = nil
    waitingForUpdates = false
    waitGeneration = waitGeneration + 1
    inventoryEventGeneration = inventoryEventGeneration + 1
    expectedUpdate = nil
    if message then
        ns.Print(message)
    elseif transferred > 0 then
        ns.Print("Bank withdrawal complete.")
    end
end

local function FindTransfer(plan)
    for _, reagent in ipairs(plan) do
        for _, source in ipairs(reagent.stacks) do
            local amount = math.min(reagent.amount, source.count)
            local destination = BagDestination(reagent.id, source.count, amount)
            if destination and destination.capacity > 0 then
                return reagent, source, destination, destination.capacity
            end
        end
    end
end

local ProcessNext

local function InventoryUpdateConfirmed()
    if not expectedUpdate then
        return false
    end
    local carried = ns.GetOwned(expectedUpdate.id, false)
    if not ns.IsNum(carried) or carried < expectedUpdate.carried + expectedUpdate.amount then
        return false
    end
    local bankCount = 0
    for _, stack in ipairs(BankStacks(expectedUpdate.id)) do
        bankCount = bankCount + stack.count
    end
    return bankCount <= expectedUpdate.bank - expectedUpdate.amount
end

local function ContinueAfterUpdate(run, generation)
    if activeRun == run and waitingForUpdates and waitGeneration == generation and InventoryUpdateConfirmed() then
        waitingForUpdates = false
        waitGeneration = waitGeneration + 1
        expectedUpdate = nil
        ProcessNext(run)
    end
end

local function WaitForInventoryUpdates(run, reagent, amount)
    waitingForUpdates = true
    waitGeneration = waitGeneration + 1
    local generation = waitGeneration
    expectedUpdate = {
        id = reagent.id,
        carried = reagent.carried,
        bank = reagent.bank,
        amount = amount
    }
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.75, function()
            if activeRun == run and waitingForUpdates and waitGeneration == generation then
                if InventoryUpdateConfirmed() then
                    ContinueAfterUpdate(run, generation)
                else
                    Finish(run, "Couldn't confirm the inventory update; stopped the withdrawal.")
                end
            end
        end)
    else
        Finish(run, "Couldn't confirm the inventory update; stopped the withdrawal.")
    end
end

ProcessNext = function(run)
    if activeRun ~= run then
        return
    end
    if ns.bankOpen ~= true then
        Finish(run)
        return
    end
    if InCombat() then
        Finish(run, "Withdraw stopped because you entered combat.")
        return
    end
    if CursorState() ~= false then
        Finish(run, "Withdraw stopped because the cursor is occupied or unavailable.")
        return
    end

    local plan = ns.GetWithdrawPlan()
    if #plan == 0 then
        Finish(run)
        return
    end

    local reagent, source, destination, amount = FindTransfer(plan)
    if not source then
        Finish(run, "Your bags don't have room for the needed reagents.")
        return
    end
    local itemID = reagent.id

    local pickUp
    if amount < source.count then
        pickUp = ContainerAPI("SplitContainerItem")
        if not pickUp then
            Finish(run, "This client doesn't support splitting bank stacks.")
            return
        end
        local ok = pcall(pickUp, source.bag, source.slot, amount)
        if not ok then
            Finish(run, "Couldn't split the bank stack; withdrawal stopped.")
            return
        end
    else
        pickUp = ContainerAPI("PickupContainerItem")
        if not pickUp then
            Finish(run, "This client doesn't support withdrawing bank items.")
            return
        end
        local ok = pcall(pickUp, source.bag, source.slot)
        if not ok then
            Finish(run, "Couldn't pick up the bank stack; withdrawal stopped.")
            return
        end
    end

    if CursorState() ~= true then
        Finish(run, "Couldn't verify the bank item on the cursor; withdrawal stopped.")
        return
    end

    local place = ContainerAPI("PickupContainerItem")
    if not place then
        Finish(run, "Couldn't place the bank item in your bags; it remains on the cursor.")
        return
    end
    local ok = pcall(place, destination.bag, destination.slot)
    if not ok then
        Finish(run, "Couldn't place the bank item in your bags; it remains on the cursor.")
        return
    end
    if CursorState() ~= false then
        Finish(run, "Couldn't verify the placement; check your cursor before continuing.")
        return
    end

    transferred = transferred + amount
    WaitForInventoryUpdates(run, reagent, amount)
end

function ns.OnBankInventoryChanged()
    if activeRun and waitingForUpdates then
        local run = activeRun
        inventoryEventGeneration = inventoryEventGeneration + 1
        local eventGeneration = inventoryEventGeneration
        local generation = waitGeneration
        local function Continue()
            if inventoryEventGeneration == eventGeneration then
                ContinueAfterUpdate(run, generation)
            end
        end
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.1, Continue)
        else
            Continue()
        end
    end
end

function ns.WithdrawNeeded()
    if ns.bankOpen ~= true then
        ns.Print("Open your bank before withdrawing reagents.")
        return false
    end
    if activeRun then
        return false
    end
    if InCombat() then
        ns.Print("You can't withdraw reagents while in combat.")
        return false
    end
    if CursorState() ~= false then
        ns.Print("Clear your cursor before withdrawing reagents.")
        return false
    end

    local plan = ns.GetWithdrawPlan()
    if #plan == 0 then
        ns.Print("There are no needed reagents available in your bank.")
        return false
    end

    nextRun = nextRun + 1
    activeRun = nextRun
    transferred = 0
    ProcessNext(activeRun)
    return true
end