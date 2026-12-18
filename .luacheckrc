std = "lua51"
max_line_length = false
self = false

globals = {
    "EzCinematicDB",
    "EzCinematic_Toggle",
    "EzCinematic_CameraControls",
    "BINDING_HEADER_EZCINEMATIC",
    "SLASH_EZCINEMATIC1",
    "SLASH_EZCINEMATIC2",
    "SlashCmdList",
}

read_globals = {
    -- Frames & UI
    "CreateFrame", "UIParent", "WorldFrame", "DEFAULT_CHAT_FRAME",
    -- Namespaced APIs
    "C_CVar", "C_AddOns",
    -- Other addons' saved variables (read-only)
    "EzSoundMixerDB", "EzFishingAPI",
    -- Settings panel
    "Settings", "CreateSettingsListSectionHeaderInitializer", "MinimalSliderWithSteppersMixin",
    -- Global APIs
    "strtrim", "GetTime", "InCombatLockdown", "SetUIVisibility", "UnitExists",
    "GetRealZoneText", "GetZoneText", "GetSubZoneText",
    "GetBindingKey", "SetOverrideBindingClick", "ClearOverrideBindings",
    -- AFK mode
    "C_Timer", "C_ChatInfo", "SendChatMessage", "IsChatAFK", "UnitIsAFK", "issecretvalue",
    "IsInInstance", "IsInGroup", "IsResting", "UnitName", "UnitLevel", "UnitRace", "UnitClass",
    "RAID_CLASS_COLORS", "GetGuildInfo", "date", "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown",
    "FlipCameraYaw", "MoveViewLeftStart", "MoveViewLeftStop", "GetCurrentKeyBoardFocus",
    "MoveViewUpStart", "MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop",
    "GetCameraZoom", "CameraZoomIn", "CameraZoomOut",
    "UnitOnTaxi", "TakeTaxiNode", "hooksecurefunc", "TaxiNodeName", "TaxiNodeGetType", "NumTaxiNodes",
}
