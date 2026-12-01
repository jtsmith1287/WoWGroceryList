local checks = 0

local function Equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, (message or "values differ") .. ": expected " .. tostring(expected) .. ", got " ..
                                   tostring(actual))
end

local function NewWorld(display, options)
    options = options or {}
    local containers = {}
    local cursor = options.cursor
    local timers = {}
    local messages = {}

    local function SetBag(bag, size, items)
        containers[bag] = {size = size, items = items or {}}
    end

    local function ItemAt(bag, slot)
        local container = containers[bag]
        return container and container.items[slot]
    end

    C_Container = {
        GetContainerNumSlots = function(bag)
            return containers[bag] and containers[bag].size or 0
        end,
        GetContainerItemID = function(bag, slot)
            local item = ItemAt(bag, slot)
            return item and item.itemID
        end,
        GetContainerItemInfo = function(bag, slot)
            local item = ItemAt(bag, slot)
            if not item then
                return nil
            end
            return {
                itemID = item.itemID,
                stackCount = item.stackCount,
                isLocked = item.isLocked
            }
        end,
        SplitContainerItem = function(bag, slot, amount)
            local item = ItemAt(bag, slot)
            assert(item and not item.isLocked and not cursor)
            assert(amount > 0 and amount < item.stackCount)
            item.stackCount = item.stackCount - amount
            cursor = {itemID = item.itemID, stackCount = amount}
        end,
        PickupContainerItem = function(bag, slot)
            local container = containers[bag]
            local item = ItemAt(bag, slot)
            assert(container and not (item and item.isLocked))
            if not cursor then
                assert(item)
                cursor = {itemID = item.itemID, stackCount = item.stackCount}
                container.items[slot] = nil
                return
            end

            if item then
                assert(item.itemID == cursor.itemID)
                local amount = math.min(cursor.stackCount, 20 - item.stackCount)
                item.stackCount = item.stackCount + amount
                cursor.stackCount = cursor.stackCount - amount
                if cursor.stackCount == 0 then
                    cursor = nil
                end
            else
                container.items[slot] = {itemID = cursor.itemID, stackCount = cursor.stackCount}
                cursor = nil
            end
        end
    }
    C_Item = {
        GetItemInfo = function()
            return "Test item", nil, nil, nil, nil, nil, nil, 20
        end
    }
    CursorHasItem = function()
        return cursor ~= nil
    end
    CursorHasMoney = function()
        return false
    end
    CursorHasSpell = function()
        return false
    end
    GetCursorInfo = function()
        return cursor and "item" or nil
    end
    InCombatLockdown = function()
        return options.inCombat == true
    end
    C_Timer = {
        After = function(delay, callback)
            timers[#timers + 1] = callback
        end
    }

    local ns = {
        db = {includeBank = options.includeBank ~= false},
        BuildDisplay = function()
            return display
        end,
        IsNum = function(value)
            return type(value) == "number" and value == value
        end,
        GetOwned = function(itemID, includeBank)
            local count = 0
            for bag = 0, 4 do
                local container = containers[bag]
                for slot = 1, container and container.size or 0 do
                    local item = ItemAt(bag, slot)
                    if item and item.itemID == itemID then
                        count = count + item.stackCount
                    end
                end
            end
            if includeBank then
                for bag = 6, 14 do
                    local container = containers[bag]
                    for slot = 1, container and container.size or 0 do
                        local item = ItemAt(bag, slot)
                        if item and item.itemID == itemID then
                            count = count + item.stackCount
                        end
                    end
                end
            end
            return count
        end,
        Print = function(message)
            messages[#messages + 1] = message
        end
    }

    assert(loadfile("Bank.lua"))("GroceryList", ns)

    return {
        ns = ns,
        setBag = SetBag,
        itemAt = ItemAt,
        setCursor = function(item)
            cursor = item
        end,
        hasCursor = function()
            return cursor ~= nil
        end,
        runTimer = function()
            local callback = table.remove(timers, 1)
            assert(callback, "no scheduled transfer callback")
            callback()
        end,
        messageCount = function()
            return #messages
        end
    }
end

local copper = 2770

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 10}}, {includeBank = false})
    world.setBag(0, 2, {[1] = {itemID = copper, stackCount = 8}})
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 3}})
    world.ns.SetBankOpen(true)

    local plan = world.ns.GetWithdrawPlan()
    Equal(plan[1].amount, 2, "withdrawal is only the shortage")
    Equal(world.ns.ShouldShowWithdrawButton(), true, "Include Bank disabled does not hide the action")
    Equal(world.ns.WithdrawNeeded(), true, "withdrawal starts")
    Equal(world.itemAt(0, 1).stackCount, 10, "only two items are added to the carried stack")
    Equal(world.itemAt(6, 1).stackCount, 1, "bank remainder stays in the bank")
    world.ns.OnBankInventoryChanged()
    Equal(world.ns.GetWithdrawPlan()[1], nil, "no additional items are withdrawn after the shortage is met")
