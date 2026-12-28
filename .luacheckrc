-- luacheck configuration (https://luacheck.readthedocs.io). Run: scripts/check.sh
-- WoW runs Lua 5.1. Game globals are listed explicitly, so a typo in one (or a new, accidental
-- global) shows up as a warning. Add a global here when the addon starts using it.
std = "lua51"
max_line_length = 140
codes = true

ignore = {
    "212", -- unused argument: callbacks have fixed signatures (self, event, msg, ...)
}

exclude_files = { "dist/**", ".luarocks/**" }

-- Globals the addon writes.
globals = {
    "BiAGuildToolsDB",
    "SLASH_BIAGUILD1",
    "SlashCmdList",
}

-- Game globals the addon reads.
read_globals = {
    -- Reputation tracker
    "C_Reputation", "BreakUpLargeNumbers", "DECIMAL_SEPERATOR", "FACTION_BAR_COLORS", "ChatFrameUtil", "ChatFrame_AddMessageEventFilter", "ChatTypeInfo",
    "C_GossipInfo", "GetNumActiveQuests", "GetNumAvailableQuests", "GetActiveQuestID", "GetAvailableQuestInfo", "SelectActiveQuest",
    "SelectAvailableQuest", "GetQuestID", "GetNumQuestItems", "GetNumQuestCurrencies", "GetQuestMoneyToGet", "GetQuestItemLink",
    "GetNumQuestChoices", "IsQuestCompletable", "CompleteQuest", "GetQuestReward",

    -- Item tooltips
    "TooltipDataProcessor", "ITEM_CREATED_BY",

    -- Lua extensions of the game
    "date", "time", "strtrim", "tinsert", "geterrorhandler", "hooksecurefunc", "issecretvalue",

    -- Client, addons, timers
    "GetLocale", "GetTime", "GetServerTime", "C_AddOns", "C_Timer", "GetAddOnMetadata", "GetAddOnInfo", "DisableAddOn",
    "Settings", "PanelTemplates_SetNumTabs", "PanelTemplates_SetTab", "PlaySound", "SOUNDKIT", "Enum",

    -- Frames, UI
    "CreateFrame", "UIParent", "UISpecialFrames", "DEFAULT_CHAT_FRAME", "ChatFrameUtil", "ChatFrame_OpenChat", "GameTooltip", "GameTooltip_Hide",
    "Menu", "MenuUtil", "IsShiftKeyDown", "InCombatLockdown", "CreateDataProvider", "CreateScrollBoxListLinearView", "ScrollUtil", "ScrollBoxConstants",
    "ScrollBoxListMixin", "HIGHLIGHT_FONT_COLOR", "NORMAL_FONT_COLOR", "RAID_CLASS_COLORS",
    "C_Texture", "GameFontNormalHuge", "LOCALIZED_CLASS_NAMES_MALE", "CreateAnchor", "IsPlayerSpell", "C_SpellBook", "C_Spell", "C_Item", "ITEM_QUALITY_COLORS",

    -- Player, guild, chat
    "UnitFullName", "UnitGUID", "GetNormalizedRealmName", "IsInGuild", "Ambiguate", "C_ChatInfo",
    "C_GuildInfo", "GetGuildInfo", "GetNumGuildMembers", "GetGuildRosterInfo", "C_CreatureInfo",

    -- Guild & Communities roster
    "CommunitiesFrame", "COMMUNITIES_PRESENCE_MOBILE_CHAT", "COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT",
    "COMMUNITY_MEMBER_NOTE_FORMAT",

    -- Professions
    "GetProfessions", "GetProfessionInfo", "GetNumSkillLines", "GetSkillLineInfo", "C_SkillInfo",
    "C_TradeSkillUI",

    -- Bags and bank
    "BankFrame", "C_Bank", "C_Container", "C_Item", "GetContainerNumSlots", "GetContainerItemInfo",
    "GetItemInfoInstant", "UseContainerItem", "NUM_BAG_SLOTS", "GetBindingKey", "SetOverrideBinding", "ClearOverrideBindings",
    "CHARACTER_BANK_DEPOSIT_BUTTON_LABEL",

    -- Equipment
    "GetInventoryItemID", "GetInventoryItemLink", "UnitChannelInfo", "UnitCastingInfo", "C_EquipmentSet",
    "IsMounted", "UnitOnTaxi", "UnitAffectingCombat", "UnitIsDeadOrGhost",

    -- Macros, Titan Panel (LibDataBroker), minimap button
    "GetMacroIndexByName", "GetMacroInfo", "EditMacro", "CreateMacro", "PickupMacro", "GetNumMacros",
    "MAX_ACCOUNT_MACROS", "MAX_CHARACTER_MACROS", "UnitName", "LibStub", "Minimap", "GetCursorPosition",

    -- Group, markers, ready check, pull timer
    "IsInGroup", "IsInRaid", "UnitIsGroupLeader", "UnitIsGroupAssistant", "UnitExists", "CanBeRaidTarget",
    "GetRaidTargetIndex", "IsRaidMarkerActive", "C_PartyInfo",
}

-- Translations are long sentences.
files["BiAGuildTools/Locales/**"] = { max_line_length = false }

-- Tests run outside the game with busted.
files["spec/**"] = {
    std = "+busted",
    globals = {},
    read_globals = {},
}
