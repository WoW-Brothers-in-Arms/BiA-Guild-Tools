local Wow = require("support.wow")

describe("Item Tooltips", function()
    local MADE_BY = { enUS = "|cff00ff00<Made by %s>|r", deDE = "|cff00ff00<Hergestellt von %s>|r" }

    -- A game whose tooltips run the registered line callbacks like the client does: a callback that
    -- returns true keeps the line out. game.show(lines) returns the lines the player sees.
    local function start(opts)
        opts = opts or {}
        local callbacks = {}
        local secret = {}
        local globals = {
            ITEM_CREATED_BY = opts.text or MADE_BY[opts.locale or "enUS"],
            issecretvalue = function(v) return v == secret end,
            TooltipDataProcessor = {
                AllTypes = "ALL",
                AddLinePreCall = function(lineType, fn)
                    assert(lineType == "ALL")
                    table.insert(callbacks, fn)
                end,
            },
        }
        if opts.noProcessor then globals.TooltipDataProcessor = false end
        local game = Wow.new({ locale = opts.locale, globals = globals, savedVariables = opts.savedVariables })
        game:login()
        game.callbacks, game.secret = callbacks, secret
        game.show = function(lines)
            local shown = {}
            for _, text in ipairs(lines) do
                local hidden = false
                for _, fn in ipairs(callbacks) do hidden = hidden or fn({}, { type = 0, leftText = text }) end
                if not hidden then shown[#shown + 1] = text end
            end
            return shown
        end
        return game
    end

    local ON = { enabled = { tooltip = true } }

    it("is off by default and then doesn't touch tooltips at all", function()
        local game = start()
        assert.are.equal(0, #game.callbacks)
        assert.are.same({ "Robe", "|cff00ff00<Made by Nafien>|r" }, game.show({ "Robe", "|cff00ff00<Made by Nafien>|r" }))
    end)

    it("hides the maker's line and nothing else", function()
        local game = start({ savedVariables = ON })
        assert.are.same({ "Robe", "|cff00ff00<Gift from Nafien>|r", "Made by hand" },
            game.show({ "Robe", "|cff00ff00<Made by Nafien>|r", "|cff00ff00<Gift from Nafien>|r", "Made by hand" }))
    end)

    it("also knows the line without colour codes", function()
        assert.are.same({}, start({ savedVariables = ON }).show({ "<Made by Nafien>" }))
    end)

    it("works in German", function()
        local game = start({ locale = "deDE", savedVariables = ON })
        assert.are.same({ "Robe" }, game.show({ "Robe", "|cff00ff00<Hergestellt von Jägerin>|r" }))
    end)

    it("works with a numbered placeholder", function()
        local game = start({ text = "<%1$s made this>", savedVariables = ON })
        assert.are.same({}, game.show({ "<Nafien made this>" }))
    end)

    it("switches on and off right away and registers only once", function()
        local game = start()
        game:slash("tooltip on")
        assert.are.same({}, game.show({ "<Made by Nafien>" }))
        game:slash("tooltip off")
        assert.are.same({ "<Made by Nafien>" }, game.show({ "<Made by Nafien>" }))
        game:slash("tooltip on")
        assert.are.same({}, game.show({ "<Made by Nafien>" }))
        assert.are.equal(1, #game.callbacks)
    end)

    it("leaves secret values and lines without text alone", function()
        local game = start({ savedVariables = ON })
        assert.is_falsy(game.callbacks[1]({}, { leftText = game.secret }))
        assert.is_falsy(game.callbacks[1]({}, {}))
    end)

    it("does nothing on a client without the tooltip callbacks", function()
        assert.are.same({}, start({ noProcessor = true, savedVariables = ON }).errors)
    end)
end)
