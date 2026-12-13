local _, addon = ...

local LOOT_SPEC_CHANGED_MSG = ERR_LOOT_SPEC_CHANGED_S:gsub('%%s', '.+')

local prompt
local journalItems = addon:T()

local function registerSafeEvent(event, callback)
	addon:RegisterEvent(event, callback)

	if EncounterJournal then
		-- if the EncounterJournal is loaded, prevent it from getting data and
		-- prevent our events from being triggered when we don't want to
		EncounterJournal:UnregisterEvent(event)
	end
end

local function unregisterSafeEvent(event, callback)
	addon:UnregisterEvent(event, callback)

	if EncounterJournal then
		-- if the EncounterJournal is loaded, let it have its events back
		EncounterJournal:RegisterEvent(event)
	end
end

local function updateItemFilter()
	local _, classID = UnitClassBase('player')
	local lootSpecialization = GetLootSpecialization() or 0
	if lootSpecialization == 0 then
		local specIndex = C_SpecializationInfo.GetSpecialization() or 0
		lootSpecialization = (C_SpecializationInfo.GetSpecializationInfo(specIndex)) or 0
	end

	EJ_SetLootFilter(classID, lootSpecialization)
end

local function addItem(index, itemInfo)
	local shouldShow, favoriteTag = addon:ShouldShowItem(itemInfo.itemID)
	if not shouldShow then
		return
	end

	local favoriteText
	if favoriteTag and BonusRollPreviewDB.favoriteAlert then
		PlaySound(SOUNDKIT.LFG_REWARDS, 'SFX')
		favoriteText = favoriteTag
	end

	addon:AddItem(index, itemInfo, not not favoriteTag, favoriteText)
end

local function stripPunchListName(text)
	text = text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
	text = text:sub(3)
	return text
end

local function findJournalItemByName(name)
	for _, itemInfo in next, journalItems do
		if C_Item.GetItemNameByID(itemInfo.itemID) == name then
			return itemInfo
		end
	end
end

local displayItemLoader
local displayItemDataInstanceID
local updateItemsFromDisplayItem

local function onTooltipDataUpdate(_, dataInstanceID)
	if dataInstanceID == displayItemDataInstanceID then
		updateItemsFromDisplayItem()
	end
end

local function cancelDisplayItemUpdate()
	if displayItemLoader then
		displayItemLoader:Cancel()
		displayItemLoader = nil
	end

	displayItemDataInstanceID = nil
	addon:UnregisterEvent('TOOLTIP_DATA_UPDATE', onTooltipDataUpdate)
end

function updateItemsFromDisplayItem()
	local tooltipData = C_TooltipInfo.GetItemByID(prompt.displayItemID, nil, prompt.itemContext, prompt.treasureContextLevel)
	if not tooltipData then
		return
	end

	local knockoutItems = {}
	local headerFound = false
	for _, line in next, tooltipData.lines do
		if line.leftText == PUNCH_LIST_ITEM_CACHE_TOOLTIP then
			headerFound = true
		elseif headerFound then
			local itemInfo = findJournalItemByName(stripPunchListName(line.leftText))
			if itemInfo then
				table.insert(knockoutItems, itemInfo)
			end
		end
	end

	if not headerFound then
		-- the tooltip is incomplete, wait for the server to fill it in
		displayItemDataInstanceID = tooltipData.dataInstanceID
		addon:RegisterEvent('TOOLTIP_DATA_UPDATE', onTooltipDataUpdate)
		return
	end

	cancelDisplayItemUpdate()

	for index, itemInfo in next, knockoutItems do
		addItem(index, itemInfo)
	end
end

local function loadDisplayItem()
	displayItemLoader = ContinuableContainer:Create()
	displayItemLoader:AddContinuable(Item:CreateFromItemID(prompt.displayItemID))

	for _, itemInfo in next, journalItems do
		displayItemLoader:AddContinuable(Item:CreateFromItemID(itemInfo.itemID))
	end

	displayItemLoader:ContinueOnLoad(updateItemsFromDisplayItem)
end

local function updateItems()
	cancelDisplayItemUpdate()
	addon:ResetItems()
	journalItems:wipe()

	for index = 1, EJ_GetNumLoot() do
		local itemInfo = C_EncounterJournal.GetLootInfoByIndex(index)
		if itemInfo and itemInfo.encounterID == prompt.encounterID then
			itemInfo.index = index
			journalItems:insert(itemInfo)
		end
	end

	if #journalItems > 0 then
		if prompt.displayItemID then
			loadDisplayItem()
		else
			for _, itemInfo in next, journalItems do
				addItem(itemInfo.index, itemInfo)
			end
		end
	end
end

local function onDifficultyUpdate()
	-- difficulty to track has updated, update filter and item list
	unregisterSafeEvent('EJ_DIFFICULTY_UPDATE', onDifficultyUpdate)
	updateItemFilter()
	updateItems()
end

local function startEncounter()
	registerSafeEvent('EJ_DIFFICULTY_UPDATE', onDifficultyUpdate)
	EJ_SelectInstance(prompt.instanceID)
	EJ_SetDifficulty(prompt.difficultyID) -- this will trigger EJ_DIFFICULTY_UPDATE
	EJ_SelectEncounter(prompt.encounterID) -- must be called last, otherwise breaks loot spec logic
end

