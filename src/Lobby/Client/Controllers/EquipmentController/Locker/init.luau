-- The cosmetics locker (PlanCosmetics.md section 4, the classes screen's COSMETICS tab) over the dressing room's
-- avatar: the rail of body places on the left (Rail), the one panel on the right (Panel: slots, tabs, ITEMS, COLORS,
-- ADJUST, OUTFITS) and UNDO | REDO | RANDOM | RESET | FRONT under the avatar (StageBar), which stands between them
-- (EquipmentController eases it over). Drawn only on COSMETICS.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Panel = require(script.Panel)
local Parts = require(script.Parent.Parts)
local Rail = require(script.Rail)
local StageBar = require(script.StageBar)
local Types = require(script.Parent.Types)

local create = vide.create

local Locker = {}

-- `isUp`: whether the locker is on show. Its three parts are built one a turn before it is (Kept.Later): whole, they held
-- a phone's frame 0.7 s.
function Locker.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, isUp: () -> boolean): Frame
	-- Whether the player owns `look` (a piece's with the piece). Reads vide sources.
	local function owns(look: EquipmentCore.TLook): boolean
		return Parts.IsOwned(state, look.Id, true)
	end

	return create("Frame")({
		Name = "Locker",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		Kept.Later(function(): Instance
			return StageBar.Build(state, actions)
		end, isUp),
		Kept.Later(function(): Instance
			return Rail.Build(state, actions)
		end, isUp),
		Kept.Later(function(): Instance
			return Panel.Build(state, actions, owns, isUp)
		end, isUp),
	})
end

return Locker
