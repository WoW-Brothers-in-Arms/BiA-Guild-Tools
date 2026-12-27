local Wow = require("support.wow")

describe("Reputation Tracker", function()
    -- A game with factions: state.factions = { { factionID, name, reaction, currentStanding,
    -- currentReactionThreshold, nextReactionThreshold, hidden } } (hidden: under a collapsed header,
    -- so the reputation pane doesn't list it). state.filters collects chat filters.
    local function start(state, opts)
        opts = opts or {}
        state.filters = {}
        local function byID(id)
            for _, f in ipairs(state.factions) do if f.factionID == id then return f end end
        end
        local function visible()
            local out = {}
            for _, f in ipairs(state.factions) do if not f.hidden then out[#out + 1] = f end end
            return out
        end
        local globals = {
            C_Reputation = {
                GetNumFactions = function() return #visible() end,
                GetFactionDataByIndex = function(i) return visible()[i] end,
                GetFactionDataByID = function(id) return byID(id) end,
            },
            FACTION_STANDING_INCREASED = "Reputation with %s increased by %d.",
            FACTION_STANDING_INCREASED_BONUS = "Reputation with %s increased by %d. (+%.1f bonus)",
            FACTION_STANDING_DECREASED = "Reputation with %s decreased by %d.",
            FACTION_STANDING_INCREASED_GENERIC = "Reputation with %s increased.",
            FACTION_STANDING_LABEL4 = "Neutral",
            FACTION_STANDING_LABEL5 = "Friendly",
            FACTION_STANDING_LABEL6 = "Honored",
            FACTION_STANDING_LABEL8 = "Exalted",
            ChatFrame_AddMessageEventFilter = function(event, fn) state.filters[event] = fn end,
        }
        for k, v in pairs(opts.globals or {}) do globals[k] = v end
        local game = Wow.new({ globals = globals, savedVariables = opts.savedVariables })
        game:login()
        game:fire("PLAYER_ENTERING_WORLD")
        return game, game.ns.modules.rep
    end

    local function faction(id, name, standing, low, high, reaction)
        return { factionID = id, name = name, currentStanding = standing,
            currentReactionThreshold = low or 3000, nextReactionThreshold = high or 9000, reaction = reaction or 5 }
    end

    -- the game raises the standing and sends its events
    local function gain(game, f, amount, opts)
        opts = opts or {}
        f.currentStanding = f.currentStanding + amount
        if not opts.noChangedEvent then game:fire("FACTION_STANDING_CHANGED", f.factionID, f.currentStanding) end
        game:fire("CHAT_MSG_COMBAT_FACTION_CHANGE", opts.text or ("Reputation with %s increased by %d."):format(f.name, amount))
        game:fire("UPDATE_FACTION")
        game:advance(1)
    end

    describe("reading the game's messages", function()
        it("reads name and amount, also from the bonus message and losses", function()
            local _, M = start({ factions = {} })
            assert.same({ "Thorium Brotherhood", 25, 1 }, { M.ParseMessage("Reputation with Thorium Brotherhood increased by 25.") })
            assert.same({ "Timbermaw Hold", 30, 1 }, { M.ParseMessage("Reputation with Timbermaw Hold increased by 30. (+2.5 bonus)") })
            assert.same({ "Bloodsail Buccaneers", -25, -1 }, { M.ParseMessage("Reputation with Bloodsail Buccaneers decreased by 25.") })
            local name, amount = M.ParseMessage("Reputation with Argent Dawn increased.")
            assert.equal("Argent Dawn", name)
            assert.is_nil(amount)
        end)

        it("handles names with pattern characters and reordered (positional) formats", function()
            local _, M = start({ factions = {} }, { globals = {
                FACTION_STANDING_INCREASED = "Euer Ruf bei der Fraktion '%1$s' hat sich um %2$d verbessert.",
            } })
            assert.same({ "Zandalar (Stamm)", 10, 1 },
                { M.ParseMessage("Euer Ruf bei der Fraktion 'Zandalar (Stamm)' hat sich um 10 verbessert.") })
        end)

        it("ignores other and secret texts", function()
            local _, M = start({ factions = {} }, { globals = { issecretvalue = function(v) return v == "SECRET" end } })
            assert.is_nil(M.ParseMessage("You have learned a new spell."))
            assert.is_nil(M.ParseMessage("SECRET"))
            assert.is_nil(M.ParseMessage(nil))
        end)
    end)

    describe("a gain", function()
        it("prints one line: amount, place in the standing, how many more", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state)
            gain(game, thorium, 25)
            -- 4259 - 3000 = 1259 of 6000; 4741 left = 190 more gains of 25
            assert.equal("BiA Reputation Tracker: Thorium Brotherhood +25 ·  Friendly 1259/6000 (20 %) ·  190× more", game:chatText())
        end)

        it("is printed in the color of the game's reputation messages", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state, { globals = { ChatTypeInfo = { COMBAT_FACTION_CHANGE = { r = 0.5, g = 0.5, b = 1 } } } })
            gain(game, thorium, 25)
            assert.same({ 0.5, 0.5, 1 }, game.chatColors[1])
        end)

        it("is found by comparing even when the chat text is secret (in combat)", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state, { globals = { issecretvalue = function(v) return v == "SECRET" end } })
            gain(game, thorium, 25, { text = "SECRET" })
            assert.matches("Thorium Brotherhood +25", game:chatText(), 1, true)
            assert.is_false(state.filters.CHAT_MSG_COMBAT_FACTION_CHANGE(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "SECRET"))
        end)

        it("is found without FACTION_STANDING_CHANGED (only UPDATE_FACTION)", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state)
            gain(game, thorium, 25, { noChangedEvent = true })
            assert.matches("Thorium Brotherhood +25", game:chatText(), 1, true)
        end)

        it("uses the chat amount for a faction under a collapsed header", function()
            local timbermaw = faction(576, "Timbermaw Hold", 3100)
            timbermaw.hidden = true
            local state = { factions = { timbermaw } }
            local game = start(state)
            gain(game, timbermaw, 30)
            assert.matches("Timbermaw Hold +30 ·  Friendly 130/6000", game:chatText(), 1, true)
            gain(game, timbermaw, 30) -- now its standing is known: compared, not counted twice
            assert.equal(2, select(2, game:chatText():gsub("Timbermaw Hold %+30", "")))
        end)

        it("is printed once, though the game sends several events", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state)
            gain(game, thorium, 25)
            game:fire("UPDATE_FACTION")
            game:advance(1)
            assert.equal(1, #game.chat)
        end)

        it("shows a loss, without \"more\"", function()
            local bloodsail = faction(87, "Bloodsail Buccaneers", 4000)
            local state = { factions = { bloodsail } }
            local game = start(state)
            gain(game, bloodsail, -25, { text = "Reputation with Bloodsail Buccaneers decreased by 25." })

            assert.equal("BiA Reputation Tracker: Bloodsail Buccaneers -25 ·  Friendly 975/6000 (16 %)", game:chatText())
        end)

        it("names only the standing at Exalted", function()
            local f = faction(59, "Thorium Brotherhood", 41000, 42000, 42000, 8)
            local state = { factions = { f } }
            local game = start(state)
            gain(game, f, 25)
            assert.equal("BiA Reputation Tracker: Thorium Brotherhood +25 ·  Exalted", game:chatText())
        end)

        it("adds the rate per hour once enough time passed", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game, M = start(state)
            gain(game, thorium, 25)
            game:advance(59) -- 60 s after the first gain
            gain(game, thorium, 25)
            -- 25 gained in 60 s after the first gain = 1500/h
            assert.equal(1500, M.Rate(59))
            assert.matches("·  1500/h$", game:chatText())
        end)
    end)

    describe("the game's message", function()
        it("is hidden when the tool could read it, kept when that option is off", function()
            local state = { factions = {} }
            local _ = start(state)
            local filter = state.filters.CHAT_MSG_COMBAT_FACTION_CHANGE
            assert.is_true(filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with X increased by 5."))
            assert.is_false(filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "Something else"))

            local state2 = { factions = {} }
            start(state2, { savedVariables = { modules = { rep = { hideChat = false } } } })
            assert.is_false(state2.filters.CHAT_MSG_COMBAT_FACTION_CHANGE(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE",
                "Reputation with X increased by 5."))
        end)

        it("about a faction the tool can't look up still gives a short line", function()
            local state = { factions = {} }
            local game = start(state)
            game:fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Unknown Faction increased by 5.")
            game:advance(1)
            assert.equal("BiA Reputation Tracker: Unknown Faction +5", game:chatText())
        end)

        it("is kept while the tool is off", function()
            local state = { factions = {} }
            local game = start(state)
            game:slash("rep off")
            assert.is_false(state.filters.CHAT_MSG_COMBAT_FACTION_CHANGE(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE",
                "Reputation with X increased by 5."))
        end)
    end)

    describe("the window", function()
        local function window(game)
            for _, f in ipairs(game.frames) do
                if f.name == "BiAGuildToolsRepFrame" then return f end
            end
        end

        it("shows itself on the first gain and lists the latest factions first", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local timbermaw = faction(576, "Timbermaw Hold", 3100)
            local state = { factions = { thorium, timbermaw } }
            local game = start(state)
            assert.is_nil(window(game))
            gain(game, thorium, 25)
            local f = window(game)
            assert.is_true(f:IsShown())
            gain(game, timbermaw, 30)
            assert.equal("Timbermaw Hold", f.rows[1].Name:GetText())
            assert.equal("Friendly 130/6000", f.rows[1].BarText:GetText())
            assert.equal("Thorium Brotherhood", f.rows[2].Name:GetText())
            assert.equal("+25", f.rows[2].Info:GetText())
            assert.is_false(f.rows[3]:IsShown())
        end)

        it("shows rate and time to the next standing", function()
            local thorium = faction(59, "Thorium Brotherhood", 8000) -- 1000 to Honored
            local state = { factions = { thorium } }
            local game = start(state)
            gain(game, thorium, 25)
            game:advance(59)
            gain(game, thorium, 25) -- 1500/h; 950 left = 38 min
            assert.equal("+50 ·  1500/h ·  about 38 min to Honored", window(game).rows[1].Info:GetText())
        end)

        it("stays closed once the player closed it, until /bia rep", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state)
            gain(game, thorium, 25)
            local f = window(game)
            f:Hide()
            gain(game, thorium, 25)
            assert.is_false(f:IsShown())
            game:slash("rep")
            assert.is_true(f:IsShown())
        end)

        it("doesn't show itself when that option is off", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game = start(state, { savedVariables = { modules = { rep = { autoShow = false } } } })
            gain(game, thorium, 25)
            assert.is_nil(window(game))
        end)

        it("/bia rep reset starts a new session", function()
            local thorium = faction(59, "Thorium Brotherhood", 4234)
            local state = { factions = { thorium } }
            local game, M = start(state)
            gain(game, thorium, 25)
            game:advance(59)
            gain(game, thorium, 25)
            game:slash("rep reset")
            assert.is_nil(M.Rate(59))
            assert.is_true(window(game).Empty:IsShown())
            assert.matches("Session reset.", game:chatText(), 1, true)
        end)
    end)

    describe("the Titan Panel (LibDataBroker) launcher", function()
        local function withBroker(factions, bags)
            local objects = {}
            local ldb = { NewDataObject = function(_, name, obj) objects[name] = obj return obj end }
            local game = start({ factions = factions }, { globals = {
                LibStub = function(major, silent)
                    if major == "LibDataBroker-1.1" then return ldb end
                    assert(silent, "LibStub asked loudly for " .. major)
                end,
                C_Item = { GetItemCount = function(id) return bags and bags[id] or 0 end,
                    GetItemNameByID = function() return "Deadwood Headdress Feather" end },
            } })
            return game, objects.BiAGuildTools_Reputation
        end
        local function window(game)
            for _, f in ipairs(game.frames) do
                if f.name == "BiAGuildToolsRepFrame" then return f end
            end
        end

        it("opens and closes the window", function()
            local game, obj = withBroker({})
            assert.equal("launcher", obj.type)
            assert.equal("BiA Reputation", obj.label)
            obj.OnClick(nil, "LeftButton")
            assert.is_true(window(game):IsShown())
            obj.OnClick(nil, "LeftButton")
            assert.is_false(window(game):IsShown())
        end)

        it("resets the session from its right-click menu", function()
            local timbermaw = faction(576, "Timbermaw Hold", 3100)
            local game, obj = withBroker({ timbermaw })
            local buttons = {}
            game.env.MenuUtil = { CreateContextMenu = function(_, generate)
                generate(nil, { CreateTitle = function() end,
                    CreateButton = function(_, text, fn) buttons[text] = fn end })
            end }
            gain(game, timbermaw, 30)
            local f = window(game)
            assert.equal("+30", f.rows[1].Info:GetText())
            obj.OnClick({}, "RightButton")
            assert.is_true(f:IsShown()) -- the menu, not the window
            buttons["Reset session"]()
            assert.is_true(f.Empty:IsShown())
            assert.matches("Session reset.", game:chatText(), 1, true)
        end)

        it("doesn't open the window while the tool is off", function()
            local game, obj = withBroker({})
            game:slash("rep off")
            obj.OnClick(nil, "LeftButton")
            assert.is_nil(window(game))
            assert.matches("/bia rep on", game:chatText(), 1, true)
        end)

        it("lists what can be turned in in its tooltip", function()
            local _, obj = withBroker({ faction(576, "Timbermaw Hold", 3100) }, { [21377] = 13, [21383] = 1 })
            local lines = {}
            obj.OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end,
                AddDoubleLine = function(_, left, right) lines[#lines + 1] = left .. " | " .. right end })
            assert.equal(3, #lines)
            assert.equal("BiA Reputation", lines[1])
            assert.matches("Deadwood Headdress Feather 13/5 | |cff40ff40turn in 2× (+100)", lines[2], 1, true)
        end)
    end)

    describe("turn-in items", function()
        local FEATHER, BEADS = 21377, 21383
        local NAMES = { [FEATHER] = "Deadwood Headdress Feather", [BEADS] = "Winterfall Spirit Beads" }

        local function window(game)
            for _, f in ipairs(game.frames) do
                if f.name == "BiAGuildToolsRepFrame" then return f end
            end
        end

        -- bags: itemID -> count, changed by the test
        local function startWithBags(factions, bags, saved)
            local game, M = start({ factions = factions }, { savedVariables = saved, globals = {
                C_Item = {
                    GetItemCount = function(id, bank)
                        assert(not bank, "counts the bank")
                        return bags[id] or 0
                    end,
                    GetItemNameByID = function(id) return NAMES[id] end,
                    GetItemIconByID = function(id) return id + 1000000 end,
                },
            } })
            game:advance(5)
            return game, M
        end

        local function loot(game, bags, id, n)
            bags[id] = (bags[id] or 0) + n
            game:fire("BAG_UPDATE_DELAYED")
        end

        local function timbermaw() return faction(576, "Timbermaw Hold", 3100) end

        it("shows the faction and the count on the first item, without a signal", function()
            local bags = {}
            local game = startWithBags({ timbermaw() }, bags)
            loot(game, bags, FEATHER, 1)
            local row = window(game).rows[1]
            assert.equal("Timbermaw Hold", row.Name:GetText())
            assert.equal("Deadwood Headdress Feather", row.items[1].Name:GetText())
            assert.equal("1/5", row.items[1].Status:GetText())
            assert.equal(FEATHER + 1000000, row.items[1].Icon.texture)
            assert.equal("", game:chatText())
        end)

        it("signals once for each full turn-in", function()
            local bags = { [FEATHER] = 4 }
            local game = startWithBags({ timbermaw() }, bags)
            loot(game, bags, FEATHER, 1)
            assert.equal(1, #game.chat)
            assert.matches("Timbermaw Hold: Deadwood Headdress Feather 5/5", game:chatText(), 1, true)
            assert.matches("turn in 1× (+50)", game:chatText(), 1, true)
            loot(game, bags, FEATHER, 1)
            assert.equal(1, #game.chat)
            loot(game, bags, FEATHER, 7)
            assert.equal(2, #game.chat)
            assert.matches("2× (+100)", window(game).rows[1].items[1].Status:GetText(), 1, true)
        end)

        it("doesn't signal items from before, also when the bags load late", function()
            local bags = {}
            local game = start({ factions = { timbermaw() } }, { globals = { C_Item = {
                GetItemCount = function(id) return bags[id] or 0 end, GetItemNameByID = function() end } } })
            loot(game, bags, FEATHER, 10) -- the bags arrive right after login
            game:advance(5)
            game:fire("BAG_UPDATE_DELAYED")
            assert.equal("", game:chatText())
            assert.is_nil(window(game))
            game:slash("rep") -- but the window lists them
            assert.equal("Timbermaw Hold", window(game).rows[1].Name:GetText())
            assert.is_false(window(game).Empty:IsShown())
        end)

        it("is silent when items leave the bags and drops the line at zero", function()
            local bags = { [FEATHER] = 9, [BEADS] = 2 }
            local game = startWithBags({ timbermaw() }, bags)
            loot(game, bags, FEATHER, 1)
            loot(game, bags, FEATHER, -10)
            assert.equal(1, #game.chat)
            local row = window(game).rows[1]
            assert.equal("Winterfall Spirit Beads", row.items[1].Name:GetText())
            assert.is_false(row.items[2]:IsShown())
        end)

        it("hatches the reputation of full turn-ins in the bar, up to its end", function()
            local bags = { [FEATHER] = 13, [BEADS] = 3 }
            local f = timbermaw() -- 100/6000
            local game = startWithBags({ f }, bags)
            game:slash("rep")
            local pending = window(game).rows[1].Pending
            assert.is_true(pending:IsShown())
            assert.near(288 * 100 / 6000, pending.width, 0.01) -- two turn-ins of 50; the 3 beads aren't enough
            assert.near(288 * 100 / 6000, pending.points.TOPLEFT[4], 0.01) -- starts where the bar ends
            f.currentStanding = 8950 -- 50 left: the rest belongs to the next standing
            loot(game, bags, FEATHER, 1)
            assert.near(288 * 50 / 6000, pending.width, 0.01)
            loot(game, bags, FEATHER, -14)
            assert.is_false(pending:IsShown())
        end)

        it("shows the percentage without and with the items on hovering the bar", function()
            local bags = { [FEATHER] = 13 }
            local f = timbermaw() -- 100/6000
            local game = startWithBags({ f }, bags)
            local tip = { lines = {} }
            function tip.SetOwner() tip.lines = {} end
            function tip.SetText(_, text) tip.lines[1] = text end
            function tip.AddLine(_, text) table.insert(tip.lines, text) end
            function tip.AddDoubleLine(_, left, right) table.insert(tip.lines, left .. " " .. right) end
            function tip.Show() end
            function tip.Hide() end
            game.env.GameTooltip = tip
            game:slash("rep")
            local bar = window(game).rows[1].Bar
            bar.scripts.OnEnter(bar)
            assert.same({ "Timbermaw Hold", "Friendly 1.6 %", "With items (+100) 3.3 %" }, tip.lines)

            f.currentStanding = 8950 -- the items reach the next standing
            bar.scripts.OnEnter(bar)
            assert.same({ "Timbermaw Hold", "Friendly 99.1 %", "With items (+100) 100 %", "Enough for Honored" }, tip.lines)

            bags[FEATHER] = 4 -- nothing to turn in
            bar.scripts.OnEnter(bar)
            assert.same({ "Timbermaw Hold", "Friendly 99.1 %" }, tip.lines)

            f.currentStanding, f.currentReactionThreshold, f.nextReactionThreshold, f.reaction = 42000, 42000, 42000, 8
            bar.scripts.OnEnter(bar)
            assert.same({ "Timbermaw Hold", "Exalted" }, tip.lines)
        end)

        it("puts a check mark on the bar once the items reach the next standing", function()
            local bags = { [FEATHER] = 10 } -- +100
            local f = faction(576, "Timbermaw Hold", 8899) -- 101 to Honored
            local game = startWithBags({ f }, bags)
            game:slash("rep")
            local check = window(game).rows[1].Check
            assert.is_false(check:IsShown())
            f.currentStanding = 8900
            game:fire("BAG_UPDATE_DELAYED")
            assert.is_true(check:IsShown())
            loot(game, bags, FEATHER, -5)
            assert.is_false(check:IsShown())
        end)

        it("counts coins as sets of three", function()
            local bags = { [19698] = 6, [19699] = 1 }
            local game = startWithBags({ faction(270, "Zandalar Tribe", 3100) }, bags)
            game:slash("rep")
            assert.equal("2/3", window(game).rows[1].items[1].Status:GetText())
            assert.equal(19698 + 1000000, window(game).rows[1].items[1].Icon.texture) -- the first coin
            loot(game, bags, 19700, 2)
            assert.matches("3/3 ·  turn in 1× (+25)", game:chatText(), 1, true)
        end)

        it("shows the item's tooltip on hover, for a set each coin with its count", function()
            local bags = { [FEATHER] = 2, [19698] = 6, [19699] = 1 }
            local game = startWithBags({ timbermaw(), faction(270, "Zandalar Tribe", 3100) }, bags)
            local tip = { lines = {} }
            function tip.SetOwner() tip.lines = {} end
            function tip.SetItemByID(_, id) tip.item = id end
            function tip.SetText(_, text) tip.lines[1] = text end
            function tip.AddDoubleLine(_, left, right) table.insert(tip.lines, left .. " " .. right) end
            function tip.Show() tip.shown = true end
            function tip.Hide() tip.shown = false end
            game.env.GameTooltip = tip
            NAMES[19698], NAMES[19699], NAMES[19700] = "Zulian Coin", "Razzashi Coin", "Hakkari Coin"
            game:slash("rep")
            local feather, coins = window(game).rows[1].items[1], window(game).rows[2].items[1]
            feather.scripts.OnEnter(feather)
            assert.equal(FEATHER, tip.item)
            assert.is_true(tip.shown)
            feather.scripts.OnLeave(feather)
            assert.is_false(tip.shown)
            coins.scripts.OnEnter(coins)
            assert.same({ "Coins: Zulian, Razzashi, Hakkari", "Zulian Coin 6", "Razzashi Coin 1", "Hakkari Coin 0" }, tip.lines)
        end)

        it("keeps to the standings a turn-in is open for", function()
            local thorium = faction(59, "Thorium Brotherhood", 1000, 0, 3000, 4)
            local bags = {}
            local game = startWithBags({ thorium }, bags)
            loot(game, bags, 18945, 4) -- Dark Iron Residue: from Friendly
            assert.equal("", game:chatText())
            assert.equal("4/4", window(game).rows[1].items[1].Status:GetText())
            thorium.reaction = 6 -- Honored: no longer taken
            loot(game, bags, 18945, 4)
            assert.equal("", game:chatText())
            assert.is_false(window(game).rows[1].items[1]:IsShown())
        end)

        it("is silent at the end of the highest standing", function()
            local bags = {}
            local game = startWithBags({ faction(576, "Timbermaw Hold", 42000, 42000, 42000, 8) }, bags)
            loot(game, bags, FEATHER, 5)
            assert.equal("", game:chatText())
            assert.is_nil(window(game))
        end)

        it("prints nothing when that option is off, but still shows the window", function()
            local bags = {}
            local game = startWithBags({ timbermaw() }, bags, { modules = { rep = { turnInChat = false } } })
            loot(game, bags, FEATHER, 5)
            assert.equal("", game:chatText())
            assert.is_true(window(game):IsShown())
        end)

        it("doesn't signal what was looted while the tool was off", function()
            local bags = {}
            local game = startWithBags({ timbermaw() }, bags)
            game:slash("rep off")
            loot(game, bags, FEATHER, 5)
            game:slash("rep on")
            local before = #game.chat
            game:fire("BAG_UPDATE_DELAYED")
            assert.equal(before, #game.chat)
        end)
    end)
end)
