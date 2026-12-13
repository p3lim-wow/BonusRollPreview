local addonName, addon = ...

local HANDLE_BORDERS = {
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
}

local handleMixin = {}
function handleMixin:OnClick()
	self.Container:Toggle()
end

function handleMixin:UpdatePosition()
	self:ClearAllPoints()

	-- the handle sits on the edge of the bonus roll frame when collapsed,
	-- and on the far edge of the container when expanded
	local downwards = BonusRollPreviewDB.fillDirection == 'DOWN'
	if not self.Container:IsShown() then
		if downwards then
			self:SetPoint('TOP', BonusRollFrame, 'BOTTOM', 0, 2)
			self.Arrow:SetTexCoord(0, 0, 1/2, 0, 0, 1, 1/2, 1)
		else
			self:SetPoint('BOTTOM', BonusRollFrame, 'TOP', 0, -2)
			self.Arrow:SetTexCoord(1/2, 1, 0, 1, 1/2, 0, 0, 0)
		end
	else
		if downwards then
			self:SetPoint('BOTTOM', self.Container, 0, -14)
			self.Arrow:SetTexCoord(1/2, 1, 1, 1, 1/2, 0, 1, 0)
		else
			self:SetPoint('TOP', self.Container, 0, 14)
			self.Arrow:SetTexCoord(1, 0, 1/2, 0, 1, 1, 1/2, 1)
		end
	end

	self.UpperLeft:SetShown(not downwards)
	self.UpperMiddle:SetShown(not downwards)
	self.UpperRight:SetShown(not downwards)
	self.BottomLeft:SetShown(downwards)
	self.BottomMiddle:SetShown(downwards)
	self.BottomRight:SetShown(downwards)
end

function addon:CreateHandle(Container)
	local Handle = Mixin(CreateFrame('Button', addonName .. 'Handle', BonusRollFrame), handleMixin)
	Handle:SetSize(64, 16)
	Handle:SetScript('OnClick', Handle.OnClick)
	Handle:Hide()
	Handle.Container = Container

	local Background = Handle:CreateTexture('$parentBackground', 'BACKGROUND')
	Background:SetAllPoints()
	Background:SetColorTexture(0, 0, 0, 0.8)

	local Arrow = Handle:CreateTexture('$parentArrow', 'ARTWORK')
	Arrow:SetAllPoints()
	Arrow:SetTexture([[Interface\RaidFrame\RaidPanel-Toggle]])
	Handle.Arrow = Arrow

	for name, info in next, HANDLE_BORDERS do
		local Border = Handle:CreateTexture('$parent' .. name, 'BORDER')
		Border:SetSize(unpack(info.size))
		Border:SetPoint(unpack(info.point))
		Border:SetTexture([[Interface\RaidFrame\RaidPanel-]] .. name)

		if info.texCoord then
			Border:SetTexCoord(unpack(info.texCoord))
		end

		Handle[name] = Border
	end

	return Handle
end
