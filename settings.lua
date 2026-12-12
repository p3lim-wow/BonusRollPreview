local addonName, addon = ...
local L = addon.L
local LEM = addon.LibEditMode

local DEFAULT_POSITION = {
	point = 'CENTER',
	x = 0,
	y = 0,
}

local settings = addon:T{
	{
		key = 'alwaysShow',
		type = 'toggle',
		title = L['Auto show'],
		tooltip = L['Always show the loot list'],
		default = false
	},
	{
		key = 'fillDirection',
		type = 'menu',
		title = L['Direction'],
		tooltip = L['Direction the loot list should appear'],
		default = 'UP',
		options = {
			{value = 'UP', label = L['Up']},
			{value = 'DOWN', label = L['Down']},
		},
	},
}

if addon.GetAvailableFavoriteProviders then
	local providers = addon:GetAvailableFavoriteProviders()
	if providers and #providers > 0 then
		local providerOptions = {
			{value = 'ANY', label = L['Any']},
		}

		for _, name in next, providers do
			table.insert(providerOptions, {
				value = name,
				label = name,
			})
		end

		settings:insert({
			key = 'favoriteProvider',
			type = 'menu',
			title = L['Favorites from'],
			tooltip = L['Select a Favorite Items provider'],
			default = 'ANY',
			options = providerOptions,
		})

		settings:insert({
			key = 'favoriteAlert',
			type = 'toggle',
			title = L['Favorite alert'],
			tooltip = L['Visual and Audio cue for favorited Items'],
			default = true,
			parent = 'favoriteProvider',
		})

		settings:insert({
			key = 'favoritesOnly',
			type = 'toggle',
			title = L['Only favorites'],
			tooltip = L['Filter preview to favorited items only'],
			default = false,
			parent = 'favoriteProvider',
		})
	end
end

addon:RegisterSettings('BonusRollPreviewDB', settings)
addon:RegisterSettingsSlash('/bonusrollpreview', '/brp')

function addon:OnLogin()
	if addon.GetAvailableFavoriteProviders then
		local providers = addon:GetAvailableFavoriteProviders()
		if #providers == 0 then
			BonusRollPreviewDB.favoritesOnly = false
		elseif not addon:HasFavoriteProvider(BonusRollPreviewDB.favoriteProvider) then
			BonusRollPreviewDB.favoriteProvider = 'ANY'
		end
	end
end

-- stand-in for BonusRollFrame that can be moved around in Edit Mode, it's hidden otherwise
local Anchor = CreateFrame('Frame', nil, UIParent)
Anchor:SetSize(BonusRollFrame:GetSize())
Anchor:SetClampedToScreen(true)
Anchor:Hide()

local Background = Anchor:CreateTexture(nil, 'BACKGROUND')
Background:SetAllPoints()
Background:SetTexture(BonusRollFrame.Background:GetTexture())
Background:SetTexCoord(BonusRollFrame.Background:GetTexCoord())

-- GroupLootContainer re-anchors BonusRollFrame every time its rolls change, put it back on our
-- anchor afterwards instead of replacing its methods, as that would taint the container layout
local isAnchoring
local function anchorBonusRollFrame()
	if not isAnchoring then
		isAnchoring = true
		BonusRollFrame:ClearAllPoints()
		BonusRollFrame:SetPoint('CENTER', Anchor)
		isAnchoring = false
	end
end

anchorBonusRollFrame()
hooksecurefunc(BonusRollFrame, 'SetPoint', anchorBonusRollFrame)

local function getLegacyPosition()
	-- position from before Edit Mode support, stored as {point, relativeTo, relativePoint, x, y}
	local anchor = BonusRollPreviewDB.anchor
	if anchor and anchor[1] == anchor[3] then
		return {
			point = anchor[1],
			x = anchor[4],
			y = anchor[5],
		}
	end
end

local function onPositionChanged(_, layoutName, point, x, y)
	BonusRollPreviewDB.position[layoutName] = {
		point = point,
		x = x,
		y = y,
	}
end

local function onEditModeEnter()
	Anchor:Show()
end

local function onEditModeExit()
	Anchor:Hide()
end

local function onEditModeLayout(layoutName)
	if not BonusRollPreviewDB.position[layoutName] then
		BonusRollPreviewDB.position[layoutName] = getLegacyPosition() or CopyTable(DEFAULT_POSITION)
	end

	local position = BonusRollPreviewDB.position[layoutName]
	Anchor:ClearAllPoints()
	Anchor:SetPoint(position.point, position.x, position.y)
end

local function onEditModeCreate(layoutName, _, sourceName)
	if sourceName and BonusRollPreviewDB.position[sourceName] then
		BonusRollPreviewDB.position[layoutName] = CopyTable(BonusRollPreviewDB.position[sourceName])
	end
end

local function onEditModeRename(oldLayoutName, newLayoutName)
	BonusRollPreviewDB.position[newLayoutName] = BonusRollPreviewDB.position[oldLayoutName]
	BonusRollPreviewDB.position[oldLayoutName] = nil
end

local function onEditModeDelete(layoutName)
	BonusRollPreviewDB.position[layoutName] = nil
end

function addon:OnLoad()
	-- LibEditMode can trigger callbacks as soon as they're registered, so we need to wait for the
	-- savedvariables to be available before we do so
	if not BonusRollPreviewDB then
		BonusRollPreviewDB = {}
	end

	if not BonusRollPreviewDB.position then
		BonusRollPreviewDB.position = {}
	end

	LEM:AddFrame(Anchor, onPositionChanged, DEFAULT_POSITION, C_AddOns.GetAddOnMetadata(addonName, 'Title'))
	LEM:RegisterCallback('enter', onEditModeEnter)
	LEM:RegisterCallback('exit', onEditModeExit)
	LEM:RegisterCallback('layout', onEditModeLayout)
	LEM:RegisterCallback('create', onEditModeCreate)
	LEM:RegisterCallback('rename', onEditModeRename)
	LEM:RegisterCallback('delete', onEditModeDelete)
end
