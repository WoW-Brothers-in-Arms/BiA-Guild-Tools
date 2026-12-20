local Wow = require("support.wow")

describe("Target Macro", function()
    -- A game where state.macros = { { name, icon, body, perCharacter } } (index = position) and
    -- state.combat says whether the player is in combat. Like the game, macros can't be created or
    -- changed in combat, and a character has only MAX_CHARACTER_MACROS macros of its own.
    local function start(state, opts)
        opts = opts or {}
        state.macros = state.macros or {}
        state.picked = {}
        local function count(perCharacter)
            local n = 0
            for _, m in ipairs(state.macros) do if (m.perCharacter == true) == perCharacter then n = n + 1 end end
            return n
        end
        local globals = {
            MAX_ACCOUNT_MACROS = 2,
            MAX_CHARACTER_MACROS = 2,
            InCombatLockdown = function() return state.combat == true end,
            GetNumMacros = function() return count(false), count(true) end,
            GetMacroIndexByName = function(name)
                for i, m in ipairs(state.macros) do if m.name == name then return i end end
                return 0
            end,
            GetMacroInfo = function(index)
                local m = state.macros[index]
                if m then return m.name, m.icon, m.body end
            end,
            EditMacro = function(index, name, icon, body)
                if state.combat then return end
                local m = state.macros[index]
                if not m then return end
                m.name, m.icon, m.body = name or m.name, icon or m.icon, body or m.body
                return index
            end,
            CreateMacro = function(name, icon, body, perCharacter)
                if state.combat then return end
                local limit = perCharacter and 2 or 2
                if count(perCharacter and true or false) >= limit then error("Macro limit reached") end
                table.insert(state.macros, { name = name, icon = icon, body = body, perCharacter = perCharacter and true or false })
                return #state.macros
            end,
            PickupMacro = function(index) table.insert(state.picked, index) end,
            UnitExists = function(unit) return unit == "target" and state.target ~= nil end,
            UnitName = function(unit) if unit == "target" then return state.target end end,
        }
        for k, v in pairs(opts.globals or {}) do globals[k] = v end
        -- the red X line is left out unless a test asks for it, so the expected texts stay short
        local game = Wow.new({ globals = globals, savedVariables = opts.savedVariables or { modules = { target = { mark = false } } } })
        game:login()
        return game, game.ns.modules.target
    end

    describe("the /tar line", function()
        local function set(body, name, exact)
            local game, M = start({})
            local _ = game
            return M.SetTargetLine(body, name, exact)
        end

        it("replaces the /tar line and keeps the other lines", function()
            assert.equal("/tar Ragnaros\n/script SetRaidTarget(\"target\", 8)",
                set("/tar Onyxia\n/script SetRaidTarget(\"target\", 8)", "Ragnaros"))
        end)

        it("knows every spelling of the target command, also with conditions", function()
            assert.equal("#showtooltip\n/target Ragnaros", set("#showtooltip\n/target Onyxia", "Ragnaros"))
            assert.equal("/TAR Ragnaros", set("/TAR Onyxia", "Ragnaros"))
            assert.equal("/tar [nodead] Ragnaros", set("/tar [nodead] Onyxia", "Ragnaros"))
            assert.equal("/targetexact Ragnaros", set("/targetexact Onyxia", "Ragnaros"))
        end)

        it("only changes the first target line", function()
            assert.equal("/tar Ragnaros\n/tar Golemagg", set("/tar Onyxia\n/tar Golemagg", "Ragnaros"))
        end)

        it("puts a target line at the top when there is none", function()
            assert.equal("/tar Ragnaros\n/say hi", set("/say hi", "Ragnaros"))
            assert.equal("/tar Ragnaros", set("", "Ragnaros"))
        end)

        it("uses /targetexact when exact is on, and /tar when it is off", function()
            assert.equal("/targetexact Ragnaros", set("/tar Onyxia", "Ragnaros", true))
            assert.equal("/tar Ragnaros", set("/targetexact Onyxia", "Ragnaros", false))
        end)
    end)

    it("writes the name into the macro", function()
        local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia\n/cheer" } } }
        local game = start(state)
        game:slash("tar Ragnaros")
        assert.equal("/tar Ragnaros\n/cheer", state.macros[1].body)
        assert.matches("Ragnaros", game:chatText(), 1, true)
    end)

    it("creates the macro when it doesn't exist yet and puts it on the cursor", function()
        local state = {}
        local game = start(state)
        game:slash("tar Ragnaros")
        assert.equal(1, #state.macros)
        assert.equal("BiA Target", state.macros[1].name)
        assert.equal("/tar Ragnaros", state.macros[1].body)
        assert.is_true(state.macros[1].perCharacter)
        assert.same({ 1 }, state.picked)
        assert.matches("action bar", game:chatText(), 1, true)
    end)

    it("falls back to an account macro when the character's macros are full, and says so when both are", function()
        local state = { macros = {
            { name = "a", body = "", perCharacter = true }, { name = "b", body = "", perCharacter = true },
        } }
        local game = start(state)
        game:slash("tar Ragnaros")
        assert.is_false(state.macros[3].perCharacter)

        state = { macros = {
            { name = "a", body = "", perCharacter = true }, { name = "b", body = "", perCharacter = true },
            { name = "c", body = "", perCharacter = false }, { name = "d", body = "", perCharacter = false },
        } }
        game = start(state)
        game:slash("tar Ragnaros")
        assert.equal(4, #state.macros)
        assert.matches("No free macro slot", game:chatText(), 1, true)
        assert.same({}, game.errors)
    end)

    it("edits an existing macro of the player's choice", function()
        local state = { macros = { { name = "Ziel", icon = 1, body = "/tar Onyxia" } } }
        local game, M = start(state)
        game:slash("tar macro Nope")
        assert.matches("\"Nope\" not found", game:chatText(), 1, true)
        assert.is_nil(M.db.macro)
        game:slash("tar macro Ziel")
        assert.equal("Ziel", M.db.macro)
        game:slash("tar Ragnaros")
        assert.equal("/tar Ragnaros", state.macros[1].body)
        assert.equal(1, #state.macros)
    end)

    it("in combat, writes the name once combat ends", function()
        local state = { combat = true, macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
        local game = start(state)
        game:slash("tar Ragnaros")
        assert.equal("/tar Onyxia", state.macros[1].body)
        assert.matches("after combat", game:chatText(), 1, true)
        state.combat = false
        game:fire("PLAYER_REGEN_ENABLED")
        assert.equal("/tar Ragnaros", state.macros[1].body)
    end)

    it("refuses a macro text longer than the game allows", function()
        local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia\n" .. string.rep("x", 240) } } }
        local game = start(state)
        game:slash("tar Ragnaros the Firelord")
        assert.matches("too long", game:chatText(), 1, true)
        assert.equal("/tar Onyxia", state.macros[1].body:sub(1, 11))
    end)

    describe("the red X", function()
        local MARKED = "/cleartarget\n/tar %s\n/cleartarget [dead]\n/tm [exists] !7"

        it("is put on by default: /cleartarget before /tar, /tm after, and the tool's macro gets the Hunter's Mark icon", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.equal(MARKED:format("Ragnaros"), state.macros[1].body)
            assert.equal("Ability_Hunter_SniperShot", state.macros[1].icon)

            game:slash("tar Golemagg") -- no second set of lines
            assert.equal(MARKED:format("Golemagg"), state.macros[1].body)
        end)

        it("is in a new macro too, which gets the Hunter's Mark icon", function()
            local state = {}
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.equal(MARKED:format("Ragnaros"), state.macros[1].body)
            assert.equal("Ability_Hunter_SniperShot", state.macros[1].icon)
        end)

        it("uses no /run line: SetRaidTarget is protected, the game blocks it (ForceTaint_Strong)", function()
            local state = {}
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.is_nil(state.macros[1].body:find("/run", 1, true))
            assert.is_nil(state.macros[1].body:find("SetRaidTarget", 1, true))
        end)

        it("replaces the /run line of version 1.6.0", function()
            local old = '/run local n=UnitName("target") if n and n:lower():find("onyxia",1,true) and '
                .. 'GetRaidTargetIndex("target")~=7 then SetRaidTarget("target",7) end'
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia\n" .. old } } }
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.equal(MARKED:format("Ragnaros"), state.macros[1].body)
        end)

        it("adds the line for dead targets to a macro of 1.7.0-dev that has the other lines", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/cleartarget\n/tar Onyxia\n/tm [exists] !7" } } }
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.equal(MARKED:format("Ragnaros"), state.macros[1].body)
        end)

        it("keeps a /cleartarget the macro has already and the other lines", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/cleartarget\n/tar [nodead] Onyxia\n/say hi" } } }
            local game = start(state, { savedVariables = {} })
            game:slash("tar Ragnaros")
            assert.equal("/cleartarget\n/tar [nodead] Ragnaros\n/cleartarget [dead]\n/tm [exists] !7\n/say hi", state.macros[1].body)
        end)

        it("is not added when the macro marks already, and a macro of the player's keeps its icon", function()
            for _, line in ipairs({ "/tm 8", "/targetmarker 7", "/script SetRaidTarget(\"target\", 8)" }) do
                local state = { macros = { { name = "Ziel", icon = 5, body = "/tar Onyxia\n" .. line } } }
                local game = start(state, { savedVariables = { modules = { target = { macro = "Ziel" } } } })
                game:slash("tar Ragnaros")
                assert.equal("/tar Ragnaros\n" .. line, state.macros[1].body)
                assert.equal(5, state.macros[1].icon)
            end
        end)

        it("works with /targetexact", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game = start(state, { savedVariables = { modules = { target = { mark = true, exact = true } } } })
            game:slash("tar Ragnaros")
            assert.equal("/cleartarget\n/targetexact Ragnaros\n/cleartarget [dead]\n/tm [exists] !7", state.macros[1].body)
        end)

        it("is left out when that option is off", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game = start(state, { savedVariables = { modules = { target = { mark = false } } } })
            game:slash("tar Ragnaros")
            assert.equal("/tar Ragnaros", state.macros[1].body)
        end)
    end)

    it("uses /targetexact when that option is on", function()
        local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
        local game = start(state, { savedVariables = { modules = { target = { exact = true, mark = false } } } })
        game:slash("tar Ragnaros")
        assert.equal("/targetexact Ragnaros", state.macros[1].body)
    end)

    describe("dialog", function()
        it("opens with /bia tar, shows the name in the macro and writes it on Enter", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game, M = start(state)
            game:slash("tar")
            local f = M.Window()
            assert.is_true(f:IsShown())
            assert.equal("Onyxia", f.Edit:GetText())

            f.Edit:SetText("  Ragnaros ")
            f.Edit.scripts.OnEnterPressed(f.Edit)
            assert.equal("/tar Ragnaros", state.macros[1].body)
            assert.is_false(f:IsShown())
        end)

        it("fills in the current target's name", function()
            local state = { target = "Golemagg", macros = {} }
            local game, M = start(state)
            game:slash("tar")
            local f = M.Window()
            f.FromTarget.scripts.OnClick(f.FromTarget)
            assert.equal("Golemagg", f.Edit:GetText())
        end)

        it("doesn't write an empty name", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game, M = start(state)
            game:slash("tar")
            local f = M.Window()
            f.Edit:SetText("   ")
            f.Apply.scripts.OnClick(f.Apply)
            assert.equal("/tar Onyxia", state.macros[1].body)
            assert.is_true(f:IsShown())
        end)

        it("opens from a Titan Panel (LibDataBroker) launcher when that library is there", function()
            local objects = {}
            local ldb = { NewDataObject = function(_, name, obj) objects[name] = obj return obj end }
            local state = { macros = {} }
            local game, M = start(state, { globals = {
                LibStub = function(major, silent)
                    if major == "LibDataBroker-1.1" then return ldb end
                    assert(silent, "LibStub asked loudly for " .. major)
                end,
            } })
            local _ = game
            local obj = objects["BiAGuildTools_Target"]
            assert.equal("launcher", obj.type)
            assert.equal("BiA Target Macro", obj.label)
            obj.OnClick(nil, "LeftButton")
            assert.is_true(M.Window():IsShown())
        end)

        it("works without LibDataBroker", function()
            local game = start({ macros = {} })
            assert.same({}, game.errors)
        end)

        it("has a minimap button that is off until the player turns it on", function()
            local game, M = start({ macros = {} })
            local _ = game
            assert.is_false(M.MinimapButton():IsShown())
            M.db.minimap = true
            M.UpdateMinimap()
            assert.is_true(M.MinimapButton():IsShown())
            M.MinimapButton().scripts.OnClick(M.MinimapButton(), "LeftButton")
            assert.is_true(M.Window():IsShown())
        end)

        it("lets the player drag the macro to the action bar", function()
            local state = { macros = { { name = "BiA Target", icon = 1, body = "/tar Onyxia" } } }
            local game, M = start(state)
            game:slash("tar")
            local f = M.Window()
            f.MacroButton.scripts.OnDragStart(f.MacroButton)
            assert.same({ 1 }, state.picked)
        end)
    end)
end)
