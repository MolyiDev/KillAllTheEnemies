-- The cosmetics locker (PlanCosmetics.md section 4, the classes screen's COSMETICS tab) over the dressing room's
-- avatar: the rail of body places on the left (Rail), the one panel on the right (Panel: slots, tabs, ITEMS, COLORS,
-- ADJUST, OUTFITS) and UNDO | REDO | RANDOM | RESET | FRONT under the avatar (StageBar), which stands between them
-- (EquipmentController eases it over). Drawn only on COSMETICS.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Panel = require(script.Panel)
local Parts = require(script.Parent.Parts)
local Rail = require(script.Rail)
local StageBar = require(script.StageBar)
local Types = require(script.Parent.Types)

local create = vide.create

local Locker = {}

function Locker.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	-- Whether the player owns `look` (a piece's with the piece). Reads vide sources.
	local function owns(look: EquipmentCore.TLook): boolean
		return Parts.IsOwned(state, look.Id, true)
	end

	return create("Frame")({
		Name = "Locker",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		StageBar.Build(state, actions),
		Rail.Build(state, actions),
		Panel.Build(state, actions, owns),
	})
end

return Locker
