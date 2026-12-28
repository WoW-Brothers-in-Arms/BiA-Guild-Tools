local Wow = require("support.wow")

describe("Core", function()
    describe("ShortName", function()
        local ns = Wow.new().ns

        it("drops the realm, whether written with a dash or (Forever) a space", function()
            assert.equal("tester", ns.ShortName("Tester-Realm"))
            assert.equal("tester", ns.ShortName("Tester Realm"))
            assert.equal("tester", ns.ShortName("Tester"))
        end)

        it("returns nil for anything that is not a name", function()
            assert.is_nil(ns.ShortName(nil))
            assert.is_nil(ns.ShortName(42))
        end)
    end)

    it("colours a member's name by class, and grey while offline", function()
        local ns = Wow.new({ globals = { RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" } } } }).ns
        assert.equal("|cff3fc7ebAnna|r", ns.MemberName({ name = "Anna-Realm", classFile = "MAGE", online = true }))
        assert.equal("|cff9a9186Anna|r", ns.MemberName({ name = "Anna-Realm", classFile = "MAGE", online = false }))
    end)

    it("builds the player's full name with realm", function()
        assert.equal("Tester-Realm", Wow.new().ns.PlayerFullName())
    end)

    it("reads the version from the TOC", function()
        local toc = io.open("BiAGuildTools/BiAGuildTools.toc"):read("*a")
        assert.equal(toc:match("## Version: *([^\r\n]+)"), Wow.new().ns.Version)
    end)

    it("loads without errors and starts every module that is on by default at login", function()
        local game = Wow.new()
        game:login()
        assert.same({}, game.errors)
        for _, m in ipairs(game.ns.moduleOrder) do
            assert.equal(m:IsEnabledByDefault(), m.started == true, m.key)
        end
    end)

    it("starts the modules that are off by default once the player turns them on", function()
        local enabled = {}
        for _, m in ipairs(Wow.new().ns.moduleOrder) do enabled[m.key] = true end
        local game = Wow.new({ savedVariables = { enabled = enabled } })
        game:login()
        assert.same({}, game.errors)
        for _, m in ipairs(game.ns.moduleOrder) do
            assert.is_true(m.started, m.key .. " did not start")
        end
    end)

    describe("/bia", function()
        it("lists every tool", function()
            local game = Wow.new()
            game:login()
            game:slash("")
            for _, m in ipairs(game.ns.moduleOrder) do
                assert.matches(m.title, game:chatText(), 1, true)
            end
        end)

        it("names an unknown tool", function()
            local game = Wow.new()
            game:login()
            game:slash("nope")
            assert.matches("Unknown tool: nope", game:chatText(), 1, true)
        end)

        it("turns a tool off and on and saves the choice", function()
            local game = Wow.new()
            game:login()
            game:slash("prof off")
            assert.is_false(game:DB().enabled.professions)
            assert.is_false(game.ns.modules.professions:IsEnabled())

            game:slash("prof status")
            assert.matches("is off", game:chatText(), 1, true)

            game:slash("prof on")
            assert.is_true(game:DB().enabled.professions)
        end)

        it("shows the help of a tool", function()
            local game = Wow.new()
            game:login()
            game:slash("prof help")
            assert.matches("/bia prof sync", game:chatText(), 1, true)
            assert.matches("/bia prof on | off", game:chatText(), 1, true)
        end)
    end)

    it("prints debug lines only while debug is on, filling in the values", function()
        local game = Wow.new()
        game:login()
        local m = game.ns.modules.version
        m:Debug("from %s: %s", "Other", "R|1")
        assert.same({}, game.chat)
        game:slash("version debug")
        m:Debug("from %s: %s", "Other", "R|1")
        m:Debug("100% plain")
        local text = game:chatText()
        assert.matches("%[debug%]: from Other: R||1", text)
        assert.matches("100%% plain", text, 1)
    end)

    it("keeps an error in one tool's event handler away from the other tools", function()
        local game = Wow.new()
        local ran = false
        game.ns.modules.bank:RegisterEvent("SOME_EVENT", function() error("boom") end)
        game.ns.modules.bags:RegisterEvent("SOME_EVENT", function() ran = true end)
        game:login()
        game:fire("SOME_EVENT")
        assert.is_true(ran)
        assert.equal(1, #game.errors)
        assert.matches("boom", game.errors[1])
    end)

    describe("guild roster", function()
        local function Members(list)
            return {
                GetNumGuildMembers = function() return #list end,
                GetGuildRosterInfo = function(i)
                    return list[i][1], "Member", 2, 60, "Mage", "Zone", "", "", true, 0, "MAGE", 0, 0, false, false, 0, list[i][2]
                end,
            }
        end

        it("finds a member's GUID by name, with the realm when the name alone is not unique", function()
            local ns = Wow.new({ globals = Members({ { "Other-Realm", "Player-1-0000BBBB" },
                { "Twin-Realm", "Player-1-0000CCCC" }, { "Twin-Elsewhere", "Player-2-0000DDDD" } }) }).ns
            assert.equal("Player-1-0000BBBB", ns.RosterGuidByName("Other Realm"))
            assert.equal("Player-1-0000BBBB", ns.RosterGuidByName("other"))
            assert.equal("Player-2-0000DDDD", ns.RosterGuidByName("Twin-Elsewhere"))
            assert.is_nil(ns.RosterGuidByName("Nobody-Realm"))
        end)

        it("reads the roster again after the game reported a change, also with every tool off", function()
            local list = { { "Other-Realm", "Player-1-0000BBBB" } }
            local game = Wow.new({ globals = Members(list) })
            game:login()
            for _, m in ipairs(game.ns.moduleOrder) do m:SetEnabled(false) end
            assert.equal(game.ns.Roster(), game.ns.Roster()) -- cached
            list[2] = { "New-Realm", "Player-1-0000EEEE" }
            assert.is_nil(game.ns.Roster()["Player-1-0000EEEE"])
            game:fire("GUILD_ROSTER_UPDATE")
            assert.equal("New-Realm", game.ns.Roster()["Player-1-0000EEEE"].name)
        end)
    end)

    it("tells a tool's listeners when it is switched on or off", function()
        local game = Wow.new()
        local seen = {}
        game.ns.modules.bags:OnToggled(function(on) seen[#seen + 1] = on end)
        game:login()
        game:slash("bags off")
        game:slash("bags on")
        assert.same({ false, true }, seen)
    end)

    it("offers /bia <tool> debug for tools that send addon messages", function()
        local game = Wow.new()
        game:login()
        game:slash("alts debug")
        assert.is_true(game:DB().modules.alts.debug)
        game:slash("alts debug")
        assert.is_false(game:DB().modules.alts.debug)
        game:slash("prof help")
        assert.matches("/bia prof debug", game:chatText(), 1, true)

        game.chat = {}
        game:slash("bank help")
        assert.is_nil(game:chatText():find("debug", 1, true))
        game:slash("bank debug")
        assert.is_nil(game:DB().modules.bank.debug)
    end)

    describe("windows", function()
        local function windowGame()
            local painted = {} -- the last list's row painter and rows, to run the painting code too
            local game = Wow.new({ savedVariables = { modules = { recipes = { members = { ["Player-1-0000BBBB"] = {
                name = "Other-Realm", t = 1, h = "1", seen = 1700000000, profs = { [165] = { [2552] = { 3760 } } } } } } } },
            globals = {
                GetNumGuildMembers = function() return 1 end,
                GetGuildRosterInfo = function()
                    return "Other-Realm", "Member", 2, 60, "Mage", "Zone", "", "", true, 0, "MAGE", 0, 0, false, false, 0,
                        "Player-1-0000BBBB"
                end,
                GetGuildInfo = function() return "BiA", "Member", 1, nil end,
                CreateScrollBoxListLinearView = function()
                    return { SetElementExtent = function() end,
                        SetElementInitializer = function(_, _, init) painted.init = init end }
                end,
                ScrollUtil = { InitScrollBoxListWithScrollBar = function() end },
                ScrollBoxConstants = {},
                CreateDataProvider = function(rows)
                    painted.rows = rows
                    return rows
                end,
            } })
            game:login()
            game.painted = painted
            return game
        end
        local function frame(game, name)
            for _, f in ipairs(game.frames) do
                if f.name == name then return f end
            end
        end

        it("Addon Versions and Guild Recipes have a button that syncs right away", function()
            local game = windowGame()
            game:advance(30) -- the status after login is out
            for tool, name in pairs({ version = "BiAGuildToolsVersionFrame", recipes = "BiAGuildToolsRecipesFrame" }) do
                game:slash(tool)
                local button = frame(game, name).Header.Sync
                local before = #game:sentWith("BiaSync")
                button.scripts.OnClick(button)
                local sent = game:sentWith("BiaSync")
                assert.equal(before + 1, #sent, tool)
                assert.matches("^S|2|1|", sent[#sent], nil, tool) -- your status, asking for everyone's
                assert.is_false(button:IsEnabled())
                game:advance(16)
                assert.is_true(button:IsEnabled())
                game:slash(tool) -- closes it again
            end
            assert.same({}, game.errors)
        end)

        it("open with /bia alts, /bia version and /bia recipes, close with Esc and remember where they were dragged", function()
            local game = windowGame()
            -- The roster's one member has no data: open that section, so its rows are painted.
            game:DB().modules.alts.expanded = { nodata = true }
            game:DB().modules.version.expanded = { none = true }
            for tool, name in pairs({ alts = "BiAGuildToolsAltsFrame", version = "BiAGuildToolsVersionFrame",
                recipes = "BiAGuildToolsRecipesFrame" }) do
                game:slash(tool)
                local f = frame(game, name)
                assert.is_true(f:IsShown())
                f.scripts.OnShow(f)
                assert.is_true(#game.painted.rows > 0)
                for _, row in ipairs(game.painted.rows) do game.painted.init(game.env.CreateFrame("Button"), row) end
                function f:GetPoint() return "TOPLEFT", nil, "TOPLEFT", 12, -34 end
                f.scripts.OnDragStop(f)
                assert.same({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 12, y = -34 }, game:DB().modules[tool].window)
                game:slash(tool)
                assert.is_false(f:IsShown())
            end
            assert.same({}, game.errors)
            local esc = table.concat(game.env.UISpecialFrames, " ")
            assert.matches("BiAGuildToolsAltsFrame", esc)
            assert.matches("BiAGuildToolsVersionFrame", esc)
            assert.matches("BiAGuildToolsRecipesFrame", esc)
        end)
    end)

    describe("saved data from older versions", function()
        it("converts the 1.1.0 'disabled' list into 'enabled'", function()
            local game = Wow.new({ savedVariables = { modules = {}, disabled = { version = true, bank = false } } })
            game:login()
            assert.is_nil(game:DB().disabled)
            assert.is_false(game:DB().enabled.version)
            assert.is_nil(game:DB().enabled.bank)
            assert.is_false(game.ns.modules.version:IsEnabled())
        end)

        it("moves data stored under a module's former key", function()
            local old = { members = { ["Player-1-X"] = { name = "Old-Realm", profs = {}, t = 1700000000 } } }
            local game = Wow.new({ savedVariables = { modules = { berufe = old }, enabled = { berufe = false } } })
            game:login()
            local db = game:DB()
            assert.is_nil(db.modules.berufe)
            assert.equal("Old-Realm", db.modules.professions.members["Player-1-X"].name)
            assert.is_false(db.enabled.professions)
        end)

        it("fills in defaults missing inside a saved table", function()
            local game = Wow.new({ savedVariables = { modules = { alts = { own = { chars = { x = "BiA-Realm" } } } } } })
            game:login()
            local own = game:DB().modules.alts.own
            assert.same({ x = "BiA-Realm" }, own.chars)
            assert.same({}, own.guilds)
        end)

        it("fills in module defaults without overwriting saved settings", function()
            local game = Wow.new({ savedVariables = { modules = { professions = { column = false } } } })
            game:login()
            local db = game:DB().modules.professions
            assert.is_false(db.column)
            assert.is_true(db.showInTooltip)
        end)
    end)

    describe("locales", function()
        it("shows German texts on a German client", function()
            local game = Wow.new({ locale = "deDE" })
            game:login()
            game:slash("nope")
            assert.matches("Unbekanntes Tool: nope", game:chatText(), 1, true)
        end)

        it("has an English text for every German one", function()
            local en = Wow.new({ locale = "enUS" }).ns.L
            local de = Wow.new({ locale = "deDE" }).ns.L
            for key in pairs(de) do
                assert.is_not_nil(rawget(en, key), "missing in enUS.lua: " .. key)
            end
        end)
    end)
    describe("settings page", function()
        -- Logs in and opens the settings page; returns the game and the page's parts.
        local function open()
            local panel
            local game = Wow.new({ globals = { Settings = {
                RegisterCanvasLayoutCategory = function(p) panel = p return { GetID = function() return 1 end } end,
                RegisterAddOnCategory = function() end,
            } } })
            game:login()
            assert.is_not_nil(panel)
            panel.scripts.OnShow(panel) -- opening the page doesn't fail before it is laid out
            assert.same({}, game.errors)
            return game, game.ns.settingsPage, panel
        end

        local function keys(tab)
            local out = {}
            for i, m in ipairs(tab.tools) do out[i] = m.key end
            return out
        end

        it("puts the tools into a scroll frame, so a long list can scroll", function()
            local _, page = open()
            assert.equal("UIPanelScrollFrameTemplate", page.scroll.template)
        end)

        it("groups the tools in three tabs", function()
            local _, page = open()
            assert.equal(3, #page.tabs)
            assert.same({ "professions", "recipes", "alts", "version" }, keys(page.tabs[1]))
            assert.same({ "bank", "bags", "tooltip", "fishing", "mount" }, keys(page.tabs[2]))
            assert.same({ "markers", "target", "rep" }, keys(page.tabs[3]))
        end)

        it("shows every tool exactly once", function()
            local game, page = open()
            local count = 0
            for _, m in ipairs(game.ns.moduleOrder) do
                local found = 0
                for _, tab in ipairs(page.tabs) do
                    for _, tool in ipairs(tab.tools) do if tool == m then found = found + 1 end end
                end
                assert.equal(1, found, m.key)
                count = count + 1
            end
            assert.equal(12, count)
        end)

        it("shows one tab at a time and stays on it when the page opens again", function()
            local _, page, panel = open()
            local function shown()
                local out = {}
                for i, tab in ipairs(page.tabs) do out[i] = tab.page:IsShown() end
                return out
            end
            assert.same({ true, false, false }, shown())
            page.tabs[3].button.scripts.OnClick(page.tabs[3].button)
            assert.same({ false, false, true }, shown())
            assert.equal(3, panel.selectedTab)
            panel.scripts.OnShow(panel)
            assert.same({ false, false, true }, shown())
        end)

        it("makes an option's row as high as its text, so long texts don't overlap", function()
            local game, page = open()
            local rows = page.optionRows[game.ns.modules.rep]
            assert.equal(4, #rows)
            rows[1].label.GetStringHeight = function() return 36 end
            rows[2].label.GetStringHeight = function() return 12 end
            page.tabs[3].button.scripts.OnClick(page.tabs[3].button)
            assert.is_true(rows[1].height >= 36)
            assert.equal(22, rows[2].height)
            assert.equal(rows[1], rows[2].point[2]) -- the next row starts below the whole row
        end)

        it("switches tools and options and greys options out while the tool is off", function()
            local game, page, panel = open()
            local rep = game.ns.modules.rep
            local box, option = page.boxes[rep], page.optionRows[rep][4].box
            assert.is_true(box:GetChecked())
            assert.is_false(option:GetChecked())
            option:SetChecked(true)
            option.scripts.OnClick(option)
            assert.is_true(rep.db.autoTurnIn)
            game:slash("rep off")
            panel.scripts.OnShow(panel)
            assert.is_false(box:GetChecked())
            assert.is_false(option:IsEnabled())
        end)
    end)
end)
