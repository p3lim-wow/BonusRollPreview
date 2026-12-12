local _, addon = ...

local LOOT_SPEC_CHANGED_MSG = ERR_LOOT_SPEC_CHANGED_S:gsub('%%s', '.+')

local CONTAINER_INSET = 6
local ROW_HEIGHT = 38
local ROW_SPACING = 2
local MAX_VISIBLE_ROWS = 8

local activeBonusRoll

local Container = CreateFrame('Frame', nil, BonusRollFrame, 'BackdropTemplate')
Container:SetWidth(BonusRollFrame:GetWidth())
Container:SetFrameLevel(BonusRollFrame:GetFrameLevel() - 2)
Container:SetBackdrop({
	bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
	edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
	tile = true,
	edgeSize = 16,
	tileSize = 16,
	insets = {left=4, right=4, top=4, bottom=4},
})
Container:SetBackdropColor(0, 0, 0, 0.8)
Container:Hide()

Container.journalItems = addon:T()

-- button to toggle the item list, it's hidden until there are items to show
local Handle = CreateFrame('Button', nil, BonusRollFrame)
Handle:SetSize(64, 16)
Handle:Hide()
Handle:SetScript('OnClick', function()
	Container:Toggle()
end)

local HandleBackground = Handle:CreateTexture(nil, 'BACKGROUND')
HandleBackground:SetAllPoints()
HandleBackground:SetColorTexture(0, 0, 0, 0.8)

local HandleArrow = Handle:CreateTexture(nil, 'ARTWORK')
HandleArrow:SetAllPoints()
HandleArrow:SetTexture([[Interface\RaidFrame\RaidPanel-Toggle]])
Handle.Arrow = HandleArrow

for name, info in next, {
	UpperLeft = {
		size = {24, 20},
		point = {'TOPLEFT', -4, 4},
		texCoord = {0, 1, 0, 0.8},
	},
	UpperMiddle = {
		size = {24, 12},
		point = {'TOP', 0, 4.5},
	},
	UpperRight = {
		size = {24, 20},
		point = {'TOPRIGHT', 4, 4},
		texCoord = {0, 1, 0, 0.8},
	},
	BottomLeft = {
		size = {24, 22},
		point = {'BOTTOMLEFT', -4, -6},
		texCoord = {0, 1, 0.1, 1},
	},
	BottomMiddle = {
		size = {24, 12},
		point = {'BOTTOM', 0, -9},
	},
	BottomRight = {
		size = {24, 22},
		point = {'BOTTOMRIGHT', 4, -6},
		texCoord = {0, 1, 0.1, 1},
	},
} do
	local Border = Handle:CreateTexture(nil, 'BORDER')
	Border:SetSize(unpack(info.size))
	Border:SetPoint(unpack(info.point))
	Border:SetTexture([[Interface\RaidFrame\RaidPanel-]] .. name)
	if info.texCoord then
		Border:SetTexCoord(unpack(info.texCoord))
	end

	Handle[name] = Border
end

local rowMixin = {}
function rowMixin:OnClick()
	HandleModifiedItemClick(self:GetElementData().itemInfo.link)
end

function rowMixin:OnEnter()
	local tooltip = addon:GetTooltip(self, 'ANCHOR_NONE')
	ContainerFrameItemButton_CalculateItemTooltipAnchors(self, tooltip)
	tooltip:SetHyperlink(self:GetElementData().itemInfo.link)
	tooltip:Show()

	self:RegisterEvent('MODIFIER_STATE_CHANGED')
	self:OnEvent()
end

function rowMixin:OnLeave()
	addon:HideTooltip()
	ResetCursor()

	self:UnregisterEvent('MODIFIER_STATE_CHANGED')
end

function rowMixin:OnEvent()
	if IsModifiedClick('COMPAREITEMS') or C_CVar.GetCVarBool('alwaysCompareItems') then
		addon:ShowShoppingTooltips()
	else
		addon:HideShoppingTooltips()
	end

	if IsModifiedClick('DRESSUP') then
		ShowInspectCursor()
	else
		ResetCursor()
	end
end

