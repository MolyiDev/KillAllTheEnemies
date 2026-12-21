-- A piece of equipment a boss dropped for this player (Equipment.Dropped, EquipmentDropsService), revealed (UI/Reveal):
-- it bursts out of its card on the boss bar once that has been struck WON, is named with what it does over the crosshair,
-- and flies into the body that now has it. Several wait their turn.
--
-- The fight may go on under it: the shade is behind the piece alone, and it takes no press.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local PieceCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PieceCard)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DropReveal = require(script.DropReveal)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment

local PIECES = DataCore.Equipment.ById
-- Over the HUD, under the upgrade pick and the settings.
local DISPLAY_ORDER = 2

local EquipmentDropController = {}

-- The pieces this player owns (Equipment.Sync), Id -> true, and the os.clock() each piece was last won here, for the
-- boss bar's drops.
EquipmentDropController.Owned = {} :: { [number]: boolean }
EquipmentDropController.WonAt = {} :: { [number]: number }
-- Where a piece's card stands on the boss bar now, by its Id (its middle, an AbsolutePosition), nil with none up: the
-- HUD's, which requires this one.
EquipmentDropController.CardAt = nil :: ((itemId: number) -> Vector2?)?

-- The boss that drops `items` has come: fetches what the reveal of each this player lacks is drawn from.
function EquipmentDropController.Warm(items: { TData.TEquipment })
	local pictures = {}
	for _, item in items do
		if EquipmentDropController.Owned[item.Id] then continue end
		table.insert(pictures, item.Icon)
		local white = PieceCard.WhiteOf(item)
		if white then table.insert(pictures, white) end
	end
	Reveal.Warm(pictures)
end

-- Drops still to show, oldest first, and whether one is up.
local queue: { number } = {}
local isShowing = false
local selfRoot: BasePart? = nil

-- Where the player's body is on the screen, as an AbsolutePosition (which counts from under Roblox's top bar): its foot in first person, or while it is out of view.
local function bodyAt(): Vector2
	local camera = Workspace.CurrentCamera
	local size = camera.ViewportSize
	local inset = GuiService:GetGuiInset()
	local low = Vector2.new(size.X / 2, size.Y * 0.88) - inset
	local root = selfRoot
	if not root then return low end
	local point, isSeen = camera:WorldToViewportPoint(root.Position)
	if not isSeen or (root.Position - camera.CFrame.Position).Magnitude < 3 then return low end

	return Vector2.new(point.X, point.Y) - inset
end

-- Shows the next drop, if one waits and none is up.
local function showNext()
	if isShowing or #queue == 0 then return end
	local itemId = table.remove(queue, 1) :: number
	local item = PIECES[itemId]
	if not item then
		showNext()
		return
	end
	isShowing = true

	local spec = DropReveal.SpecOf(item, function(): Vector2?
		return if EquipmentDropController.CardAt then EquipmentDropController.CardAt(itemId) else nil
	end, bodyAt)
	RevealScreen.Play(spec, DISPLAY_ORDER, function()
		isShowing = false
		showNext()
	end)
end

EquipmentDropController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end

EquipmentDropController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end

ServerNetworkEquipment.Dropped.On(function(itemId: number)
	if not PIECES[itemId] then return end
	EquipmentDropController.WonAt[itemId] = os.clock()
	table.insert(queue, itemId)
	showNext()
end)

ServerNetworkEquipment.Sync.On(function(ownedIds: { number }, equippedIds: { number })
	local owned = EquipmentDropController.Owned
	table.clear(owned)
	for _, itemId in ownedIds do
		owned[itemId] = true
	end

	-- The slots that hold none are 0.
	local worn = {}
	for _, itemId in equippedIds do
		local item = PIECES[itemId]
		if item then table.insert(worn, item) end
	end
	wornEquipment.Set(worn)
end)

return Ignis.Register(EquipmentDropController)
