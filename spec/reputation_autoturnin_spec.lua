local Wow = require("support.wow")

describe("Reputation Tracker: automatic turn-in", function()
    local FEATHER = 21377
    local NAFIEN = 8467

    -- An NPC with quests. npc: { available = { questIDs }, active = { questIDs }, greeting = true for
    -- an NPC without gossip, silent = true: no event after a reward, closes = true: the NPC's list is
    -- gone after a reward, needs = { [questID] = { { itemID, count }, ... } }, choices, money }.
    -- The game's part: selecting a quest opens its progress page, completing it the reward page,
    -- taking the reward removes the items and opens the NPC's list again.
    local function start(bags, npc, opts)
        opts = opts or {}
        local calls = {}
        local quest, game
        local function select(id)
            calls[#calls + 1] = "select " .. id
            quest = id
            game:fire("QUEST_PROGRESS")
        end
        local function list(ids)
            local out = {}
            for i, id in ipairs(ids or {}) do out[i] = { questID = id } end
            return out
        end
        local function completable()
            for _, need in ipairs(npc.needs[quest]) do
                if (bags[need[1]] or 0) < need[2] then return false end
            end
            return true
        end
        local f = { factionID = 576, name = "Timbermaw Hold", currentStanding = 3100, currentReactionThreshold = 3000,
            nextReactionThreshold = 9000, reaction = 5 }
        for k, v in pairs(opts.faction or {}) do f[k] = v end
        game = Wow.new({ savedVariables = { modules = { rep = { autoTurnIn = opts.on ~= false } } }, globals = {
            C_Reputation = {
                GetNumFactions = function() return 1 end,
                GetFactionDataByIndex = function() return f end,
                GetFactionDataByID = function(id) return id == f.factionID and f or nil end,
            },
            C_Item = { GetItemCount = function(id) return bags[id] or 0 end, GetItemNameByID = function() end },
            C_GossipInfo = {
                GetAvailableQuests = function() return list(npc.available) end,
                GetActiveQuests = function() return list(npc.active) end,
                SelectAvailableQuest = select,
                SelectActiveQuest = select,
            },
            GetNumAvailableQuests = function() return #(npc.available or {}) end,
            GetNumActiveQuests = function() return #(npc.active or {}) end,
            GetAvailableQuestInfo = function(i) return false, 0, true, false, npc.available[i] end,
            GetActiveQuestID = function(i) return npc.active[i] end,
            SelectAvailableQuest = function(i) select(npc.available[i]) end,
            SelectActiveQuest = function(i) select(npc.active[i]) end,
            GetQuestID = function() return quest end,
            GetNumQuestItems = function() return #npc.needs[quest] end,
            GetQuestItemLink = function(_, i) return "|cffffffff|Hitem:" .. npc.needs[quest][i][1] .. "::::|h[x]|h|r" end,
            GetNumQuestCurrencies = function() return 0 end,
            GetQuestMoneyToGet = function() return npc.money or 0 end,
            GetNumQuestChoices = function() return npc.choices or 0 end,
            IsQuestCompletable = completable,
            CompleteQuest = function()
                calls[#calls + 1] = "complete"
                game:fire("QUEST_COMPLETE")
            end,
            GetQuestReward = function(choice)
                calls[#calls + 1] = "reward " .. choice
                for _, need in ipairs(npc.needs[quest]) do bags[need[1]] = bags[need[1]] - need[2] end
                if npc.closes then npc.available = {} end
                if not npc.silent then game:fire(npc.greeting and "QUEST_GREETING" or "GOSSIP_SHOW") end
            end,
            IsShiftKeyDown = function() return opts.shift == true end,
        } })
        game:login()
        local function talk() game:fire(npc.greeting and "QUEST_GREETING" or "GOSSIP_SHOW") end
        local function open(id) quest = id game:fire("QUEST_PROGRESS") end
        return calls, talk, open, game
    end

    local needsFeathers = { [NAFIEN] = { { FEATHER, 5 } } }

    it("is off by default", function()
        local game = Wow.new()
        game:login()
        assert.is_false(game.ns.modules.rep.db.autoTurnIn)
    end)

    it("turns in as often as the items are enough", function()
        local bags = { [FEATHER] = 13 }
        local calls, talk = start(bags, { available = { 999, NAFIEN }, needs = needsFeathers })
        talk()
        assert.same({ "select 8467", "complete", "reward 0", "select 8467", "complete", "reward 0" }, calls)
        assert.equal(3, bags[FEATHER])
    end)

    it("goes on by itself when the game doesn't announce the NPC's list again", function()
        local bags = { [FEATHER] = 15 }
        local calls, talk, _, game = start(bags, { silent = true, available = { NAFIEN }, needs = needsFeathers })
        talk()
        assert.equal(10, bags[FEATHER])
        game:advance(10)
        assert.equal(0, bags[FEATHER])
        assert.equal(9, #calls)
    end)

    it("stops when the conversation is over, and goes on when the player talks again", function()
        local bags = { [FEATHER] = 10 }
        local npc = { silent = true, closes = true, available = { NAFIEN }, needs = needsFeathers }
        local _, talk, _, game = start(bags, npc)
        talk()
        game:advance(10)
        assert.equal(5, bags[FEATHER])
        npc.available = { NAFIEN }
        talk()
        assert.equal(0, bags[FEATHER])
    end)

    it("does the same with an NPC without gossip, also for a quest in the log", function()
        local calls, talk = start({ [FEATHER] = 5 }, { greeting = true, active = { NAFIEN }, needs = needsFeathers })
        talk()
        assert.same({ "select 8467", "complete", "reward 0" }, calls)
    end)

    it("does nothing while the option is off, Shift is held or the items aren't enough", function()
        for _, case in ipairs({ { 13, { on = false } }, { 13, { shift = true } }, { 4, {} } }) do
            local calls, talk, open = start({ [FEATHER] = case[1] }, { available = { NAFIEN }, needs = needsFeathers }, case[2])
            talk()
            open(NAFIEN)
            assert.same({}, calls)
        end
    end)

    it("leaves other quests alone, also when they want the same items", function()
        local calls, talk, open = start({ [FEATHER] = 13 }, { available = { 999 }, needs = { [999] = { { FEATHER, 5 } } } })
        talk()
        open(999)
        assert.same({}, calls)
    end)

    it("stops when the quest wants something else too, or money", function()
        local calls, _, open = start({ [FEATHER] = 13, [1] = 1 },
            { needs = { [NAFIEN] = { { FEATHER, 5 }, { 1, 1 } } } })
        open(NAFIEN)
        assert.same({}, calls)
        calls, _, open = start({ [FEATHER] = 13 }, { money = 100, needs = needsFeathers })
        open(NAFIEN)
        assert.same({}, calls)
    end)

    it("leaves a choice of rewards to the player", function()
        local calls, talk = start({ [FEATHER] = 5 }, { available = { NAFIEN }, choices = 2, needs = needsFeathers })
        talk()
        assert.same({ "select 8467", "complete" }, calls)
    end)

    it("does nothing at the end of the highest standing", function()
        local calls, talk = start({ [FEATHER] = 5 }, { available = { NAFIEN }, needs = needsFeathers },
            { faction = { currentStanding = 42000, currentReactionThreshold = 42000, nextReactionThreshold = 42000, reaction = 8 } })
        talk()
        assert.same({}, calls)
    end)

    it("never turns in crafting materials", function()
        local _, _, _, game = start({}, { needs = {} })
        for _, entry in ipairs(game.ns.RepTurnIns.LIST) do
            for _, id in ipairs({ 11370, 17012, 17010, 17011, 11382 }) do
                if entry.item == id then assert.is_nil(entry.quests) end
            end
        end
    end)
end)