local function createRow(Row)
	Mixin(Row, rowMixin)
	Row:SetScript('OnClick', Row.OnClick)
	Row:SetScript('OnEnter', Row.OnEnter)
	Row:SetScript('OnLeave', Row.OnLeave)
	Row:SetScript('OnEvent', Row.OnEvent)

	local Icon = Row:CreateTexture(nil, 'BACKGROUND', nil, 0)
	Icon:SetPoint('TOPLEFT', 1, -1)
	Icon:SetSize(36, 36)
	Row.Icon = Icon

	local Background = Row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	Background:SetAllPoints()
	Background:SetTexture([[Interface\EncounterJournal\UI-EncounterJournalTextures]])
	Background:SetTexCoord(0.00195313, 0.62890625, 0.61816406, 0.66210938)
	Background:SetDesaturated(true)

	local Name = Row:CreateFontString(nil, 'ARTWORK', 'GameFontNormalMed3')
	Name:SetPoint('TOPLEFT', Icon, 'TOPRIGHT', 7, -4)
	Name:SetPoint('TOPRIGHT', -6, -4)
	Name:SetHeight(12)
	Name:SetJustifyH('LEFT')
	Row.Name = Name

	local Class = Row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	Class:SetPoint('BOTTOMRIGHT', -6, 5)
	Class:SetHeight(12)
	Class:SetJustifyH('RIGHT')
	Row.Class = Class

	local Slot = Row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	Slot:SetPoint('BOTTOMLEFT', Icon, 'BOTTOMRIGHT', 7, 4)
	Slot:SetPoint('BOTTOMRIGHT', Class, 'BOTTOMLEFT', -15, 0)
	Slot:SetHeight(12)
	Slot:SetJustifyH('LEFT')
	Row.Slot = Slot

	local Favorite = Row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	Favorite:SetPoint('BOTTOM', 0, 5)
	Favorite:SetHeight(12)
	Favorite:SetJustifyH('CENTER')
	Row.Favorite = Favorite
end

local function initializeRow(Row, elementData)
	if not Row.Icon then
		createRow(Row)
	end

	local itemInfo = elementData.itemInfo
	Row.Icon:SetTexture(itemInfo.icon)
	Row.Name:SetText(itemInfo.name)
	Row.Slot:SetText(itemInfo.slot)
	Row.Class:SetText(itemInfo.armorType)

	local showFavorite = addon.GetAvailableFavoriteProviders and BonusRollPreviewDB.favoriteAlert
	Row.Favorite:SetText(showFavorite and elementData.favoriteTag or '')
end

local dataProvider = CreateDataProvider()
dataProvider:SetSortComparator(function(a, b)
	-- favorites first, then by the order they were added
	if a.isFavorite ~= b.isFavorite then
		return a.isFavorite
	end

	return a.index < b.index
end)

local ScrollBox = CreateFrame('Frame', nil, Container, 'WowScrollBoxList')

local ScrollBar = CreateFrame('EventFrame', nil, Container, 'MinimalScrollBar')
ScrollBar:SetPoint('TOPRIGHT', -CONTAINER_INSET - 2, -CONTAINER_INSET - 4)
ScrollBar:SetPoint('BOTTOMRIGHT', -CONTAINER_INSET - 2, CONTAINER_INSET + 4)

local ScrollView = CreateScrollBoxListLinearView(0, 0, 0, 0, ROW_SPACING)
ScrollView:SetElementExtent(ROW_HEIGHT)
ScrollView:SetElementInitializer('Button', initializeRow)

ScrollUtil.InitScrollBoxListWithScrollBar(ScrollBox, ScrollBar, ScrollView)

-- only show the scrollbar when there are more rows than we can fit, and make room for it
local scrollBoxAnchorsWithBar = {
	CreateAnchor('TOPLEFT', Container, 'TOPLEFT', CONTAINER_INSET, -CONTAINER_INSET),
	CreateAnchor('BOTTOMRIGHT', ScrollBar, 'BOTTOMLEFT', -4, -4),
}
local scrollBoxAnchorsWithoutBar = {
	scrollBoxAnchorsWithBar[1],
	CreateAnchor('BOTTOMRIGHT', Container, 'BOTTOMRIGHT', -CONTAINER_INSET, CONTAINER_INSET),
}
ScrollUtil.AddManagedScrollBarVisibilityBehavior(ScrollBox, ScrollBar, scrollBoxAnchorsWithBar, scrollBoxAnchorsWithoutBar)

ScrollBox:SetDataProvider(dataProvider)

