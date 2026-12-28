local addonName, addon = ...
local L = addon.L
local LEM = addon.LibEditMode

local DEFAULT_POSITION = {
	point = 'CENTER',
	x = 0,
	y = 0,
}

local DEFAULTS = {
	alwaysShow = false,
	fillDirection = 'UP',
	favoriteProvider = 'ANY',
	favoriteAlert = true,
	favoritesOnly = false,
}

local favoriteProviderOptions = {}
if addon.GetAvailableFavoriteProviders then
	local providers = addon:GetAvailableFavoriteProviders()
	if providers and #providers > 0 then
		table.insert(favoriteProviderOptions, {
			value = 'ANY',
			text = L['Any'],
		})

		for _, name in next, providers do
			table.insert(favoriteProviderOptions, {
				value = name,
				text = name,
			})
		end
	end
end

local hasFavoriteProviders = #favoriteProviderOptions > 0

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

-- the settings used to be in the interface options, point users to where they've moved, but don't
-- open Edit Mode for them as that would taint it
addon:RegisterSlash('/bonusrollpreview', '/brp', function()
	if addon:IsRetail() then
		addon:Print(L['Settings have moved to Edit Mode, type /editmode to open it.'])
	else
		-- there's no /editmode command in Classic
		addon:Print(L['Settings have moved to Edit Mode, open it from the game menu.'])
	end
end)

-- stand-in for BonusRollFrame that can be moved around in Edit Mode, it's hidden otherwise
local Anchor = CreateFrame('Frame', addonName .. 'Anchor', UIParent)
Anchor:SetSize(BonusRollFrame:GetSize())
Anchor:SetClampedToScreen(true)
Anchor:Hide()

local Background = Anchor:CreateTexture('$parentBackground', 'BACKGROUND')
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

	for key, value in next, DEFAULTS do
		if BonusRollPreviewDB[key] == nil then
			BonusRollPreviewDB[key] = value
		end
	end

	if type(BonusRollPreviewDB.position) ~= 'table' then
		BonusRollPreviewDB.position = {}
	end

	LEM:AddFrame(Anchor, onPositionChanged, DEFAULT_POSITION, C_AddOns.GetAddOnMetadata(addonName, 'Title'))
	LEM:RegisterCallback('enter', onEditModeEnter)
	LEM:RegisterCallback('exit', onEditModeExit)
	LEM:RegisterCallback('layout', onEditModeLayout)
	LEM:RegisterCallback('create', onEditModeCreate)
	LEM:RegisterCallback('rename', onEditModeRename)
	LEM:RegisterCallback('delete', onEditModeDelete)

	LEM:AddFrameSettings(Anchor, {
		{
			name = L['Auto show'],
			desc = L['Always show the loot list'],
			kind = LEM.SettingType.Checkbox,
			default = DEFAULTS.alwaysShow,
			get = function()
				return BonusRollPreviewDB.alwaysShow
			end,
			set = function(_, value)
				BonusRollPreviewDB.alwaysShow = value
			end,
		},
		{
			name = L['Direction'],
			desc = L['Direction the loot list should appear'],
			kind = LEM.SettingType.Dropdown,
			default = DEFAULTS.fillDirection,
			values = {
				{value = 'UP', text = L['Up']},
				{value = 'DOWN', text = L['Down']},
			},
			get = function()
				return BonusRollPreviewDB.fillDirection
			end,
			set = function(_, value)
				BonusRollPreviewDB.fillDirection = value
				addon:UpdateContainerPosition()
			end,
		},
		{
			name = L['Favorites from'],
			desc = L['Select a Favorite Items provider'],
			kind = LEM.SettingType.Dropdown,
			default = DEFAULTS.favoriteProvider,
			hidden = not hasFavoriteProviders,
			values = favoriteProviderOptions,
			get = function()
				return BonusRollPreviewDB.favoriteProvider
			end,
			set = function(_, value)
				BonusRollPreviewDB.favoriteProvider = value
			end,
		},
		{
			name = L['Favorite alert'],
			desc = L['Visual and Audio cue for favorited Items'],
			kind = LEM.SettingType.Checkbox,
			default = DEFAULTS.favoriteAlert,
			hidden = not hasFavoriteProviders,
			get = function()
				return BonusRollPreviewDB.favoriteAlert
			end,
			set = function(_, value)
				BonusRollPreviewDB.favoriteAlert = value
			end,
		},
		{
			name = L['Only favorites'],
			desc = L['Filter preview to favorited items only'],
			kind = LEM.SettingType.Checkbox,
			default = DEFAULTS.favoritesOnly,
			hidden = not hasFavoriteProviders,
			get = function()
				return BonusRollPreviewDB.favoritesOnly
			end,
			set = function(_, value)
				BonusRollPreviewDB.favoritesOnly = value
			end,
		},
	})
end
