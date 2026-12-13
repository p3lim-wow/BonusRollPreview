local addonName, addon = ...

local Buttons = CreateFrame('Frame', addonName .. 'SpecButtons', BonusRollFrame)
Buttons:SetPoint('LEFT', BonusRollFrame.SpecIcon, 4, 4)
Buttons:Hide()
Buttons:SetScript('OnShow', function()
	BonusRollFrame.SpecIcon:SetDesaturated(true)
end)
Buttons:SetScript('OnHide', function()
	BonusRollFrame.SpecIcon:SetDesaturated(false)
end)

local Zone = CreateFrame('Frame', addonName .. 'SpecZone', BonusRollFrame)
Zone:SetAllPoints(BonusRollFrame.SpecIcon)
Zone.tooltip = SELECT_LOOT_SPECIALIZATION

local function updateButtonsVisibility()
	if not Zone:IsMouseOver() and not Buttons:IsMouseOver() then
		Buttons:Hide()
	end
end

local buttonMixin = {}
function buttonMixin:OnClick()
	SetLootSpecialization(self:GetID())
	Buttons:Hide()
end

function buttonMixin:OnEnter()
	local tooltip = addon:GetTooltip(self, 'ANCHOR_TOPRIGHT')
	tooltip:AddLine(self.tooltip, 1, 1, 1)
	tooltip:Show()
end

function buttonMixin:OnLeave()
	addon:HideTooltip()

	-- the buttons take mouse focus from their parent, so the parent's OnLeave won't fire when
	-- the cursor leaves through one of them
	updateButtonsVisibility()
end

local function createButtons()
	local numSpecs = GetNumSpecializations()
	for index = 1, numSpecs do
		local specID, name, _, texture = C_SpecializationInfo.GetSpecializationInfo(index)

		local Button = Mixin(CreateFrame('Button', '$parentButton' .. index, Buttons), buttonMixin)
		Button:SetPoint('LEFT', index * 28, 0)
		Button:SetSize(22, 22)
		Button:SetScript('OnClick', Button.OnClick)
		Button:SetScript('OnEnter', Button.OnEnter)
		Button:SetScript('OnLeave', Button.OnLeave)
		Button:SetNormalTexture(texture)
		Button:SetHighlightTexture([[Interface\Minimap\UI-Minimap-ZoomButton-Highlight]])
		Button:SetID(specID)
		Button.tooltip = name

		local Border = Button:CreateTexture('$parentBorder', 'OVERLAY')
		Border:SetPoint('TOPLEFT', -6, 6)
		Border:SetSize(58, 58)
		Border:SetTexture([[Interface\Minimap\Minimap-TrackingBorder]])
	end

	local width, height = Zone:GetSize()
	Buttons:SetSize((numSpecs * 28) + width, height)
end

Zone:SetScript('OnEnter', function(self)
	buttonMixin.OnEnter(self)

	if not Buttons:IsShown() then
		if not self.initialized then
			createButtons()
			self.initialized = true
		end

		Buttons:Show()
	end
end)

Zone:SetScript('OnLeave', buttonMixin.OnLeave)
Buttons:SetScript('OnLeave', updateButtonsVisibility)

hooksecurefunc('BonusRollFrame_StartBonusRoll', function()
	-- need to force show the SpecIcon when the player has no chosen loot specialization
	local lootSpecialization = GetLootSpecialization()
	if not lootSpecialization or lootSpecialization == 0 then
		local specIndex = C_SpecializationInfo.GetSpecialization() or 0
		local specID, _, _, texture = C_SpecializationInfo.GetSpecializationInfo(specIndex)
		if specID then
			BonusRollFrame.SpecIcon:SetTexture(texture)
			BonusRollFrame.SpecIcon:Show()
			BonusRollFrame.SpecRing:Show()
		end
	end
end)
