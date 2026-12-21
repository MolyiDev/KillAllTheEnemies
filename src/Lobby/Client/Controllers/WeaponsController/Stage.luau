--!nonstrict
-- The middle of the screen: the picked gun's own model turning gently, its skins under it (skinStrip, every screen's),
-- and EXIT. The gun stands in the armoury (a room in the world only this client has, armoury) where the place has one,
-- floating over its plinth in its rarity's light; elsewhere (a story) on his stage (the art behind the gun, Showcase,
-- and a floor) in a viewport. The gun turns in as it or another look of it is picked, and turns once more round as it
-- is bought, raised or put on the back, the stage throwing one ring out of its middle (the room its burst). The hand
-- can take it and turn it (Turntable).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Parts = require(script.Parent.Parts)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)
local armoury = require(script.Parent.Parent.Parent.Utils.armoury)
local skinStrip = require(script.Parent.Parent.Parent.Utils.skinStrip)
local Turntable = require(script.Parent.Parent.Parent.Utils.turntable)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local GUNS = DataCore.Weapons.ById

-- His drawn rects in px at 1080, from the screen's top left.
local Layout = table.freeze({
	-- The stage: its middle and the two rings' diameters, the floor's middle and size.
	STAGE = Vector2.new(960, 500),
	OUTER = 600,
	INNER = 440,
	-- The art behind the gun when it is not his rings.
	SHOWCASE = 640,
	FLOOR = Vector2.new(960, 742),
	FLOOR_SIZE = Vector2.new(470, 84),
	-- The gun's box, round the middle of his gun, and the area over it that takes the hand.
	GUN = Vector2.new(960, 530),
	GUN_BOX = 470,
	-- In the armoury, round the same middle: the camera stands back until the gun's own size fills it.
	ROOM_GUN_BOX = 540,
	GRAB = Vector2.new(440, 300),
})

-- His stage's colours, sampled off the art.
local OUTER_RING = Color3.fromRGB(139, 111, 211)
local OUTER_TRANSPARENCY = 0.75
local INNER_RING_TRANSPARENCY = 0.72
local INNER_FILL_TRANSPARENCY = 0.96

local Timing = table.freeze({
	-- The second panel in, after the list: the stage drops in with its art, and the gun after it, as every screen's
	-- subject.
	STAGE_DELAY = ScreenMotion.PanelDelay(2),
	GUN_DELAY = ScreenMotion.PanelDelay(2) + ScreenMotion.Timing.SUBJECT_DELAY,
	-- The rings grow onto their size from this share of it.
	RINGS_FROM = 0.9,
	-- The gun's idle sway: degrees each way and seconds a swing.
	SWAY = 16,
	SWAY_PERIOD = 7,
	-- A gun coming on: it turns in from half way round, from a little smaller.
	TURN_IN = 0.6,
	TURN_IN_FROM = -150,
	GROW_FROM = 0.82,
	-- A gun bought, raised or put on the back: a whole turn, a pop, and one ring out of the stage.
	SPIN = 0.9,
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.58,
	POP = 0.12,
	BURST = 0.6,
	BURST_REACH = 90,
	GLOW = 0.6,
})

local Stage = {}

-- The middle of the gun on the stage, in his 1920 x 1080: Flight pours a purchase's Gems into it.
Stage.GUN_AT = Layout.GUN

-- How the armoury frames the gun and the pose the stage gives it, set as the stage is built.
local framing: armoury.TFraming? = nil

-- Whether the gun stands in the armoury: the place has one (a story has none, and draws it on his stage).
function Stage.HasRoom(): boolean
	return armoury.IsAvailable()
end

-- Takes the camera into the armoury as the screen opens, framing the gun where the stage stands it, and out as it
-- shuts. Whether it went in: false where there is none, and the world behind is blurred instead.
function Stage.SetInRoom(isIn: boolean): boolean
	if not isIn or not framing then
		armoury.Leave()
		return false
	end
	return armoury.Enter(framing)
end

