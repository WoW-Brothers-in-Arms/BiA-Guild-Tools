-- Tooltip.lua: hides the line "<Made by ...>" in the tooltips of crafted items.
-- The game offers every tooltip line to TooltipDataProcessor's callbacks before adding it; one that
-- returns true keeps the line out, without a gap. The line has no type of its own, so it is
-- recognised by the game's own text (ITEM_CREATED_BY), in whatever language the client runs.
local _, ns = ...
local L = ns.L

local M = ns:NewModule("tooltip", {
    title = L.TIP_TITLE,
    desc = L.TIP_DESC,
    enabledByDefault = false,
    defaults = {},
})

local function WithoutColors(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- "|cff00ff00<Made by %s>|r" -> "^<Made by .+>$"
local function MakerPattern()
    if type(ITEM_CREATED_BY) ~= "string" then return nil end
    local before, after = WithoutColors(ITEM_CREATED_BY):match("^(.-)%%%d*%$?s(.*)$")
    if not before or before .. after == "" then return nil end -- would match every line
    local function Escape(s) return (s:gsub("%p", "%%%0")) end
    return "^" .. Escape(before) .. ".+" .. Escape(after) .. "$"
end

local registered = false

-- Callbacks can't be taken back, so nothing is registered before the tool is first switched on.
local function Register()
    if registered or not TooltipDataProcessor or not TooltipDataProcessor.AddLinePreCall then return end
    local pattern = MakerPattern()
    if not pattern then return end
    registered = true
    TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, function(_, line)
        if not M:IsEnabled() then return false end
        local text = line.leftText
        if not ns.Readable(text) or type(text) ~= "string" then return false end
        return WithoutColors(text):find(pattern) ~= nil
    end)
end

function M:OnLogin() Register() end -- also runs when the tool is switched on for the first time

-- Only on/off and help; the tool has no other commands.
M:RegisterSlash("tooltip", function()
    M:Print(L.TIP_UNKNOWN_COMMAND:format("/bia tooltip help"))
end, {})