function Container:OnEvent(event, ...)
	if event == 'EJ_DIFFICULTY_UPDATE' then
		-- difficulty to track has updated, update filter and item list
		self:UnregisterSafeEvent(event)
		self:UpdateItemFilter()
		self:UpdateItems()
	elseif event == 'CHAT_MSG_SYSTEM' then
		-- check chat messages for player loot spec, as PLSU is broken in MoP Classic
		local message = ...
		if message:match(LOOT_SPEC_CHANGED_MSG) then
			self:StartEncounter()
		end
	elseif event == 'PLAYER_LOOT_SPEC_UPDATED' then
		-- we need to restart the entire encounter logic just in case the user
		-- has used the EncounterJournal before changing loot specializations.
		-- NOTE: this event seems to be broken in MoP Classic
		self:StartEncounter()
	elseif event == 'SPELL_CONFIRMATION_PROMPT' then
		local spellID, confirmType, _, _, currencyID, currencyCost, difficultyID, displayItemID, itemContext, treasureContextLevel = ...
		if confirmType ~= Enum.ConfirmationPromptUIType.BonusRoll then
			return
		end

		self:ResetItems()

		local instanceID, encounterID = addon:GetJournalInfoForSpellConfirmation(spellID)
		if encounterID then
			local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
			if currency.quantity >= currencyCost then
				self.difficultyID = difficultyID
				self.encounterID = encounterID
				self.instanceID = instanceID
				self.displayItemID = displayItemID and displayItemID ~= 0 and displayItemID or nil
				self.itemContext = itemContext
				self.treasureContextLevel = treasureContextLevel and treasureContextLevel > 0 and treasureContextLevel or nil

				activeBonusRoll = true

				if addon:IsRetail() then
					self:RegisterEvent('PLAYER_LOOT_SPEC_UPDATED')
				else
					self:RegisterEvent('CHAT_MSG_SYSTEM')
				end

				self:StartEncounter()
				self:SetExpanded(BonusRollPreviewDB.alwaysShow)
			end
		end
	elseif event == 'SPELL_CONFIRMATION_TIMEOUT' then
		self:UnregisterEvent('PLAYER_LOOT_SPEC_UPDATED')
		self:UnregisterEvent('CHAT_MSG_SYSTEM')

		activeBonusRoll = nil

		self:SetExpanded(false)
		self:ResetItems()
	elseif event == 'PLAYER_ENTERING_WORLD' then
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

				self:OnEvent('SPELL_CONFIRMATION_PROMPT', info.spellID, info.confirmType, nil, nil, info.currencyID, info.currencyCost, difficultyID or DifficultyUtil.ID.Raid25Normal, info.displayItemID, info.itemContext, info.treasureContextLevel)
			end
		end
	elseif event == 'PLAYER_LOGIN' then
		BonusRollFrame:HookScript('OnShow', function()
			self:UpdatePosition()
		end)

		hooksecurefunc('SetLootSpecialization',function(specID)
			if activeBonusRoll and specID == 0 then
				-- lootspec roundtrips to server, sadly PLAYER_LOOT_SPEC_UPDATED broken in 5.5.4
				C_Timer.After(1, function()
					self:StartEncounter()
				end)
			end
		end)
	end
end

Container:SetScript('OnEvent', Container.OnEvent)
Container:RegisterEvent('SPELL_CONFIRMATION_PROMPT')
Container:RegisterEvent('SPELL_CONFIRMATION_TIMEOUT')
Container:RegisterEvent('PLAYER_ENTERING_WORLD')
Container:RegisterEvent('PLAYER_LOGIN')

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

function Container:StartEncounter()
	-- start the encounter by selecting the encounter
	self:RegisterSafeEvent('EJ_DIFFICULTY_UPDATE')
	EJ_SelectInstance(self.instanceID)
	EJ_SetDifficulty(self.difficultyID) -- this will trigger EJ_DIFFICULTY_UPDATE
	EJ_SelectEncounter(self.encounterID) -- must be called last, otherwise breaks loot spec logic
end

function Container:AddItem(index, itemInfo)
	if not itemInfo then
		-- cache is still cold for some reason, this shouldn't happen
		return
	end

	if itemInfo.encounterID ~= self.encounterID then
		-- sometimes the API returns all loot for an entire instance, so we'll need to ignore
		-- items from other encounters
		return
	end

	if not itemInfo.link or itemInfo.link == '' then
		return
	end

	local shouldShow, favoriteTag = addon:ShouldShowItem(itemInfo.itemID)
	if not shouldShow then
		return
	end

	if favoriteTag then
		PlaySound(SOUNDKIT.LFG_REWARDS, 'SFX')
	end

	dataProvider:Insert({
		index = index,
		itemInfo = itemInfo,
		favoriteTag = favoriteTag,
		isFavorite = not not favoriteTag,
	})
end

function Container:ResetItems()
	dataProvider:Flush()
	ScrollBox:ScrollToBegin()
end

function Container:UpdateItems()
	self:ResetItems()
	self.journalItems:wipe()

	for index = 1, EJ_GetNumLoot() do
		local itemInfo = C_EncounterJournal.GetLootInfoByIndex(index)
		if itemInfo and itemInfo.encounterID == self.encounterID then
			itemInfo.index = index
			self.journalItems[itemInfo.name] = itemInfo
		end
	end

	if self.journalItems:count() > 0 then
		if self.displayItemID then
			local item = Item:CreateFromItemID(self.displayItemID)
			item:ContinueOnItemLoad(GenerateClosure(self.UpdateItemsFromDisplayItem, self))
			C_Timer.After(0.5, GenerateClosure(self.UpdateItemsFromDisplayItem, self)) -- TODO: deal with cache better than this
		else
			for _, itemInfo in next, self.journalItems do
				self:AddItem(itemInfo.index, itemInfo)
			end
		end
	end