-- A circle, or an ellipse, `size` px across: its outline and its fill.
local function round(name: string, size: Vector2, ring: Color3, ringFade: any, fill: Color3, fillFade: any): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = fill,
		BackgroundTransparency = fillFade,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({ Color = ring, Thickness = 1.5, Transparency = ringFade }),
	})
end

-- The gun in the armoury: the room frames it where the stage stands it and takes its pose from the stage each frame
-- (the turn as the viewport's camera swung the other way, the tip, the roll of his card's tilt and the hand's lean,
-- its size against its own), and is told which gun and look are on show and their rarity. Nothing of it is drawn on
-- the screen.
local function inRoom(
	state: Types.TWeaponsState,
	yaw: () -> number,
	grow: () -> number,
	accent: () -> Color3,
	turntable: Turntable.TTurntable
)
	local pose: armoury.TPose = { Yaw = 0, Tip = 0, Roll = 0, Grow = 1 }
	framing = {
		Scale = state.Scale,
		At = Layout.GUN,
		Box = Layout.ROOM_GUN_BOX,
		Pose = function(): armoury.TPose
			pose.Yaw = -yaw()
			pose.Tip = turntable.Tip()
			pose.Roll = -(GunPicture.CARD_TILT + turntable.Lean())
			pose.Grow = grow()
			return pose
		end,
	}
	vide.effect(function()
		local gunId, look = state.Selected(), state.Look()
		vide.untrack(function()
			armoury.Show(gunId, look)
		end)
	end)
	vide.effect(function()
		local color = accent()
		vide.untrack(function()
			armoury.SetAccent(color)
		end)
	end)
end