end

do
    local world = NewWorld({
        {kind = "reagent", id = copper, need = 3},
        {kind = "reagent", id = copper, need = 7}
    })
    world.setBag(0, 1, {[1] = {itemID = copper, stackCount = 8}})
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 3}})
    Equal(world.ns.GetWithdrawPlan()[1].amount, 2, "shared reagent requirements are combined")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 10}})
    world.setBag(0, 1, {[1] = {itemID = copper, stackCount = 8}})
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1}})
    Equal(world.ns.GetWithdrawPlan()[1].amount, 1, "withdrawal is limited by partial bank availability")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 10}})
    world.setBag(0, 1, {[1] = {itemID = copper, stackCount = 10}})
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 3}})
    Equal(#world.ns.GetWithdrawPlan(), 0, "completed shortages produce no withdrawal plan")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 8}})
    world.setBag(0, 2)
    world.setBag(6, 2, {
        [1] = {itemID = copper, stackCount = 3},
        [2] = {itemID = copper, stackCount = 4}
    })
    world.ns.SetBankOpen(true)
    world.ns.WithdrawNeeded()
    Equal(world.itemAt(6, 2).stackCount, 4, "only the first stack is processed before inventory updates")
    world.ns.OnBankInventoryChanged()
    world.runTimer()
    Equal(world.itemAt(6, 2), nil, "the next stack is processed after the update")
    world.runTimer()
    world.ns.OnBankInventoryChanged()
    world.runTimer()
    world.runTimer()
    Equal(world.ns.GetWithdrawPlan()[1], nil, "partial bank supply is exhausted without over-withdrawing")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 1}})
    world.setBag(0, 1)
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1, isLocked = true}})
    world.ns.SetBankOpen(true)
    Equal(world.ns.ShouldShowWithdrawButton(), false, "locked bank stacks aren't available")
    Equal(world.ns.GetWithdrawPlan()[1], nil, "locked bank stacks aren't planned")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 1}})
    world.setBag(0, 1, {[1] = {itemID = 999, stackCount = 1}})
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1}})
    world.ns.SetBankOpen(true)
    Equal(world.ns.ShouldShowWithdrawButton(), true, "available bank reagents keep the action visible")
    world.ns.WithdrawNeeded()
    Equal(world.itemAt(6, 1).stackCount, 1, "a full bag doesn't move or lose the bank stack")
    Equal(world.hasCursor(), false, "a full bag leaves the cursor untouched")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 1}})
    world.setBag(0, 1)
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1}})
    world.ns.SetBankOpen(true)
    world.setCursor({itemID = 999, stackCount = 1})
    Equal(world.ns.WithdrawNeeded(), false, "busy cursor blocks the operation")
    Equal(world.itemAt(6, 1).stackCount, 1, "busy cursor doesn't change bank contents")
    Equal(world.hasCursor(), true, "busy cursor is left alone")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 1}}, {inCombat = true})
    world.setBag(0, 1)
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1}})
    world.ns.SetBankOpen(true)
    Equal(world.ns.WithdrawNeeded(), false, "combat blocks withdrawals")
    Equal(world.itemAt(6, 1).stackCount, 1, "combat leaves the bank stack alone")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 1}})
    world.setBag(0, 1)
    world.setBag(6, 1, {[1] = {itemID = copper, stackCount = 1}})
    world.ns.SetBankOpen(true)
    Equal(world.ns.ShouldShowWithdrawButton(), true, "bank open exposes an available withdrawal")
    world.ns.SetBankOpen(false)
    Equal(world.ns.ShouldShowWithdrawButton(), false, "bank close hides the action")
    Equal(world.ns.WithdrawNeeded(), false, "bank close blocks new withdrawals")
end

do
    local world = NewWorld({{kind = "reagent", id = copper, need = 3}})
    world.setBag(0, 2)
    world.setBag(6, 2, {
        [1] = {itemID = copper, stackCount = 1},
        [2] = {itemID = copper, stackCount = 2}
    })
    world.ns.SetBankOpen(true)
    world.ns.WithdrawNeeded()
    world.ns.SetBankOpen(false)
    world.runTimer()
    Equal(world.itemAt(6, 2).stackCount, 2, "closing the bank cancels the queued next withdrawal")
    Equal(world.hasCursor(), false, "bank close doesn't leave an item on the cursor")
end

print(string.format("Bank withdrawal tests passed (%d checks).", checks))