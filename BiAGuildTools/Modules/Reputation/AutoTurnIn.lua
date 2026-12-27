-- AutoTurnIn.lua: hands in the reputation items by itself once the player talks to the NPC (option
-- "autoTurnIn", off by default). Only the repeatable quests listed in TurnIns.lua, and only if the
-- quest wants nothing but the items listed there. Holding Shift leaves everything to the player.
--
-- One turn-in goes: the NPC's list (GOSSIP_SHOW, or QUEST_GREETING for NPCs without gossip) -> the
-- quest's progress page (QUEST_PROGRESS) -> its reward page (QUEST_COMPLETE) -> usually the list
-- again, where the next one starts while the items last. If the game doesn't announce the list again,
-- the tool looks for it itself a moment later. Once the conversation is over only the player can
-- start a new one: talking to an NPC is not possible for addons.
local _, ns = ...
local M = ns.modules.rep
local T = ns.RepTurnIns

local RETRY = { 0.5, 1.5 } -- seconds after a reward to look for the NPC's list without an event
local step = 0 -- counts the pages opened, to notice that the game went on by itself
local completing -- questID this file moved on to its reward page

local function Active()
    return M.db.autoTurnIn and not IsShiftKeyDown()
end

-- The turn-in behind a quest if it can be done now, else nil.
local function Ready(questID)
    local entry = T.ByQuest(questID)
    return entry and M.TimesNow(entry) > 0 and entry or nil
end

local function PickFromGossip()
    if not (Active() and C_GossipInfo) then return end
    for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
        if Ready(quest.questID) then return C_GossipInfo.SelectActiveQuest(quest.questID) end
    end
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
        if Ready(quest.questID) then return C_GossipInfo.SelectAvailableQuest(quest.questID) end
    end
end

local function PickFromGreeting()
    if not Active() then return end
    for i = 1, GetNumActiveQuests() do
        if Ready(GetActiveQuestID(i)) then return SelectActiveQuest(i) end
    end
    for i = 1, GetNumAvailableQuests() do
        if Ready(select(5, GetAvailableQuestInfo(i))) then return SelectAvailableQuest(i) end
    end
end

-- Whether the open quest wants only the turn-in's own items: a safeguard against a wrong quest ID.
local function WantsOnly(entry)
    local count = GetNumQuestItems()
    if count == 0 or GetNumQuestCurrencies() > 0 or GetQuestMoneyToGet() > 0 then return false end
    for i = 1, count do
        local link = GetQuestItemLink("required", i)
        local itemID = link and tonumber(link:match("item:(%d+)"))
        if not itemID or not T.Has(entry, itemID) then return false end
    end
    return true
end

local function LookAgain()
    local before = step
    for _, delay in ipairs(RETRY) do
        ns.After(delay, function()
            if step ~= before or not M:IsEnabled() then return end
            PickFromGossip()
            if step == before then PickFromGreeting() end
        end)
    end
end

local function OnProgress()
    completing = nil
    if not Active() then return end
    local questID = GetQuestID()
    local entry = Ready(questID)
    if entry and IsQuestCompletable() and WantsOnly(entry) then
        completing = questID
        CompleteQuest()
    end
end

local function OnComplete()
    local mine = completing and completing == GetQuestID()
    completing = nil
    -- a choice of rewards, or money to pay: the player decides
    if not mine or not Active() or GetNumQuestChoices() > 1 or GetQuestMoneyToGet() > 0 then return end
    LookAgain()
    GetQuestReward(GetNumQuestChoices())
end

local function On(event, handler)
    M:RegisterEvent(event, function()
        step = step + 1
        handler()
    end)
end
On("GOSSIP_SHOW", PickFromGossip)
On("QUEST_GREETING", PickFromGreeting)
On("QUEST_PROGRESS", OnProgress)
On("QUEST_COMPLETE", OnComplete)
