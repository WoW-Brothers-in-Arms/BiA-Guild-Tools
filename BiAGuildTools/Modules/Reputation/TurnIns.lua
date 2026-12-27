-- TurnIns.lua: the items to turn in for reputation, and how many of them are in the bags. Only
-- counting; Reputation.lua shows the result.
--
-- Item IDs come from the client's own tables (build 1.60.1.71619), quantities and reputation from
-- guides for WoW: Forever (docs/superpowers/specs/2026-12-27-reputation-turn-ins-design.md). Left
-- out on purpose: cloth and crafted goods, and turn-ins that need other materials as well.
local _, ns = ...
local L = ns.L

local T = {}
ns.RepTurnIns = T

-- item: one kind of item, "need" of them per turn-in. set: one of each per turn-in, named by label.
-- rep: reputation per turn-in, without bonuses. min, max: first and last standing (reaction, 4 =
-- Neutral) the turn-in is open for; none = always. quests: the repeatable quests that take exactly
-- this (IDs from wowhead.com/forever), for the automatic turn-in (AutoTurnIn.lua). Crafting materials
-- have none on purpose: nobody should lose a Lava Core by talking to an NPC.
T.LIST = {
    -- Timbermaw Hold
    { faction = 576, item = 21377, need = 5, rep = 50, quests = { 8466, 8467 } }, -- Deadwood Headdress Feather (20739 is deprecated)
    { faction = 576, item = 21383, need = 5, rep = 50, quests = { 8469 } }, -- Winterfall Spirit Beads (20740 is deprecated)
    { faction = 576, item = 235256, need = 5, rep = 100, quests = { 86747 } }, -- Severed Legashi Horn
    { faction = 576, item = 273050, need = 5, rep = 100, quests = { 96246 } }, -- Blackmaw Pouch
    -- Argent Dawn
    { faction = 529, item = 12840, need = 20, rep = 25, quests = { 5402, 5408, 5510 } }, -- Minion's Scourgestone
    { faction = 529, item = 12841, need = 10, rep = 25, quests = { 5403, 5407, 5509 } }, -- Invader's Scourgestone
    { faction = 529, item = 12843, need = 1, rep = 25, quests = { 5404, 5406, 5508 } }, -- Corruptor's Scourgestone
    -- Cenarion Circle
    { faction = 609, item = 20404, need = 10, rep = 100, quests = { 8319 } }, -- Encrypted Twilight Text
    -- Thorium Brotherhood
    { faction = 59, item = 18945, need = 4, rep = 25, min = 5, max = 5, quests = { 7737 } }, -- Dark Iron Residue
    { faction = 59, item = 11370, need = 10, rep = 50, min = 4 },  -- Dark Iron Ore
    { faction = 59, item = 17012, need = 2, rep = 150, min = 4 },  -- Core Leather
    { faction = 59, item = 17010, need = 1, rep = 200, min = 4 },  -- Fiery Core
    { faction = 59, item = 17011, need = 1, rep = 200, min = 4 },  -- Lava Core
    { faction = 59, item = 11382, need = 1, rep = 200, min = 4 },  -- Blood of the Mountain
    -- Zandalar Tribe
    { faction = 270, set = { 19698, 19699, 19700 }, need = 3, rep = 25, label = L.REP_COINS_ZULIAN,
        quests = { 8195 } },
    { faction = 270, set = { 19701, 19702, 19703 }, need = 3, rep = 25, label = L.REP_COINS_GURUBASHI,
        quests = { 8238 } },
    { faction = 270, set = { 19704, 19705, 19706 }, need = 3, rep = 25, label = L.REP_COINS_SANDFURY,
        quests = { 8239 } },
}

local byQuest = {}
for _, entry in ipairs(T.LIST) do
    for _, questID in ipairs(entry.quests or {}) do byQuest[questID] = entry end
end

function T.ByQuest(questID)
    return questID and byQuest[questID]
end

-- Whether itemID is the entry's item or one of its set.
function T.Has(entry, itemID)
    if entry.item then return entry.item == itemID end
    for _, id in ipairs(entry.set) do
        if id == itemID then return true end
    end
    return false
end

local known -- entry -> { total, times } as last seen; nil until Remember ran

function T.InBags(itemID)
    return C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID) or 0
end

-- have: items towards a turn-in (of a set: how many of its kinds); times: how many turn-ins they
-- are enough for; total: all of them, to notice new ones.
local function Count(entry)
    if entry.item then
        local n = T.InBags(entry.item)
        return n, math.floor(n / entry.need), n
    end
    local kinds, times, total = 0, nil, 0
    for _, id in ipairs(entry.set) do
        local n = T.InBags(id)
        if n > 0 then kinds = kinds + 1 end
        times = math.min(times or n, n)
        total = total + n
    end
    return kinds, times, total
end

function T.ItemName(itemID)
    return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or ("#" .. itemID)
end

function T.Name(entry)
    return entry.label or T.ItemName(entry.item)
end

-- The item's icon (of a set: its first item's); a question mark while the game doesn't know it.
function T.Icon(entry)
    return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.item or entry.set[1])
        or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- The turn-in items in the bags for a faction at that standing: { entry, have, need, times }.
-- times is 0 while the standing is too low; items no longer taken are left out.
function T.ForFaction(factionID, reaction)
    local out = {}
    for _, entry in ipairs(T.LIST) do
        if entry.faction == factionID and (not entry.max or reaction <= entry.max) then
            local have, times = Count(entry)
            if have > 0 then
                if entry.min and reaction < entry.min then times = 0 end
                out[#out + 1] = { entry = entry, have = have, need = entry.need, times = times }
            end
        end
    end
    return out
end

-- Takes what is in the bags now as known.
function T.Remember()
    known = {}
    for _, entry in ipairs(T.LIST) do
        local _, times, total = Count(entry)
        known[entry] = { total = total, times = times }
    end
end

-- The items that became more since the last call: { entry, full }, full: enough for another turn-in.
-- Empty before the first Remember.
function T.Changes()
    local out = {}
    if not known then return out end
    for _, entry in ipairs(T.LIST) do
        local old = known[entry]
        local _, times, total = Count(entry)
        if total > old.total then out[#out + 1] = { entry = entry, full = times > old.times } end
        old.total, old.times = total, times
    end
    return out
end
