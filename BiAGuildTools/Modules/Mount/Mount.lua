-- Mount.lua: puts on the Carrot on a Stick (or a chosen equipment set) while you ride, and the gear
-- from before once you get off.
--
-- C_Item.EquipItemByName and C_EquipmentSet.UseEquipmentSet are not protected, so this works without a
-- click. The game itself refuses equipment changes in combat (except weapons; Blizzard's own equipment
-- manager skips those slots in combat, see INVSLOTS_EQUIPABLE_IN_COMBAT), while casting and while
-- dead. Then the tool waits and tries again on PLAYER_REGEN_ENABLED, at the end of the cast or when
-- the player is alive again. Mounting itself is not possible in combat in Vanilla, so in practice
-- only switching back waits for combat to end (e.g. knocked off the mount, or got off to fight).
--
-- Only slots that held an item before are switched back: a slot that was empty keeps the riding gear.
-- If the player puts on something else in such a slot while riding, that slot is left alone.
local _, ns = ...
local L = ns.L

local M = ns:NewModule("mount", {
    title = L.MOUNT_TITLE,
    desc = L.MOUNT_DESC,
    enabledByDefault = false, -- changes equipment without being asked: the player turns it on
    defaults = {
        -- lowerSlot = true: the carrot goes into the lower trinket slot (14) instead of the upper (13)
        -- set = name of the equipment set to put on instead of only the carrot
        -- saved = { [slot] = link }: what to put back on when getting off
        -- worn = { [slot] = itemID }: what the tool put on there (anything else: the player changed it)
    },
})

M.CARROT = 11122 -- Carrot on a Stick
local UPPER, LOWER = 13, 14
local RETRY = 1 -- seconds between tries when the game didn't switch back yet
local MAX_TRIES = 5
local AFTER_CAST = 0.3 -- seconds after a cast ended before trying (the game may still be busy)
-- C_EquipmentSet.GetItemIDs: 0 = the set leaves the slot empty, 1 = slot ignored, -1 = item missing
local SET_ITEM_NONE = 1

local rideHandled -- this ride: the riding gear went on, or there was nothing to put on
local combatNoted -- "switching back after combat" was said
local tries = 0 -- tries to switch back so far
local retryQueued

M.options = {
    { key = "lowerSlot", label = L.MOUNT_OPTION_LOWER },
}

local function Equip(item, slot)
    C_Item.EquipItemByName(item, slot)
end

local function IsRiding()
    return IsMounted() and not UnitOnTaxi("player")
end

-- Why the game would refuse an equipment change right now: "combat", "busy" or nil.
local function Blocked()
    if UnitAffectingCombat("player") then return "combat" end
    if UnitIsDeadOrGhost("player") or UnitCastingInfo("player") or UnitChannelInfo("player") then return "busy" end
end

local function FindInBags(match)
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and match(info) then return info end
        end
    end
end

local function Forget(slot)
    local saved = M.db.saved
    if not saved then return end
    saved[slot] = nil
    if M.db.worn then M.db.worn[slot] = nil end
    if next(saved) == nil then
        M.db.saved, M.db.worn = nil, nil
        tries = 0
    end
end

-- The chosen equipment set's ID, or nil (says so once per ride when the set is gone).
local function RidingSet()
    local name = M.db.set
    if not name or not C_EquipmentSet then return nil end
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if not id then M:Print(L.MOUNT_SET_NOT_FOUND:format(name)) end
    return id
end

-- Puts on the riding set: remembers what each slot it changes held until now.
local function PutOnSet(id)
    local ids = C_EquipmentSet.GetItemIDs(id) or {}
    local ignored = C_EquipmentSet.GetIgnoredSlots(id) or {}
    local saved, worn = {}, {}
    for slot = 1, 19 do
        local itemID = ids[slot]
        if itemID and itemID > SET_ITEM_NONE and not ignored[slot] and GetInventoryItemID("player", slot) ~= itemID then
            worn[slot] = itemID
            saved[slot] = GetInventoryItemLink("player", slot) -- nil for an empty slot: nothing to put back
        end
    end
    if next(worn) == nil then return end -- the set is on already
    if next(saved) then M.db.saved, M.db.worn = saved, worn end
    C_EquipmentSet.UseEquipmentSet(id)
end

-- Puts on the carrot: remembers the trinket that was in its slot.
local function PutOnCarrot()
    if GetInventoryItemID("player", UPPER) == M.CARROT or GetInventoryItemID("player", LOWER) == M.CARROT then return end
    local carrot = FindInBags(function(info) return info.itemID == M.CARROT end)
    if not carrot then
        M:Print(L.MOUNT_NO_CARROT)
        return
    end
    local slot = M.db.lowerSlot and LOWER or UPPER
    local old = GetInventoryItemLink("player", slot)
    if old then M.db.saved, M.db.worn = { [slot] = old }, { [slot] = M.CARROT } end
    Equip(carrot.hyperlink or M.CARROT, slot)
end

local function PutOn()
    if Blocked() then return end -- tried again after combat, the cast or death
    rideHandled = true
    local id = RidingSet()
    if id then PutOnSet(id) else PutOnCarrot() end
