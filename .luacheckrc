std = 'lua51'

quiet = 1 -- suppress report output for files without warnings

-- see https://luacheck.readthedocs.io/en/stable/warnings.html#list-of-warnings
-- and https://luacheck.readthedocs.io/en/stable/cli.html#patterns
ignore = {
	'212/self', -- unused argument self
	'212/event', -- unused argument event
	'212/unit', -- unused argument unit
	'212/element', -- unused argument element
	'211/L', -- unused variable L
	'312/event', -- unused value of argument event
	'312/unit', -- unused value of argument unit
	'431', -- shadowing an upvalue
	'542', -- empty if branch
	'614', -- trailing whitespace in a comment
	'631', -- line is too long
}

globals = {
	-- savedvariables
	'BonusRollPreviewDB',
}

read_globals = {
	table = {fields = {'wipe'}},

	-- FrameXML objects
	'BonusRollFrame',
	'ContinuableContainer',
	'DataProviderMixin',
	'DifficultyUtil',
	'EncounterJournal',
	'Item',
	'LE_SPELL_CONFIRMATION_PROMPT_TYPE_BONUS_ROLL', -- enum const
	'SOUNDKIT', -- enum
	'ScrollUtil',
	'UIParent',

	-- FrameXML functions
	'ContainerFrameItemButton_CalculateItemTooltipAnchors',
	'CopyTable',
	'CountTable',
	'CreateAnchor',
	'CreateDataProvider',
	'CreateScrollBoxListLinearView',
	'HandleModifiedItemClick',
	'ShowInspectCursor',

	-- GlobalStrings
	'ERR_LOOT_SPEC_CHANGED_S',
	'PUNCH_LIST_ITEM_CACHE_TOOLTIP',
	'QUESTION_MARK_ICON',
	'RETRIEVING_ITEM_INFO',
	'SELECT_LOOT_SPECIALIZATION',

	-- namespaces
	'C_AddOns',
	'C_CVar',
	'C_CurrencyInfo',
	'C_EncounterJournal',
	'C_Item',
	'C_Map',
	'C_SpecializationInfo',
	'C_Timer',
	'C_TooltipInfo',
	'Enum',

	-- API
	'CreateFrame',
	'EJ_GetEncounterInfo',
	'EJ_GetEncounterInfoByIndex',
	'EJ_GetInstanceForMap',
	'EJ_GetNumLoot',
	'EJ_IsLootListOutOfDate',
	'EJ_SelectEncounter',
	'EJ_SelectInstance',
	'EJ_SetDifficulty',
	'EJ_SetLootFilter',
	'GetInstanceInfo',
	'GetJournalInfoForSpellConfirmation',
	'GetLootSpecialization',
	'GetNumSpecializations',
	'GetSpellConfirmationPromptsInfo',
	'IsInInstance',
	'IsModifiedClick',
	'Mixin',
	'PlaySound',
	'ResetCursor',
	'SetLootSpecialization',
	'UnitClass',
	'UnitClassBase',
	'hooksecurefunc',

	-- addons
	'AtlasLoot',
	'BastionLoot',
	'LOIHLOOT_GLOBAL_PRIVATE',
	'LootAlarm',
	'LootReserve',
	'LootHunterAPI',
}
