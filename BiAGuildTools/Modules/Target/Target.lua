-- Target.lua: a small dialog that writes a name into the /tar line of a macro, so a target macro on
-- the action bar can be changed without the game's macro window.
--
-- EditMacro and CreateMacro are not protected (Blizzard's macro window saves with EditMacro too), but
-- the game refuses them in combat. Then the name is written once combat ends.
-- The dialog opens with /bia tar, from a Titan Panel launcher (LibDataBroker, if an addon such as
-- Titan Panel brings that library) or from an optional minimap button.
local _, ns = ...
local L = ns.L

local M = ns:NewModule("target", {
    title = L.TARGET_TITLE,
    desc = L.TARGET_DESC,
    defaults = {
        -- macro = name of the macro to edit (default L.TARGET_DEFAULT_MACRO)
        mark = true, -- also put the red X (raid target 7) on the target
        -- exact = true: write /targetexact (only the exact name) instead of keeping the macro's command
        -- minimap = true: show the minimap button; minimapAngle = its place on the minimap's edge (degrees)
        -- window = { point, relPoint, x, y } once the player moved the dialog
    },
})

local MAX_BODY = 255 -- characters a macro may hold
local MACRO_ICON = "Ability_Hunter_SniperShot" -- Hunter's Mark
-- The red X: SetRaidTarget is protected in WoW: Forever, so a /run line in the macro is blocked
-- ("ForceTaint_Strong"); the game's /tm is a secure macro command. It can't check the target's name,
-- so /cleartarget goes before the /tar line: a /tar that finds nobody leaves no target, and the unit
-- targeted before (e.g. a group mate) gets no X. "!7" keeps the X on a unit that has it already
-- (a plain /tm 7 would take it off again). Hostile, neutral and friendly units alike.
-- /tar also finds dead units, and its conditions only test the unit targeted before; so
-- "/cleartarget [dead]" after it drops a dead target, which then gets no X either.
M.CLEAR_LINE = "/cleartarget"
M.DEAD_LINE = "/cleartarget [dead]"
M.MARK_LINE = "/tm [exists] !7"
-- The /run line versions up to 1.6.0 wrote; it is replaced by the lines above.
local OLD_MARK_PREFIX = '/run local n=UnitName("target") '
local function IsOldMarkLine(line)
    return line:sub(1, #OLD_MARK_PREFIX) == OLD_MARK_PREFIX and line:find('SetRaidTarget("target",7)', 1, true)
end
local BUTTON_ICON = "Interface\\Icons\\Ability_Hunter_SniperShot"
local DEFAULT_ANGLE = 200
-- The game's spellings of /target and /targetexact.
local TARGET = { tar = "tar", target = "tar", targetexact = "exact", tarexact = "exact" }

local pending -- a name entered in combat, written once combat ends
local window, minimapButton

---------------------------------------------------------------------------
-- The macro text
---------------------------------------------------------------------------
-- Splits a /tar line into its parts: indent, command, conditions ("[nodead] " or ""), name.
-- nil for any other line.
local function ParseTargetLine(line)
    local indent, cmd, rest = line:match("^(%s*)/(%a+)(.*)$")
    if not cmd or not TARGET[cmd:lower()] then return nil end
    local conds = ""
    rest = rest:gsub("^%s+", "")
    while rest:sub(1, 1) == "[" do
        local group = rest:match("^%b[]")
        if not group then break end
        conds = conds .. group
        rest = rest:sub(#group + 1):gsub("^%s+", "")
    end
    return indent, cmd, conds, rest
end

local function Lines(body)
    local lines = {}
    for line in ((body or "") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    if #lines == 1 and lines[1] == "" then lines = {} end
    return lines
end

-- The macro text with name in its first /tar line (or a new one at the top). exact: true writes
-- /targetexact, false writes /tar, nil keeps the command the line had.
function M.SetTargetLine(body, name, exact)
    local lines = Lines(body)
    for i, line in ipairs(lines) do
        local indent, cmd, conds = ParseTargetLine(line)
        if indent then
            if exact == true then
                cmd = "targetexact"
            elseif exact == false and TARGET[cmd:lower()] == "exact" then
                cmd = "tar"
            end
            lines[i] = indent .. "/" .. cmd .. " " .. (conds ~= "" and conds .. " " or "") .. name
            return table.concat(lines, "\n")
        end
    end
    table.insert(lines, 1, (exact and "/targetexact " or "/tar ") .. name)
    return table.concat(lines, "\n")
end

-- The macro text with the red X: M.CLEAR_LINE before its first /tar line, M.DEAD_LINE and
-- M.MARK_LINE after it.
-- The /run line of older versions is replaced; a macro that marks in its own way (SetRaidTarget,
-- /tm or /targetmarker) is left as it is.
function M.AddMarkLine(body)
    local lines = {}
    for _, line in ipairs(Lines(body)) do
        if not IsOldMarkLine(line) then lines[#lines + 1] = line end
    end
    local at, hasMark, hasDead
    for i, line in ipairs(lines) do
        local cmd = line:match("^%s*/(%a+)")
        cmd = cmd and cmd:lower()
        if line == M.MARK_LINE then
            hasMark = true
        elseif line == M.DEAD_LINE then
            hasDead = true
        elseif line:find("SetRaidTarget", 1, true) or cmd == "tm" or cmd == "targetmarker" then
            return table.concat(lines, "\n")
        end
        if not at and ParseTargetLine(line) then at = i end
    end
    if not at then return table.concat(lines, "\n") end
    if not hasMark then table.insert(lines, at + 1, M.MARK_LINE) end
    if not hasDead then table.insert(lines, at + 1, M.DEAD_LINE) end
    local before = lines[at - 1]
    if not (before and before:match("^%s*/cleartarget%s*$")) then table.insert(lines, at, M.CLEAR_LINE) end
    return table.concat(lines, "\n")
end

-- The name in the macro text's first /tar line, or nil.
function M.TargetInBody(body)
    for _, line in ipairs(Lines(body)) do
        local indent, _, _, name = ParseTargetLine(line)
        if indent then return name end
    end
end

---------------------------------------------------------------------------
-- The macro
---------------------------------------------------------------------------
local function MacroName()
    return M.db.macro or L.TARGET_DEFAULT_MACRO
end

local function MacroIndex()
    local index = GetMacroIndexByName(MacroName())
    if index and index > 0 then return index end
end

local function Exact()
    return M.db.exact and true or nil
end

-- The macro text with name in it (and the red X, when that option is on).
local function Body(body, name)
    local new = M.SetTargetLine(body, name, Exact())
    if M.db.mark then new = M.AddMarkLine(new) end
    return new
end

-- Creates the macro (a character macro, else an account macro) and puts it on the cursor, so a
-- click on an action bar slot places it.
local function CreateTargetMacro(body)
    local numAccount, numCharacter = GetNumMacros()
    local perCharacter = (numCharacter or 0) < (MAX_CHARACTER_MACROS or 18)
    if not perCharacter and (numAccount or 0) >= (MAX_ACCOUNT_MACROS or 120) then
        M:Print(L.TARGET_NO_SLOT)
        return
    end
    local ok, index = pcall(CreateMacro, MacroName(), MACRO_ICON, body, perCharacter)
    if not ok or not index then
        M:Print(L.TARGET_NO_SLOT)
        return
    end
    PickupMacro(index)
    M:Print(L.TARGET_CREATED:format(MacroName()))
    return index
end

-- Writes name into the macro. Returns false when there was nothing to write (empty name).
function M.Apply(name)
    name = strtrim(name or "")
    if name == "" then
        M:Print(L.TARGET_EMPTY)
        return false
    end
    if InCombatLockdown() then
        pending = name
        M:Print(L.TARGET_AFTER_COMBAT:format(name))
        return true
    end
    pending = nil
    local index = MacroIndex()
    local body = index and select(3, GetMacroInfo(index)) or ""
    local new = Body(body, name)
    if #new > MAX_BODY then
        M:Print(L.TARGET_TOO_LONG:format(MAX_BODY))
        return true
    end
    if index then
        -- the tool's own macro gets the Hunter's Mark icon; a macro of the player's keeps theirs
        EditMacro(index, nil, not M.db.macro and MACRO_ICON or nil, new)
    elseif not CreateTargetMacro(new) then
        return true
    end
    M:Print(L.TARGET_SET:format(name, MacroName()))
    return true
end

---------------------------------------------------------------------------
-- Dialog
---------------------------------------------------------------------------
local function TargetName()
    if UnitExists("target") then return UnitName("target") end
end

local function UpdateMacroLabel()
    window.MacroLabel:SetText((MacroIndex() and L.TARGET_DRAG or L.TARGET_WILL_CREATE):format(MacroName()))
end

local function UpdateWindow()
    if not window then return end
    local index = MacroIndex()
    local body = index and select(3, GetMacroInfo(index))
    UpdateMacroLabel()
    window.Edit:SetText(M.TargetInBody(body) or "")
    window.Edit:HighlightText()
end

local function Submit()
    if M.Apply(window.Edit:GetText()) then window:Hide() end
end

local function PickupOrCreate()
    if InCombatLockdown() then return end
    local index = MacroIndex()
    if index then
        PickupMacro(index)
    else
        local name = strtrim(window.Edit:GetText() or "")
        if name == "" then name = TargetName() or "?" end
        CreateTargetMacro(Body("", name))
        UpdateWindow()
    end
end

function M.Window()
    if window then return window end
    local f = ns.CreateWindow("BiAGuildToolsTargetFrame", { width = 340, height = 150, title = L.TARGET_LDB_LABEL, db = M.db, y = 120 })

    local label = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", 16, -34)
    label:SetText(L.TARGET_LABEL)

    local edit = ns.UI.TryFrame("EditBox", nil, f, "InputBoxTemplate")
    edit:SetSize(200, 22)
    edit:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 6, -6)
    edit:SetAutoFocus(true)
    edit:SetMaxLetters(MAX_BODY)
    edit:SetScript("OnEnterPressed", Submit)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.Edit = edit

    local fromTarget = ns.UI.TryFrame("Button", nil, f, "UIPanelButtonTemplate")
    fromTarget:SetSize(100, 22)
    fromTarget:SetPoint("LEFT", edit, "RIGHT", 8, 0)
    fromTarget:SetText(L.TARGET_FROM_TARGET)
    fromTarget:SetScript("OnClick", function()
        local name = TargetName()
        if name then edit:SetText(name) edit:SetFocus() else M:Print(L.TARGET_NO_TARGET) end
    end)
    f.FromTarget = fromTarget

    local macroButton = ns.UI.TryFrame("Button", nil, f, nil)
    macroButton:SetSize(32, 32)
    macroButton:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", -6, -12)
    local icon = macroButton:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(BUTTON_ICON)
    macroButton:RegisterForDrag("LeftButton")
    macroButton:SetScript("OnDragStart", PickupOrCreate)
    macroButton:SetScript("OnClick", PickupOrCreate)
    f.MacroButton = macroButton

    local macroLabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    macroLabel:SetPoint("LEFT", macroButton, "RIGHT", 8, 0)
    macroLabel:SetWidth(170)
    macroLabel:SetJustifyH("LEFT")
    f.MacroLabel = macroLabel

    local apply = ns.UI.TryFrame("Button", nil, f, "UIPanelButtonTemplate")
    apply:SetSize(100, 22)
    apply:SetPoint("BOTTOMRIGHT", -16, 14)
    apply:SetText(L.TARGET_APPLY)
    apply:SetScript("OnClick", Submit)
    f.Apply = apply

    f:SetScript("OnShow", UpdateWindow)
    window = f
    return f
end

function M.Toggle()
    local f = M.Window()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        UpdateWindow() -- OnShow does this in the game; the explicit call keeps it right everywhere
    end
end

local function AddTooltipLines(tooltip)
    tooltip:AddLine(L.TARGET_LDB_LABEL)
    local index = MacroIndex()
    local name = index and M.TargetInBody(select(3, GetMacroInfo(index)))
    tooltip:AddLine(name and L.TARGET_TIP_CURRENT:format(name) or L.TARGET_TIP_NONE, 1, 1, 1)
    tooltip:AddLine(L.TARGET_TIP_CLICK, 0.6, 0.6, 0.6)
end

---------------------------------------------------------------------------
-- Titan Panel (LibDataBroker) and minimap button
---------------------------------------------------------------------------
-- A launcher for display addons such as Titan Panel. They bring LibDataBroker; without one there is
-- nothing to show it in. Created at login, when all addons are loaded.
local function RegisterLauncher()
    local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
    if not ldb or M.launcher then return end
    M.launcher = ldb:NewDataObject("BiAGuildTools_Target", {
        type = "launcher",
        label = L.TARGET_LDB_LABEL,
        icon = BUTTON_ICON,
        OnClick = function() M.Toggle() end,
        OnTooltipShow = AddTooltipLines,
    })
end

local function PlaceMinimapButton(b)
    local angle = math.rad(M.db.minimapAngle or DEFAULT_ANGLE)
    local radius = (Minimap and Minimap.GetWidth and (Minimap:GetWidth() or 140) / 2 or 70) + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap or UIParent, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor(b)
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    M.db.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
    PlaceMinimapButton(b)
end

function M.MinimapButton()
    if minimapButton then return minimapButton end
    local b = CreateFrame("Button", "BiAGuildToolsTargetMinimapButton", Minimap or UIParent)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture(BUTTON_ICON)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function() M.Toggle() end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        AddTooltipLines(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    PlaceMinimapButton(b)
    b:Hide()
    minimapButton = b
    return b
end

function M.UpdateMinimap()
    local on = M:IsEnabled() and M.db.minimap == true
    if on or minimapButton then M.MinimapButton():SetShown(on) end
end

M.options = {
    { key = "mark", label = L.TARGET_OPTION_MARK },
    { key = "exact", label = L.TARGET_OPTION_EXACT },
    { key = "minimap", label = L.TARGET_OPTION_MINIMAP, onChange = function() M.UpdateMinimap() end },
}

---------------------------------------------------------------------------
-- Events and /bia tar
---------------------------------------------------------------------------
M:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pending then M.Apply(pending) end
end)

M:RegisterEvent("UPDATE_MACROS", function()
    if window and window:IsShown() then UpdateMacroLabel() end
end)

function M:OnLogin()
    RegisterLauncher()
    M.UpdateMinimap()
end

M:OnToggled(function()
    M.UpdateMinimap()
    if window and not M:IsEnabled() then window:Hide() end
end)

M.slashAllowsEmpty = true
M:RegisterSlash("tar", function(msg, lower)
    if lower == "" then
        M.Toggle()
    elseif lower == "macro" or lower:match("^macro%s") then
        local name = strtrim(msg:sub(6))
        if name == "" then
            M:Print(L.TARGET_MACRO_IS:format(MacroName()))
        elseif GetMacroIndexByName(name) > 0 then
            M.db.macro = name
            M:Print(L.TARGET_MACRO_CHOSEN:format(name))
            UpdateWindow()
        else
            M:Print(L.TARGET_MACRO_NOT_FOUND:format(name))
        end
    else
        M.Apply(msg)
    end
end, {
    "– " .. L.TARGET_HELP_OPEN,
    "<" .. L.TARGET_HELP_NAME .. "> – " .. L.TARGET_HELP_SET,
    "macro <" .. L.TARGET_HELP_MACRO .. "> – " .. L.TARGET_HELP_MACRO_SET,
})