end

local function stripPunchListName(text)
	text = text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
	text = text:sub(3)
	return text
end

function Container:UpdateItemsFromDisplayItem()
	local knockoutItems = {}
	local headerFound = false
	local bonusTooltip = C_TooltipInfo.GetItemByID(self.displayItemID, nil, self.itemContext, self.treasureContextLevel)
	for _, line in next, bonusTooltip.lines do
		if line.leftText == PUNCH_LIST_ITEM_CACHE_TOOLTIP then
			headerFound = true
		elseif headerFound then
			table.insert(knockoutItems, self.journalItems[stripPunchListName(line.leftText)])
		end
	end

	for index, itemInfo in next, knockoutItems do
		self:AddItem(index, itemInfo)
	end
end

function Container:UpdateItemFilter()
	local _, classID = UnitClassBase('player')
	local lootSpecialization = GetLootSpecialization() or 0
	if lootSpecialization == 0 then
		lootSpecialization = (C_SpecializationInfo.GetSpecializationInfo(C_SpecializationInfo.GetSpecialization() or 0)) or 0
	end

	EJ_SetLootFilter(classID, lootSpecialization)
end

function Container:RegisterSafeEvent(event)
	self:RegisterEvent(event)

	if EncounterJournal then
		-- if the EncounterJournal is loaded, prevent it from getting data and
		-- prevent our events from being triggered when we don't want to
		EncounterJournal:UnregisterEvent(event)
	end
end

function Container:UnregisterSafeEvent(event)
	self:UnregisterEvent(event)

	if EncounterJournal then
		-- if the EncounterJournal is loaded, let it have its events back
		EncounterJournal:RegisterEvent(event)
	end
end

function Container:UpdateHandlePosition()
	Handle:ClearAllPoints()

	local downwards = BonusRollPreviewDB.fillDirection == 'DOWN'
	if not self:IsShown() then
		if downwards then
			Handle:SetPoint('TOP', BonusRollFrame, 'BOTTOM', 0, 2)
			Handle.Arrow:SetTexCoord(0, 0, 1/2, 0, 0, 1, 1/2, 1)
		else
			Handle:SetPoint('BOTTOM', BonusRollFrame, 'TOP', 0, -2)
			Handle.Arrow:SetTexCoord(1/2, 1, 0, 1, 1/2, 0, 0, 0)
		end
	else
		if downwards then
			Handle:SetPoint('BOTTOM', self, 0, -14)
			Handle.Arrow:SetTexCoord(1/2, 1, 1, 1, 1/2, 0, 1, 0)
		else
			Handle:SetPoint('TOP', self, 0, 14)
			Handle.Arrow:SetTexCoord(1, 0, 1/2, 0, 1, 1, 1/2, 1)
		end
	end

	Handle.UpperLeft:SetShown(not downwards)
	Handle.UpperMiddle:SetShown(not downwards)
	Handle.UpperRight:SetShown(not downwards)
	Handle.BottomLeft:SetShown(downwards)
	Handle.BottomMiddle:SetShown(downwards)
	Handle.BottomRight:SetShown(downwards)
end

function Container:UpdatePosition()
	self:ClearAllPoints()
	if BonusRollPreviewDB.fillDirection == 'DOWN' then
		self:SetPoint('TOP', BonusRollFrame, 'BOTTOM')
	else
		self:SetPoint('BOTTOM', BonusRollFrame, 'TOP')
	end

	self:UpdateHandlePosition()
end

function Container:UpdateVisibility()
	local numItems = dataProvider:GetSize()
	if numItems > 0 then
		local numVisibleRows = math.min(numItems, MAX_VISIBLE_ROWS)
		self:SetHeight((CONTAINER_INSET * 2) + (numVisibleRows * ROW_HEIGHT) + ((numVisibleRows - 1) * ROW_SPACING))
	end

	-- the handle and list are only shown when there are items to show
	Handle:SetShown(numItems > 0)
	self:SetShown(numItems > 0 and self.isExpanded)
	self:UpdatePosition()
end

dataProvider:RegisterCallback(DataProviderMixin.Event.OnSizeChanged, Container.UpdateVisibility, Container)

function Container:SetExpanded(isExpanded)
	self.isExpanded = isExpanded
	self:UpdateVisibility()
end

function Container:Toggle()
	self:SetExpanded(not self.isExpanded)
end

function addon:UpdateContainerPosition()
	Container:UpdatePosition()
end
