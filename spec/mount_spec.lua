local Wow = require("support.wow")

describe("Riding Gear", function()
    -- Items: { id, link }. 11122 is Carrot on a Stick.
    local CARROT = { id = 11122, link = "[Carrot on a Stick]" }
    local TRINKET_A = { id = 200, link = "[Trinket A]" }
    local TRINKET_B = { id = 201, link = "[Trinket B]" }
    local GLOVES = { id = 300, link = "[Riding Gloves]" }
    local OLD_GLOVES = { id = 301, link = "[Old Gloves]" }
    local ITEMS = { CARROT, TRINKET_A, TRINKET_B, GLOVES, OLD_GLOVES }
    local UPPER, LOWER, HANDS = 13, 14, 10

    -- A game where state.equipped = { [slot] = item }, state.bags = { [bag] = { [slot] = item } },
    -- state.mounted / combat / casting / dead / taxi say what the player is doing, and
    -- state.sets = { [name] = { id, items = { [slot] = itemID }, ignored = { [slot] = true } } }.
    -- Like the game, equipment changes are refused in combat except for weapons.
    local function start(state, opts)
        opts = opts or {}
        state.bags = state.bags or {}
        state.equipped = state.equipped or {}
        state.calls = {}
        local game
        local byKey = {}
        for _, item in ipairs(ITEMS) do byKey[item.id], byKey[item.link] = item, item end

        local function takeFromBags(item)
            for _, slots in pairs(state.bags) do
                for slot, it in pairs(slots) do
                    if it == item then slots[slot] = nil return true end
                end
            end
        end
        local function putInBags(item)
            state.bags[0] = state.bags[0] or {}
            for slot = 1, 16 do
                if not state.bags[0][slot] then state.bags[0][slot] = item return end
            end
        end
        local function equip(item, slot)
            if state.combat or state.casting or state.refuse then return end
            if not item or not takeFromBags(item) then return end
            local old = state.equipped[slot]
            state.equipped[slot] = item
            if old then putInBags(old) end
            game:fire("PLAYER_EQUIPMENT_CHANGED", slot, false)
        end
        local function setByID(id)
            for _, set in pairs(state.sets or {}) do
                if set.id == id then return set end
            end
        end

        local globals = {
            NUM_BAG_SLOTS = 4,
            C_Container = {
                GetContainerNumSlots = function(bag) return state.bags[bag] and 16 or 0 end,
                GetContainerItemInfo = function(bag, slot)
                    local item = state.bags[bag] and state.bags[bag][slot]
                    if item then return { itemID = item.id, hyperlink = item.link } end
                end,
            },
            C_Item = {
                EquipItemByName = function(key, slot)
                    table.insert(state.calls, { key, slot })
                    equip(byKey[key], slot)
                end,
            },
            C_EquipmentSet = {
                GetEquipmentSetID = function(name) return state.sets and state.sets[name] and state.sets[name].id end,
                GetEquipmentSetIDs = function()
                    local ids = {}
                    for _, set in pairs(state.sets or {}) do ids[#ids + 1] = set.id end
                    table.sort(ids)
                    return ids
                end,
                GetEquipmentSetInfo = function(id)
                    for name, set in pairs(state.sets or {}) do
                        if set.id == id then return name end
                    end
                end,
                GetItemIDs = function(id)
                    local set = setByID(id)
                    local ids = {}
                    for slot = 1, 19 do ids[slot] = set.items[slot] or 0 end
                    return ids
                end,
                GetIgnoredSlots = function(id)
                    local set = setByID(id)
                    local ignored = {}
                    for slot = 1, 19 do ignored[slot] = set.ignored and set.ignored[slot] or false end
                    return ignored
                end,
                UseEquipmentSet = function(id)
                    table.insert(state.calls, { "set", id })
                    local set = setByID(id)
                    for slot, itemID in pairs(set.items) do
                        if not (set.ignored and set.ignored[slot]) then equip(byKey[itemID], slot) end
                    end
                    return true
                end,
            },
            GetInventoryItemID = function(_, slot) return state.equipped[slot] and state.equipped[slot].id end,
            GetInventoryItemLink = function(_, slot) return state.equipped[slot] and state.equipped[slot].link end,
            IsMounted = function() return state.mounted == true end,
            UnitOnTaxi = function() return state.taxi == true end,
            UnitAffectingCombat = function() return state.combat == true end,
            UnitIsDeadOrGhost = function() return state.dead == true end,
            UnitCastingInfo = function() if state.casting then return "Something" end end,
            UnitChannelInfo = function() end,
        }
        game = Wow.new({ globals = globals, savedVariables = opts.savedVariables or {
            enabled = { mount = true },
        } })
        game:login()
        return game, game.ns.modules.mount
    end

    local function mount(game, state)
        state.mounted = true
        game:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    end
    local function dismount(game, state)
        state.mounted = false
        game:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    end

    it("is off by default", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state, { savedVariables = {} })
        mount(game, state)
        assert.equal(0, #state.calls)
    end)

    it("puts on the carrot when mounting and the trinket from before when dismounting", function()
        local state = { equipped = { [UPPER] = TRINKET_A, [LOWER] = TRINKET_B }, bags = { [1] = { [4] = CARROT } } }
        local game = start(state)
        mount(game, state)
        assert.equal(CARROT, state.equipped[UPPER])
        assert.equal(TRINKET_B, state.equipped[LOWER])

        dismount(game, state)
        assert.equal(TRINKET_A, state.equipped[UPPER])
        assert.equal(TRINKET_B, state.equipped[LOWER])
    end)

    it("uses the lower trinket slot when that option is on", function()
        local state = { equipped = { [UPPER] = TRINKET_A, [LOWER] = TRINKET_B }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state, { savedVariables = { enabled = { mount = true }, modules = { mount = { lowerSlot = true } } } })
        mount(game, state)
        assert.equal(TRINKET_A, state.equipped[UPPER])
        assert.equal(CARROT, state.equipped[LOWER])
        dismount(game, state)
        assert.equal(TRINKET_B, state.equipped[LOWER])
    end)

    it("also notices mounting through the mount aura", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        state.mounted = true
        game:fire("UNIT_AURA", "target")
        assert.equal(TRINKET_A, state.equipped[UPPER])
        game:fire("UNIT_AURA", "player")
        assert.equal(CARROT, state.equipped[UPPER])
    end)

    it("does nothing while the carrot is already on", function()
        local state = { equipped = { [UPPER] = TRINKET_A, [LOWER] = CARROT }, bags = {} }
        local game, M = start(state)
        mount(game, state)
        dismount(game, state)
        assert.equal(0, #state.calls)
        assert.is_nil(M.db.saved)
    end)

    it("says once per ride when there is no carrot in the bags", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = {} }
        local game = start(state)
        mount(game, state)
        game:fire("UNIT_AURA", "player")
        game:fire("UNIT_AURA", "player")
        local _, count = game:chatText():gsub("No Carrot on a Stick", "")
        assert.equal(1, count)
        assert.equal(0, #state.calls)
    end)

    it("leaves the carrot on when the trinket slot was empty before", function()
        local state = { equipped = {}, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        mount(game, state)
        assert.equal(CARROT, state.equipped[UPPER])
        dismount(game, state)
        assert.equal(CARROT, state.equipped[UPPER])
    end)

    it("doesn't switch back when the player put on another trinket while riding", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT, [2] = TRINKET_B } } }
        local game, M = start(state)
        mount(game, state)
        game.env.C_Item.EquipItemByName(TRINKET_B.link, UPPER)
        dismount(game, state)
        assert.equal(TRINKET_B, state.equipped[UPPER])
        assert.is_nil(M.db.saved)
    end)

    it("remembers what to switch back to across a /reload", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        mount(game, state)

        local game2 = start(state, { savedVariables = game:DB() })
        dismount(game2, state)
        assert.equal(TRINKET_A, state.equipped[UPPER])
    end)

    it("switches back after login when the player logged out mounted and came back on foot", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        mount(game, state)
        state.mounted = false
        start(state, { savedVariables = game:DB() })
        assert.equal(TRINKET_A, state.equipped[UPPER])
    end)

    describe("in combat", function()
        it("switches back once combat ends", function()
            local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
            local game = start(state)
            mount(game, state)
            state.combat = true
            dismount(game, state)
            assert.equal(CARROT, state.equipped[UPPER])
            assert.matches("after combat", game:chatText(), 1, true)

            state.combat = false
            game:fire("PLAYER_REGEN_ENABLED")
            assert.equal(TRINKET_A, state.equipped[UPPER])
        end)

        it("puts the carrot on after combat when the player is still mounted then", function()
            local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
            local game = start(state)
            state.combat = true
            mount(game, state)
            assert.equal(TRINKET_A, state.equipped[UPPER])
            state.combat = false
            game:fire("PLAYER_REGEN_ENABLED")
            assert.equal(CARROT, state.equipped[UPPER])
        end)

        it("doesn't put the carrot on after combat when the player is no longer mounted", function()
            local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
            local game = start(state)
            state.combat = true
            mount(game, state)
            dismount(game, state)
            state.combat = false
            game:fire("PLAYER_REGEN_ENABLED")
            assert.equal(TRINKET_A, state.equipped[UPPER])
            assert.equal(0, #state.calls)
        end)
    end)

    it("waits while casting and tries again when the cast ends", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        mount(game, state)
        state.casting = true
        dismount(game, state)
        assert.equal(CARROT, state.equipped[UPPER])
        state.casting = false
        game:fire("UNIT_SPELLCAST_STOP", "player", "Cast-1", 133)
        game:advance(1)
        assert.equal(TRINKET_A, state.equipped[UPPER])
    end)

    it("tries again a few times when the game refuses, then gives up and says so", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game, M = start(state)
        mount(game, state)
        state.refuse = true
        dismount(game, state)
        game:advance(1)
        assert.is_not_nil(M.db.saved)
        state.refuse = false
        game:advance(1)
        assert.equal(TRINKET_A, state.equipped[UPPER])

        -- refused for good
        mount(game, state)
        state.refuse = true
        dismount(game, state)
        for _ = 1, 10 do game:advance(1) end
        assert.is_nil(M.db.saved)
        assert.matches("Could not put [Trinket A] back on", game:chatText(), 1, true)
    end)

    it("does nothing on a flight path", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        state.taxi = true
        mount(game, state)
        assert.equal(0, #state.calls)
    end)

    it("waits while dead", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game = start(state)
        mount(game, state)
        state.dead = true
        dismount(game, state)
        assert.equal(CARROT, state.equipped[UPPER])
        state.dead = false
        game:fire("PLAYER_UNGHOST")
        assert.equal(TRINKET_A, state.equipped[UPPER])
    end)

    it("says where the trinket went when it is no longer in the bags", function()
        local state = { equipped = { [UPPER] = TRINKET_A }, bags = { [0] = { [1] = CARROT } } }
        local game, M = start(state)
        mount(game, state)
        state.bags[0] = {} -- e.g. put in the bank
        dismount(game, state)
        assert.matches("[Trinket A] is not in your bags", game:chatText(), 1, true)
        assert.is_nil(M.db.saved)
    end)

    describe("with an equipment set", function()
        local function setState()
            return {
                equipped = { [UPPER] = TRINKET_A, [LOWER] = TRINKET_B, [HANDS] = OLD_GLOVES },
                bags = { [0] = { [1] = CARROT, [2] = GLOVES } },
                sets = { Riding = { id = 3, items = { [UPPER] = CARROT.id, [LOWER] = TRINKET_B.id, [HANDS] = GLOVES.id, [1] = 999 },
                    ignored = { [1] = true } } },
            }
        end

        it("puts on the set when mounting and exactly the replaced items when dismounting", function()
            local state = setState()
            local game = start(state)
            game:slash("mount set Riding")
            mount(game, state)
            assert.same({ "set", 3 }, state.calls[1])
            assert.equal(CARROT, state.equipped[UPPER])
            assert.equal(GLOVES, state.equipped[HANDS])

            dismount(game, state)
            assert.equal(TRINKET_A, state.equipped[UPPER])
            assert.equal(TRINKET_B, state.equipped[LOWER])
            assert.equal(OLD_GLOVES, state.equipped[HANDS])
        end)

        it("does nothing when the set is already on", function()
            local state = setState()
            state.equipped = { [UPPER] = CARROT, [LOWER] = TRINKET_B, [HANDS] = GLOVES }
            state.bags = {}
            local game = start(state)
            game:slash("mount set Riding")
            mount(game, state)
            dismount(game, state)
            assert.equal(0, #state.calls)
        end)

        it("says so when the set is gone and falls back to the carrot", function()
            local state = setState()
            local game, M = start(state)
            game:slash("mount set Riding")
            state.sets = nil
            mount(game, state)
            assert.matches("Equipment set \"Riding\" not found", game:chatText(), 1, true)
            assert.equal(CARROT, state.equipped[UPPER])
            assert.equal("Riding", M.db.set)
        end)

        it("is chosen and cleared by chat command, which also checks that the set exists", function()
            local state = setState()
            local game, M = start(state)
            game:slash("mount set Nope")
            assert.is_nil(M.db.set)
            assert.matches("\"Nope\" not found", game:chatText(), 1, true)
            assert.matches("Riding", game:chatText(), 1, true) -- lists the sets there are
            game:slash("mount set Riding")
            assert.equal("Riding", M.db.set)
            game:slash("mount set off")
            assert.is_nil(M.db.set)
        end)
    end)
end)