function Stage.Build(state: Types.TWeaponsState, actions: Types.TWeaponsActions, elapsed: () -> number): { Instance }
	-- The moment the gun on the stage last came on: the open, the pick of another, or of another look of it.
	local cameAt = derive(function(): number
		return math.max(state.ToggledAt() + Timing.GUN_DELAY, state.SelectedAt(), state.LookAt())
	end)
	local turnedIn = derive(function(): number
		if not state.IsOpen() then return 1 end
		return Progress(state.Now(), cameAt(), Timing.TURN_IN)
	end)
	-- The last purchase or level of the gun on show, and its colour.
	local paidAt = derive(function(): number
		local selected = state.Selected()
		local bought = if state.BoughtGun() == selected then state.BoughtAt() else -math.huge
		local raised = if state.UpgradedGun() == selected then state.UpgradedAt() else -math.huge
		return math.max(bought, raised)
	end)
	local isUpgrade = derive(function(): boolean
		return state.UpgradedGun() == state.Selected() and state.UpgradedAt() >= paidAt()
	end)
	-- When the gun on show last went on the back. Taking it off is the button's moment only.
	local wornAt = derive(function(): number
		local selected = state.Selected()
		if state.ShownFor() ~= selected or state.Shown() ~= selected then return -math.huge end
		return state.ShownAt()
	end)
	local isWorn = derive(function(): boolean
		return wornAt() > paidAt()
	end)
	local cheeredAt = derive(function(): number
		return math.max(paidAt(), wornAt())
	end)
	local spun = derive(function(): number
		return Progress(state.Now(), cheeredAt(), Timing.SPIN)
	end)
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	local hasLanded = derive(function(): boolean
		return state.Now() >= cheeredAt() and state.Now() < cheeredAt() + Timing.SPIN
	end)
	local burstColor = function(): Color3
		if isWorn() then return Palette.Green end
		return if isUpgrade() then Palette.Gold else Palette.Pink
	end
	vide.effect(function()
		if not hasLanded() then return end
		vide.untrack(function()
			strikePop(Timing.POP)
			armoury.Cheer(burstColor())
		end)
	end)

	local turntable = Turntable.Build({
		Clock = state.StageClock,
		Scale = state.Scale,
		IsActive = state.IsOpen,
		Reset = state.Selected,
		OnClick = armoury.Poke,
	}, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.GUN.X, Layout.GUN.Y),
		Size = UDim2.fromOffset(Layout.GRAB.X, Layout.GRAB.Y),
		ZIndex = 4,
	})
	-- The camera's swing, so the hand's turn goes the other way.
	local yaw = function(): number
		local sway = Timing.SWAY * math.sin(2 * math.pi * turntable.IdleClock() / Timing.SWAY_PERIOD)
		local turn = Timing.TURN_IN_FROM * (1 - Motion.Decelerate(turnedIn()))
		local spin = 360 * Motion.Decelerate(spun())
		return sway + turn + spin - turntable.Turn()
	end

	-- The gun's rarity, which its stage or room is lit in, and its size on the stage's scale.
	local accent = function(): Color3
		local gun = GUNS[state.Selected()]
		local rarity = if gun then Parts.RARITIES[gun.Rarity] else nil
		return if rarity then rarity.Accent else Palette.Pink
	end
	local grow = function(): number
		return Motion.Lerp(Timing.GROW_FROM, 1, Motion.Decelerate(turnedIn())) + pop() + turntable.Grown()
	end

	-- No way out but the tutorial's own while it runs: EXIT and the skins make room for GOOBER's line.
	local exitGone = derive(function(): number
		if lobbyGuide.IsOn() then return 1 end
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
	end)

	-- The gun's skins under it: every screen's strip (skinStrip).
	local strip = skinStrip.Build({
		MaxLooks = Parts.MAX_LOOKS,
		Skins = function()
			local selected = GUNS[state.Selected()]
			return if selected then selected.Skins else nil
		end,
		Look = state.Look,
		IsOwned = function(shownLook: number): boolean
			return Parts.OwnsLook(state, state.Selected(), shownLook)
		end,
		IsWorn = function(shownLook: number): boolean
			return Parts.HeldLook(state, state.Selected()) == shownLook
		end,
		-- A swatch the gun on show has no look for draws no gun (gun 0): hidden, it would still copy a model into its
		-- picture each time another gun is picked.
		Picture = function(isShown, spec, props, shownLook)
			return Parts.Gun(function(): number
				return if isShown() then state.Selected() else 0
			end, spec, props, shownLook)
		end,
		Pick = actions.PickLook,
		Wear = actions.Equip,
		Visible = function(): boolean
			return not lobbyGuide.IsOn()
		end,
		PlateDrop = Parts.Drop(state, elapsed, skinStrip.DELAYS.PLATE, ScreenMotion.Timing.PIECE_DROP),
		PlateFade = Parts.Faded(state, elapsed, skinStrip.DELAYS.PLATE),
		PlateLanded = Parts.Landed(state, elapsed, skinStrip.DELAYS.PLATE),
		SwatchAway = Parts.Away(state, elapsed, skinStrip.DELAYS.SWATCHES),
		Leaving = Parts.Leaving(state, elapsed),
		Lift = Parts.Lift(state, elapsed),
	})
	local exit = ExitButton.Build(exitGone, actions.Close)

	if Stage.HasRoom() then
		-- In the room the gun is at its own size and the camera fits it: it never grows in, only pops and swells in the
		-- hand.
		inRoom(state, yaw, function(): number
			return 1 + pop() + turntable.Grown()
		end, accent, turntable)
		return { turntable.Grab, strip, exit }
	end

	-- His stage, in a viewport: the art behind the gun, his rings and floor, the ring a purchase throws.
	local stageFade = Parts.Faded(state, elapsed, Timing.STAGE_DELAY)
	local stageIn = Parts.Since(state, elapsed, Timing.STAGE_DELAY, ScreenMotion.Timing.IN)
	local stageDrop = Parts.Drop(state, elapsed, Timing.STAGE_DELAY)
	local gunDrop = Parts.Drop(state, elapsed, Timing.GUN_DELAY, ScreenMotion.Timing.SUBJECT_DROP)
	local stageAt = function(at: Vector2): () -> UDim2
		return function(): UDim2
			return UDim2.fromOffset(at.X, at.Y + math.round(stageDrop()))
		end
	end
	local shown = function(alpha: number): () -> number
		return function(): number
			return alpha + (1 - alpha) * stageFade()
		end
	end

	local burst = derive(function(): number
		return Progress(state.Now(), cheeredAt(), Timing.BURST)
	end)
	local glow = derive(function(): number
		if state.Now() < cheeredAt() then return 0 end
		return Motion.Fade(state.Now(), cheeredAt(), Timing.GLOW)
	end)

	local look = Showcase.Looks.Weapons
	local isRings = look == "Rings"
	-- No floor of its own: the gun floats.
	local showcase, showcaseFront = Showcase.Build({
		Look = look,
		Diameter = Layout.SHOWCASE,
		Floor = Layout.FLOOR.Y - Layout.STAGE.Y,
		Accent = accent,
		Shown = function(): number
			return 1 - stageFade()
		end,
		CheeredAt = cheeredAt,
		IsActive = state.IsOpen,
	}, {
		Position = stageAt(Layout.STAGE),
	}, {
		Position = stageAt(Layout.STAGE),
		-- Over the gun.
		ZIndex = 3,
	})

	local stage = create("Frame")({
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = stageAt(Layout.STAGE),
		Size = UDim2.fromOffset(Layout.OUTER, Layout.OUTER),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return Motion.Lerp(Timing.RINGS_FROM, 1, Motion.Decelerate(stageIn()))
			end,
		}),
		if isRings
			then round(
				"Outer",
				Vector2.new(Layout.OUTER, Layout.OUTER),
				OUTER_RING,
				shown(OUTER_TRANSPARENCY),
				OUTER_RING,
				1
			)
			else nil,
		if isRings
			then round(
				"Inner",
				Vector2.new(Layout.INNER, Layout.INNER),
				Palette.Pink,
				shown(INNER_RING_TRANSPARENCY),
				Palette.Pink,
				function()
					local base = INNER_FILL_TRANSPARENCY + (1 - INNER_FILL_TRANSPARENCY) * stageFade()
					return base - 0.12 * glow()
				end
			)
			else nil,
		-- The one ring a purchase throws out of the stage's middle.
		create("Frame")({
			Name = "Burst",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local diameter = Layout.INNER + 2 * math.round(Timing.BURST_REACH * Motion.Out(burst()))
				return UDim2.fromOffset(diameter, diameter)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return burst() > 0 and burst() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = burstColor, Thickness = 3, Transparency = burst }),
		}),
	})

	-- His floor goes with his rings: every other look draws its own.
	local floor = create("Frame")({
		Name = "Floor",
		Visible = isRings,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = stageAt(Layout.FLOOR),
		Size = UDim2.fromOffset(Layout.FLOOR_SIZE.X, Layout.FLOOR_SIZE.Y),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return Motion.Lerp(Timing.RINGS_FROM, 1, Motion.Decelerate(stageIn()))
			end,
		}),
		create("ImageLabel")({
			Name = "Ellipse",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Icons.IMAGE,
			ImageRectOffset = Icons.FLOOR_OFFSET,
			ImageRectSize = Icons.FLOOR_SIZE,
			ImageColor3 = Palette.Pink,
			ImageTransparency = function()
				local base = Icons.FLOOR_TRANSPARENCY + (1 - Icons.FLOOR_TRANSPARENCY) * stageFade()
				return base - 0.3 * glow()
			end,
		}),
	})

	local gun = Parts.Gun(state.Selected, {
		Rotation = function(): number
			return GunPicture.CARD_TILT + turntable.Lean()
		end,
		Transparency = function()
			return math.max(stageFade(), 1 - Motion.Out(turnedIn()))
		end,
	}, {
		Name = "Gun",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.GUN.X, Layout.GUN.Y + math.round(gunDrop()))
		end,
		Size = UDim2.fromOffset(Layout.GUN_BOX, Layout.GUN_BOX),
		ZIndex = 2,
		create("UIScale")({
			Scale = function()
				return grow()
			end,
		}),
	}, state.Look)

	return { stage, floor, gun, turntable.Grab, strip, exit, showcase, showcaseFront }
end

return Stage
