local addonName, addon = ...

local CONTAINER_INSET = 6
local ROW_HEIGHT = 38
local ROW_SPACING = 2
local MAX_VISIBLE_ROWS = 8

local Container = CreateFrame('Frame', addonName, BonusRollFrame, 'BackdropTemplate')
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

local Handle = addon:CreateHandle(Container)

local function hasItemData(itemInfo)
	return itemInfo.link and itemInfo.link ~= ''
end

local rowMixin = {}
function rowMixin:OnClick()
	local itemInfo = self:GetElementData().itemInfo
	if hasItemData(itemInfo) then
		HandleModifiedItemClick(itemInfo.link)
	end
end

function rowMixin:OnEnter()
	local itemInfo = self:GetElementData().itemInfo
	if not hasItemData(itemInfo) then
		return
	end

	local tooltip = addon:GetTooltip(self, 'ANCHOR_NONE')
	ContainerFrameItemButton_CalculateItemTooltipAnchors(self, tooltip)
	tooltip:SetHyperlink(itemInfo.link)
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
	if hasItemData(itemInfo) then
		Row.Icon:SetTexture(itemInfo.icon)
		Row.Name:SetText(itemInfo.name)
		Row.Slot:SetText(itemInfo.slot)
		Row.Class:SetText(itemInfo.armorType)
	else
		Row.Icon:SetTexture(QUESTION_MARK_ICON)
		Row.Name:SetText(RETRIEVING_ITEM_INFO)
		Row.Slot:SetText('')
		Row.Class:SetText('')
	end

	Row.Favorite:SetText(elementData.favoriteText or '')
end

local ScrollBox = CreateFrame('Frame', '$parentScrollBox', Container, 'WowScrollBoxList')

local ScrollBar = CreateFrame('EventFrame', '$parentScrollBar', Container, 'MinimalScrollBar')
ScrollBar:SetPoint('TOPRIGHT', -CONTAINER_INSET - 2, -CONTAINER_INSET - 4)
ScrollBar:SetPoint('BOTTOMRIGHT', -CONTAINER_INSET - 2, CONTAINER_INSET + 4)

local ScrollView = CreateScrollBoxListLinearView(0, 0, 0, 0, ROW_SPACING)
ScrollView:SetElementExtent(ROW_HEIGHT)
ScrollView:SetElementInitializer('Button', initializeRow)

ScrollUtil.InitScrollBoxListWithScrollBar(ScrollBox, ScrollBar, ScrollView)
ScrollUtil.AddManagedScrollBarVisibilityBehavior(ScrollBox, ScrollBar, {
	-- with scroll bar
	CreateAnchor('TOPLEFT', Container, 'TOPLEFT', CONTAINER_INSET, -CONTAINER_INSET),
	CreateAnchor('BOTTOMRIGHT', ScrollBar, 'BOTTOMLEFT', -4, -4),
}, {
	-- without scroll bar
	CreateAnchor('TOPLEFT', Container, 'TOPLEFT', CONTAINER_INSET, -CONTAINER_INSET),
	CreateAnchor('BOTTOMRIGHT', Container, 'BOTTOMRIGHT', -CONTAINER_INSET, CONTAINER_INSET),
})

local dataProvider = CreateDataProvider()

function Container:UpdatePosition()
	self:ClearAllPoints()
	if BonusRollPreviewDB.fillDirection == 'DOWN' then
		self:SetPoint('TOP', BonusRollFrame, 'BOTTOM')
	else
		self:SetPoint('BOTTOM', BonusRollFrame, 'TOP')
	end

	Handle:UpdatePosition()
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

function Container:SetExpanded(isExpanded)
	self.isExpanded = isExpanded
	self:UpdateVisibility()
end

function Container:Toggle()
	self:SetExpanded(not self.isExpanded)
end

function addon:AddItem(index, itemInfo, isFavorite, favoriteText)
	dataProvider:Insert({
		index = index,
		itemInfo = itemInfo,
		isFavorite = isFavorite,
		favoriteText = favoriteText,
	})
end

function addon:UpdateItem(itemInfo)
	dataProvider:ForEach(function(elementData)
		if elementData.itemInfo.itemID == itemInfo.itemID then
			elementData.itemInfo = itemInfo

			local Row = ScrollBox:FindFrame(elementData)
			if Row then
				initializeRow(Row, elementData)

				if Row:IsMouseMotionFocus() then
					-- show the tooltip we couldn't show before
					Row:OnEnter()
				end
			end
		end
	end)
end

function addon:ResetItems()
	dataProvider:Flush()
	ScrollBox:ScrollToBegin()
end

function addon:SetContainerExpanded(isExpanded)
	Container:SetExpanded(isExpanded)
end

function addon:UpdateContainerPosition()
	Container:UpdatePosition()
end

dataProvider:RegisterCallback(DataProviderMixin.Event.OnSizeChanged, Container.UpdateVisibility, Container)
dataProvider:SetSortComparator(function(a, b)
	-- favorites first, then by the order they were added
	if a.isFavorite ~= b.isFavorite then
		return a.isFavorite
	end

	return a.index < b.index
end)

ScrollBox:SetDataProvider(dataProvider)

BonusRollFrame:HookScript('OnShow', function()
	Container:UpdatePosition()
end)

addon:GetTooltip() -- create it early so other addons can skin it