local function onLootDataReceived(_, itemID)
	if itemID and not EJ_IsLootListOutOfDate() then
		for position, itemInfo in next, journalItems do
			if itemInfo.itemID == itemID then
				local updatedItemInfo = C_EncounterJournal.GetLootInfoByIndex(itemInfo.index)

				-- the journal could have been changed to show something else in the meantime
				if updatedItemInfo and updatedItemInfo.itemID == itemID then
					updatedItemInfo.index = itemInfo.index
					journalItems[position] = updatedItemInfo
					addon:UpdateItem(updatedItemInfo)
				end
			end
		end
	elseif not prompt.hasRestarted then
		-- the journal's loot list has changed, start over to get the new one, but only once so we
		-- don't end up in a loop or fight with the user browsing the journal
		prompt.hasRestarted = true
		startEncounter()
	end
end

local function onLootSpecUpdated()
	-- we need to restart the entire encounter logic just in case the user
	-- has used the EncounterJournal before changing loot specializations.
	startEncounter()
end

local function onSystemMessage(_, message)
	-- check chat messages for player loot spec, as PLAYER_LOOT_SPEC_UPDATED is broken in MoP Classic
	if message:match(LOOT_SPEC_CHANGED_MSG) then
		startEncounter()
	end
end

hooksecurefunc('SetLootSpecialization', function(specID)
	if prompt and specID == 0 then
		-- lootspec roundtrips to server, sadly PLAYER_LOOT_SPEC_UPDATED broken in 5.5.4
		C_Timer.After(1, function()
			if prompt then
				startEncounter()
			end
		end)
	end
end)

function addon:SPELL_CONFIRMATION_PROMPT(spellID, confirmType, _, _, currencyID, currencyCost, difficultyID, displayItemID, itemContext, treasureContextLevel)
	if confirmType ~= Enum.ConfirmationPromptUIType.BonusRoll then
		return
	end

	addon:ResetItems()

	local instanceID, encounterID = addon:GetJournalInfoForSpellConfirmation(spellID)
	if not encounterID then
		return
	end

	local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
	if currency.quantity < currencyCost then
		return
	end

	prompt = {
		instanceID = instanceID,
		encounterID = encounterID,
		difficultyID = difficultyID,
		displayItemID = displayItemID ~= 0 and displayItemID or nil,
		itemContext = itemContext,
		treasureContextLevel = treasureContextLevel and treasureContextLevel > 0 and treasureContextLevel or nil,
	}

	if addon:IsRetail() then
		-- this event seems to be broken in MoP Classic
		addon:RegisterEvent('PLAYER_LOOT_SPEC_UPDATED', onLootSpecUpdated)
	else
		addon:RegisterEvent('CHAT_MSG_SYSTEM', onSystemMessage)
	end

	addon:RegisterEvent('EJ_LOOT_DATA_RECIEVED', onLootDataReceived)
	startEncounter()
	addon:SetContainerExpanded(BonusRollPreviewDB.alwaysShow)
end

function addon:SPELL_CONFIRMATION_TIMEOUT()
	-- the prompt can time out before the journal is ready, give the event back to it
	unregisterSafeEvent('EJ_DIFFICULTY_UPDATE', onDifficultyUpdate)
	addon:UnregisterEvent('PLAYER_LOOT_SPEC_UPDATED', onLootSpecUpdated)
	addon:UnregisterEvent('CHAT_MSG_SYSTEM', onSystemMessage)
	addon:UnregisterEvent('EJ_LOOT_DATA_RECIEVED', onLootDataReceived)
	cancelDisplayItemUpdate()

	prompt = nil

	addon:SetContainerExpanded(false)
	addon:ResetItems()
end

function addon:PLAYER_ENTERING_WORLD()
	-- check for any outstanding bonus rolls
	for _, info in next, GetSpellConfirmationPromptsInfo() do
		if info and info.spellID then
			local difficultyID = info.difficultyID
			if not difficultyID then
				local inInstance, instanceType, _ = IsInInstance()
				if inInstance and instanceType == 'raid' then
					_, _, difficultyID = GetInstanceInfo()
				end
			end

			addon:SPELL_CONFIRMATION_PROMPT(info.spellID, info.confirmType, nil, nil, info.currencyID, info.currencyCost, difficultyID or DifficultyUtil.ID.Raid25Normal, info.displayItemID, info.itemContext, info.treasureContextLevel)
		end
	end
end

function addon:ZONE_CHANGED_NEW_AREA()
	-- warm up cache
	local mapID = C_Map.GetBestMapForUnit('player')
	if not mapID or mapID < 1 then
		return
	end

	local _, _, classID = UnitClass('player')
	EJ_SetLootFilter(classID, 0) -- all specs for wide cache

	if IsInInstance() then
		local _, _, difficultyID = GetInstanceInfo()
		local instanceID = EJ_GetInstanceForMap(mapID)
		if instanceID and pcall(EJ_SelectInstance, instanceID) then
			EJ_SetDifficulty(difficultyID or DifficultyUtil.ID.Raid25Normal)

			local journalIndex = 1
			while journalIndex do
				local _, _, encounterID = EJ_GetEncounterInfoByIndex(journalIndex)
				if encounterID and encounterID > 0 then
					EJ_SelectEncounter(encounterID)

					for index = 1, EJ_GetNumLoot() do
						C_EncounterJournal.GetLootInfoByIndex(index)
					end

					journalIndex = journalIndex + 1
				else
					break
				end
			end
		end
	else
		for _, info in next, C_EncounterJournal.GetEncountersOnMap(mapID) do
			local _, _, _, _, _, instanceID = EJ_GetEncounterInfo(info.encounterID)
			if pcall(EJ_SelectInstance, instanceID) then
				EJ_SelectEncounter(info.encounterID)

				for index = 1, EJ_GetNumLoot() do
					C_EncounterJournal.GetLootInfoByIndex(index)
				end
			end
		end
	end
end