end

local Update

local function QueueRetry()
    if retryQueued then return end
    retryQueued = true
    ns.After(RETRY, function()
        retryQueued = false
        if M:IsEnabled() then Update() end
    end)
end

-- Puts the remembered items back on. The game confirms each with PLAYER_EQUIPMENT_CHANGED; slots
-- that didn't change yet are tried again a few times.
local function SwitchBack()
    local blocked = Blocked()
    if blocked == "combat" then
        if not combatNoted then M:Print(L.MOUNT_AFTER_COMBAT) end
        combatNoted = true
        return
    elseif blocked then
        return
    end
    combatNoted = false
    for slot, link in pairs(M.db.saved) do
        if GetInventoryItemLink("player", slot) == link then
            Forget(slot) -- back on already
        elseif GetInventoryItemID("player", slot) ~= (M.db.worn and M.db.worn[slot]) then
            Forget(slot) -- the player put on something else meanwhile
        elseif not FindInBags(function(info) return info.hyperlink == link end) then
            M:Print(L.MOUNT_NOT_IN_BAGS:format(link))
            Forget(slot)
        else
            Equip(link, slot)
        end
    end
    if not M.db.saved then return end
    tries = tries + 1
    if tries >= MAX_TRIES then
        for slot, link in pairs(M.db.saved) do
            M:Print(L.MOUNT_COULD_NOT:format(link))
            M.db.saved[slot] = nil
        end
        M.db.saved, M.db.worn, tries = nil, nil, 0
        return
    end
    QueueRetry()
end

function Update()
    if UnitOnTaxi("player") then return end
    if IsMounted() then
        if not rideHandled and not M.db.saved then PutOn() end
    else
        rideHandled = false
        if M.db.saved then SwitchBack() end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
M:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED", Update)
M:RegisterEvent("UNIT_AURA", function(unit) if unit == "player" then Update() end end) -- mounts are auras
M:RegisterEvent("PLAYER_REGEN_ENABLED", Update)
M:RegisterEvent("PLAYER_ALIVE", Update)
M:RegisterEvent("PLAYER_UNGHOST", Update)
M:RegisterEvent("PLAYER_CONTROL_GAINED", Update) -- e.g. the end of a flight path
M:RegisterEvent("PLAYER_ENTERING_WORLD", Update)

local function AfterCast(unit)
    if unit ~= "player" or not (M.db.saved or (IsRiding() and not rideHandled)) then return end
    ns.After(AFTER_CAST, function() if M:IsEnabled() then Update() end end)
end
M:RegisterEvent("UNIT_SPELLCAST_STOP", AfterCast)
M:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", AfterCast)

M:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(slot)
    local saved = M.db.saved
    if not saved or not saved[slot] then return end
    if GetInventoryItemLink("player", slot) == saved[slot] then
        Forget(slot) -- switched back
    elseif GetInventoryItemID("player", slot) ~= (M.db.worn and M.db.worn[slot]) then
        Forget(slot) -- the player put on something else: leave this slot alone
    end
end)

function M:OnLogin()
    Update()
end

M:OnToggled(function(on) if on then Update() end end)

---------------------------------------------------------------------------
-- /bia mount
---------------------------------------------------------------------------
local function SetNames()
    local names = {}
    if not C_EquipmentSet then return names end
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(id)
        if name then names[#names + 1] = name end
    end
    table.sort(names)
    return names
end

local function PrintSets()
    local names = SetNames()
    if #names == 0 then
        M:Print(L.MOUNT_NO_SETS)
    else
        M:Print(L.MOUNT_SETS:format(table.concat(names, ", ")))
    end
end

local function PrintStatus()
    if M.db.set then
        M:Print(L.MOUNT_STATUS_SET:format(M.db.set))
    else
        M:Print(L.MOUNT_STATUS_CARROT:format(M.db.lowerSlot and L.MOUNT_SLOT_LOWER or L.MOUNT_SLOT_UPPER))
    end
end

M.slashAllowsEmpty = true
M:RegisterSlash("mount", function(msg, lower)
    local cmd = lower:match("^(%S*)")
    local arg = strtrim(msg:sub(#cmd + 1))
    if lower == "" then
        PrintStatus()
    elseif cmd == "set" then
        if arg == "" then
            PrintStatus()
            PrintSets()
        elseif arg:lower() == "off" then
            M.db.set = nil
            M:Print(L.MOUNT_SET_CLEARED)
        elseif C_EquipmentSet and C_EquipmentSet.GetEquipmentSetID(arg) then
            M.db.set = arg
            M:Print(L.MOUNT_SET_CHOSEN:format(arg))
        else
            M:Print(L.MOUNT_SET_NOT_FOUND:format(arg))
            PrintSets()
        end
    else
        M:Print(L.MOUNT_UNKNOWN_COMMAND:format("/bia mount help"))
    end
end, { "set <" .. L.MOUNT_HELP_SET_NAME .. "> – " .. L.MOUNT_HELP_SET, "set off – " .. L.MOUNT_HELP_SET_OFF })
