--!nonstrict
-- The hotbar's slots after the gun's (AbilityController.Charges, AbilitiesCore.CHARGED_SLOT on): an ability bought at
-- the trader robot's stall in each, its copies stacked on it (xN), cast by its key (2 to 0), a tap, or a pad's RB for
-- the first. A slot is its ability (vide's values: the record is one entry, AtLevel's copy cached), so it slides to a
-- new place rather than its picture swapping. The row, the gun's slot with it, stays centred (UI.md, "the hotbar's
-- bought abilities").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local SlotFrame = require(script.Parent.SlotFrame)
local Types = require(script.Parent.Types)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local untrack = vide.untrack
local Palette = Theme.Palette

local Layout = table.freeze({
	-- A slot at its biggest, a little smaller than the gun's (156) and level with its middle, GAP between any two.
	SLOT = 128,
	GAP = 20,
	-- The whole row, the gun's slot in it, is never wider than this (design px): past it the bought slots shrink
	-- alike (eight or nine of them).
	WIDEST = 1200,
	KEY = 6,
	KEY_SIZE = 30,
	-- The picture's box as a share of the slot, one for every ability: each picture reaches 0.9 of its half along
	-- its long side (Assets/ui/rendered/abilities/zoom.py), so its content fills 0.78 of the slot, clear of the edge
	-- with room for the landing's punch. AbilityPicture.Zoom is the cards' (their room over the name band), never
	-- a square's: the Foam Cannon's 1.42 drew it past the slot.
	PICTURE = 0.78 / 0.9,
	-- The face inside the card's rim and edge (Components' GLOSS_RIM + CARD_EDGE), and its corner.
	FACE_INSET = 4,
	FACE_CORNER = 2,
	-- The copies' count lettered in the top right corner, its right edge COUNT_EDGE px in and its top COUNT_TOP down.
	COUNT_TEXT = 28,
	COUNT_EDGE = 10,
	COUNT_TOP = 6,
	HELD_OUTSET = 4,
})
-- The row opening and closing up, and a slot sliding to its new place: firm springs, so they slide over without a
-- wobble (one that wobbles drags its neighbours round with it).
local Spread = table.freeze({
	PERIOD = 0.3,
	DAMPING = 0.85,
})
-- Coming in and leaving: a loose spring whose overshoot is the punch. Told to go, a slot is kicked LIFT px up off its
-- line over LIFT_SECONDS as it shrinks, so it lifts before it drops away; it is kept LEAVE_SECONDS for that.
local Arrive = table.freeze({
	PERIOD = 0.39,
	DAMPING = 0.52,
	RISE = 26,
	GONE = 0.02,
	LIFT = 18,
	LIFT_SECONDS = 0.28,
	LEAVE_SECONDS = 0.5,
})
-- The row pushed: every slot standing in it (the gun's too) dips FLINCH px and settles over SECONDS as one comes or
-- goes, so it reads as shoved rather than re-laid out.
local Shove = table.freeze({
	FLINCH = 4,
	SECONDS = 0.22,
})
-- One flying in: FLY seconds from where it was set down, along an arc HIGH px over the line, growing from START to its
-- size; landed, the slot punches by LAND_PUNCH, flashes, lights from its floor and throws an echo of its frame ECHO px
-- out over LAND_SECONDS, its picture knocked KNOCK degrees and swinging home, a light crossing its face.
-- One handed over from the world (a vase let go of its model): HANDED_HIGH over the line, turning once as it goes, from its
-- model's size on the screen (HANDED_FIT of it, as a picture fills 0.9 of its box; HANDED_LEAST to HANDED_MOST slots'
-- pictures) down to its own.
local Got = table.freeze({
	FLY = 0.55,
	HIGH = 140,
	START = 0.45,
	SPIN = 220,
	HANDED_HIGH = 90,
	HANDED_TURN = 360,
	HANDED_FIT = 1 / 0.9,
	HANDED_LEAST = 0.6,
	HANDED_MOST = 4,
	LAND_SECONDS = 0.5,
	LAND_PUNCH = 0.24,
	LAND_FLASH = 0.85,
	ECHO = 24,
	ECHO_SECONDS = 0.42,
	KNOCK = 9,
})
-- A cast: the slot knocked DIP px down and back, flashing and lit from its floor; its key pressed in by KEY_PRESS; its
-- picture knocked KNOCK degrees; the picture cast thrown RISE px up out of it, growing by GROW and fading over SECONDS;
-- the next copy popping in from POP of its size.
local Used = table.freeze({
	SECONDS = 0.45,
	DIP = 10,
	FLASH = 0.7,
	LIGHT = 0.75,
	KEY_PRESS = 0.18,
	KNOCK = 12,
	RISE = 70,
	GROW = 0.6,
	POP = 0.3,
})
-- A stack's count knocked by LOSS as one is cast (a copy landing slams it in: Lettered).
local Count = table.freeze({
	LOSS = 0.22,
})
-- The gap before the next cast (AbilitiesCore.CHARGE_GAP), drawn on every slot as a square cooldown wipe clockwise from
-- twelve o'clock: the slot's face dark where the gap is still to run, a band of light BAND degrees wide trailing its
-- edge. Under the picture: the slab goes dark, the ability is held, not gone. Within SEAM degrees of a half's end the
-- half is drawn whole or not at all: there the gradient's edge lies on the clip's and the two disagree by a pixel.
local Gap = table.freeze({
	DARK = Color3.fromRGB(5, 6, 14),
	DARK_TRANSPARENCY = 0.22,
	BAND = Color3.fromRGB(255, 255, 255),
	BAND_TRANSPARENCY = 0.45,
	BAND_DEG = 24,
	SEAM = 2,
})
-- The longest of one coming in: its flight, then its landing's punch and echo.
local GOT_SECONDS = Got.FLY + math.max(Got.LAND_SECONDS, Got.ECHO_SECONDS)
-- A press refused: shaken this far each side over SECONDS.
local DENIED_SECONDS = 0.4
local JOLT = 7
-- Opaque for the first half of a gradient's axis and gone for the second: a half-plane whose edge turns about the
-- middle of what it is laid on as the gradient turns.
local STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})
-- The light from a slot's floor: full at the bottom, gone by the top.
local FLOOR_LIGHT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35, 0.75),
	NumberSequenceKeypoint.new(1, 0),
})

local Charges = {}

-- Seconds a copy is in the air to its slot.
Charges.FLY = Got.FLY

-- How many bought slots the row is laid out for, sprung as one comes or goes (not whole while it moves): what the gun's
-- slot and these both place themselves by, each its own spring on the same count, so they move as one.
function Charges.Spread(state: Types.THudState): () -> number
	return Hand.Spring(function(): number
		return #state.Charges.Abilities()
	end, Spread.PERIOD, Spread.DAMPING)
end

-- The dip (design px, down) of a slot standing in the row as it is pushed: Shove.FLINCH the moment the bought slots'
-- count changes, settled by Shove.SECONDS. Derived, so at rest it holds 0 and nothing reading it is run again.
function Charges.Flinch(state: Types.THudState): () -> number
	local count = derive(function(): number
		return #state.Charges.Abilities()
	end)
	local shovedAt = derive(function(): number
		count()
		return untrack(state.Now)
	end)
	local shove = derive(function(): number
		return Motion.Progress(state.Now(), shovedAt(), Shove.SECONDS)
	end)

	return function(): number
		return Shove.FLINCH * Motion.Bump(shove())
	end
end

-- A bought slot's side with the row laid out for `count` of them beside a gun's slot `gunSize` across.
local function sideOf(count: number, gunSize: number): number
	if count <= 0 then return Layout.SLOT end
	return math.min(Layout.SLOT, (Layout.WIDEST - gunSize - count * Layout.GAP) / count)
end

local function rowWidth(count: number, gunSize: number): number
	return gunSize + math.max(count, 0) * (Layout.GAP + sideOf(count, gunSize))
end

-- The gun's slot's middle off the screen's centre line, with the row laid out for `count`.
function Charges.GunOffset(count: number, gunSize: number): number
	return math.round(gunSize / 2 - rowWidth(count, gunSize) / 2)
end

-- Bought slot `index`'s middle off the screen's centre line, with the row laid out for `count`.
local function slotOffset(index: number, count: number, gunSize: number): number
	local side = sideOf(count, gunSize)
	return math.round(gunSize - rowWidth(count, gunSize) / 2 + index * Layout.GAP + (index - 0.5) * side)
end

-- Where `ability` stands in `list`, or nil.
local function indexOf(list: { TData.TAbility }, ability: TData.TAbility?): number?
	if not ability then return nil end
	for index, held in list do
		if held == ability then return index end
	end
	return nil
end

-- `ability`'s rendered picture (its TAbility.Icon), centred on its own middle; `props` place and size it.
local function picture(ability: () -> TData.TAbility?, props: { [any]: any }): ImageLabel
	return Components.Picture(function(): string?
		local current = ability()
		return if current then current.Icon else nil
	end, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		props,
	})
end

-- A layer the size of a slot's face, inside its rim and edge; `props` say how it is drawn.
local function faceLayer(props: { [any]: any }): Frame
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -2 * Layout.FACE_INSET, 1, -2 * Layout.FACE_INSET),
		BorderSizePixel = 0,
		props,
	})
end

-- One half of one layer of the gap's wipe (`isLeft`: which half of the face it shows): a copy of the whole face in
-- `color`, clipped to that half, whose stepped gradient turns to `rotation` (deg). `isEdged` false draws the copy flat,
-- with no edge on the seam.
local function sweepHalf(
	isLeft: boolean,
	color: Color3,
	rotation: () -> number,
	transparency: () -> number,
	isEdged: () -> boolean
): Frame
	return create("Frame")({
		Name = if isLeft then "Left" else "Right",
		Position = UDim2.fromScale(if isLeft then 0 else 0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		create("Frame")({
			Position = UDim2.fromScale(if isLeft then 0 else -1, 0),
			Size = UDim2.fromScale(2, 1),
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, Layout.FACE_CORNER) }),
			create("UIGradient")({
				Enabled = isEdged,
				Rotation = rotation,
				Transparency = STEP,
			}),
		}),
	})
end

-- One layer of the gap's wipe: the face covered from twelve o'clock counter-clockwise by `degrees`, so as `degrees`
-- runs down to 0 its edge sweeps clockwise and uncovers the face behind it. Each half's gradient is clamped into its
-- own range: the left half's edge turns 180 -> 0 as `degrees` runs 0 -> 180, the right half's 0 -> -180 after it.
local function sweepLayer(
	name: string,
	degrees: () -> number,
	color: Color3,
	transparency: () -> number,
	zIndex: number
): Frame
	local function leftRotation(): number
		return 180 - math.clamp(degrees(), 0, 180)
	end
	local function isLeftEdged(): boolean
		return degrees() < 180 - Gap.SEAM
	end
	local function rightRotation(): number
		return 180 - math.clamp(degrees(), 180, 360)
	end
	local function rightTransparency(): number
		return if degrees() <= 180 + Gap.SEAM then 1 else transparency()
	end
	local function isRightEdged(): boolean
		return degrees() < 360 - Gap.SEAM
	end

	return faceLayer({
		Name = name,
		ZIndex = zIndex,
		BackgroundTransparency = 1,
		Visible = function()
			return degrees() > Gap.SEAM
		end,
		sweepHalf(true, color, leftRotation, transparency, isLeftEdged),
		sweepHalf(false, color, rightRotation, rightTransparency, isRightEdged),
	})
end

-- What every slot reads of the row, worked out once for all of them: the gun's slot's middle and side first.
type TRow = {
	At: UDim2,
	GunSize: number,
	Spread: () -> number,
	-- The ability the last copy to come in was of, 0 to 1 through its flight in (1 with nowhere to fly from), and 0 to
	-- 1 through `seconds` of the landing after it, and when it landed.
	GotAbility: () -> TData.TAbility?,
	Flight: () -> number,
	Landing: (seconds: number) -> number,
	Landed: () -> number,
	LandedAt: () -> number,
	-- 0 to 1 through the last cast's gesture, whether it was its slot's last copy, and how much of the gap before the
	-- next is still to run (1 at the cast, 0 once it is over).
	Used: () -> number,
	UsedCloses: () -> boolean,
	Gap: () -> number,
	-- The ability the last refused press was on, and 0 to 1 through its shake.
	DeniedAbility: () -> TData.TAbility?,
	Denied: () -> number,
	Flinch: () -> number,
}

-- `ability`'s slot, standing at `index` in the row (vide's values: a source, as it slides) while `present`, its
-- middle off the gun's slot's as the row lays it out. Returns it and how long it is kept once it has gone.
local function slot(
	state: Types.THudState,
	actions: Types.TActions,
	ability: TData.TAbility,
	index: () -> number,
	present: () -> boolean,
	row: TRow
): (Frame, number)
	local charges = state.Charges
	local now = state.Now
	local at, gunSize = row.At, row.GunSize
	local accent = AbilityColumn.AccentOf(ability.Kind)

	local copies = derive(function(): number
		return charges.Counts()[index()] or 0
	end)
	-- Where it stands, slid there from where it stood: it moves with the row rather than its picture swapping.
	local slide = Hand.Spring(function(): number
		return index()
	end, Spread.PERIOD, Spread.DAMPING)

	-- Whether this slot is the one the last copy in came to, the one the last cast left from, and the one the last
	-- refused press was on.
	local isGot = function(): boolean
		return row.GotAbility() == ability
	end
	local isUsed = function(): boolean
		return charges.Used() == ability
	end
	local landing = function(seconds: number): number
		return if isGot() then row.Landing(seconds) else 1
	end
	local landed = function(): number
		return if isGot() then row.Landed() else 0
	end
	local landedAt = function(): number
		return if isGot() then row.LandedAt() else -math.huge
	end
	local used = function(): number
		return if isUsed() then row.Used() else 1
	end
	-- A copy in the air: the slot waits for it, empty when it brings the first, and counts it once it lands. Its last
	-- copy cast: the picture is the one thrown up out of it (ChargeCast), so the slot shows it no more.
	local isInAir = function(): boolean
		return isGot() and row.Flight() < 1
	end
	local held = derive(function(): TData.TAbility?
		if not present() then return nil end
		if isInAir() and copies() <= 1 then return nil end
		if isUsed() and row.Used() < 1 and row.UsedCloses() then return nil end
		return ability
	end)
	local shownCopies = derive(function(): number
		return copies() - (if isInAir() then 1 else 0)
	end)
	-- The light from its floor: a landing's or a cast's.
	local floorLight = function(): number
		local cast = 1 - used()
		return math.max(landed(), Used.LIGHT * cast * cast)
	end

	-- In the row, past 1 for a moment on the way in; told to go, it lifts off its line before it drops away.
	local presence = Hand.Spring(function(): number
		return if present() then 1 else 0
	end, Arrive.PERIOD, Arrive.DAMPING)
	local isDrawn = function(): boolean
		return presence() > Arrive.GONE
	end
	local leftAt = derive(function(): number
		if present() then return math.huge end
		return untrack(now)
	end)
	local leaving = derive(function(): number
		if present() then return 0 end
		return Motion.Progress(now(), leftAt(), Arrive.LIFT_SECONDS)
	end)
	local hand = Hand.React("Take")

	local card = Components.Card({
		Accent = accent,
		Tint = 0.45,
		GlowTransparency = function()
			return 0.65 - 0.5 * floorLight()
		end,
	}, {
		Name = `ChargeSlot{ability.Id}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SLOT, Layout.SLOT),
		Visible = isDrawn,
		Position = function()
			if not isDrawn() then return at end
			local rise = Arrive.RISE * (1 - presence())
			local dip = Used.DIP * Motion.Bump(used())
			local lift = Arrive.LIFT * Motion.Bump(leaving())
			local flinch = if present() and presence() > 0.9 then row.Flinch() else 0
			local jolt = if row.DeniedAbility() == ability
				then JOLT * Motion.Shake(row.Denied(), charges.DeniedAt())
				else 0
			local x = slotOffset(slide(), row.Spread(), gunSize)
			return at + UDim2.fromOffset(x + math.round(jolt), math.round(rise + dip + flinch - lift))
		end,
		create("UIScale")({
			Scale = function()
				if not isDrawn() then return 0 end
				local side = sideOf(row.Spread(), gunSize) / Layout.SLOT
				return side * math.max(presence(), 0) * (hand.Scale() + Got.LAND_PUNCH * landed())
			end,
		}),
		SlotFrame.Round(Layout.HELD_OUTSET, 0.09, { Name = "Held" }),
		SlotFrame.Round(function()
			return Layout.HELD_OUTSET + Got.ECHO * Motion.Decelerate(landing(Got.ECHO_SECONDS))
		end, function()
			return Motion.Lerp(0.25, 1, landing(Got.ECHO_SECONDS))
		end, {
			Name = "Echo",
			Visible = function()
				local t = landing(Got.ECHO_SECONDS)
				return t > 0 and t < 1
			end,
		}),
		faceLayer({
			Name = "FloorLight",
			BackgroundColor3 = accent,
			ZIndex = 1,
			Visible = function()
				return floorLight() > 0.01
			end,
			BackgroundTransparency = function()
				return 1 - floorLight()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, Layout.FACE_CORNER) }),
			create("UIGradient")({
				Rotation = 90,
				Transparency = FLOOR_LIGHT,
			}),
		}),
		sweepLayer(
			"GapBand",
			function()
				local gap = row.Gap()
				return if gap > 0 then math.min(gap * 360 + Gap.BAND_DEG, 360) else 0
			end,
			Gap.BAND,
			function()
				return 1 - (1 - Gap.BAND_TRANSPARENCY) * math.clamp(row.Gap() * 5, 0, 1)
			end,
			1
		),
		sweepLayer(
			"GapDark",
			function()
				return row.Gap() * 360
			end,
			Gap.DARK,
			function()
				return Gap.DARK_TRANSPARENCY
			end,
			2
		),
		picture(held, {
			Name = "Picture",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Layout.PICTURE, Layout.PICTURE),
			ZIndex = 3,
			ImageTransparency = function()
				return if held() then 0 else 1
			end,
			Rotation = function()
				return Used.KNOCK * Motion.Swing(used()) - Got.KNOCK * Motion.Swing(landing(Got.LAND_SECONDS))
			end,
			create("UIScale")({
				Scale = function()
					local pop = Used.POP + (1 - Used.POP) * Motion.Decelerate(used())
					return pop * (1 + 0.3 * landed() + 0.08 * hand.Rise())
				end,
			}),
		}),
		-- Lettered in its corner as the squad cards' count, slamming in as a copy lands; a cast knocks it.
		create("Frame")({
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -Layout.COUNT_EDGE, 0, Layout.COUNT_TOP),
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = function()
				return shownCopies() >= 2
			end,
			create("UIScale")({
				Scale = function()
					return 1 + (if row.UsedCloses() then 0 else Count.LOSS * Motion.Bump(used()))
				end,
			}),
			Lettered.Words({
				Text = function()
					return `x{shownCopies()}`
				end,
				Size = Layout.COUNT_TEXT,
				Color = accent,
				IsLeaning = true,
				Clock = now,
				SlamAt = landedAt,
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0),
				ZIndex = 6,
			}),
		}),
		Components.KeyBadge(
			function()
				local key = state.Keys.Charges[index()]
				return if key then key() else nil
			end,
			Layout.KEY_SIZE,
			{
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.KEY + Layout.KEY_SIZE / 2, Layout.KEY + Layout.KEY_SIZE / 2),
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 - Used.KEY_PRESS * Motion.Bump(used())
					end,
				}),
			},
			function()
				local key = state.PadKeys.Charges[index()]
				return if key then key() else nil
			end
		),
		Components.Sheen(function()
			local cast = used()
			if cast < 1 then return cast end
			return landing(Got.LAND_SECONDS)
		end, 4),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 4,
			BackgroundTransparency = function()
				local cast = 1 - used()
				return 1 - math.max(Got.LAND_FLASH * landed(), Used.FLASH * cast * cast, hand.Wash())
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		create("TextButton")({
			Name = "Press",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 7,
			Activated = function()
				if not untrack(present) then return end
				hand.Commit()
				actions.CastCharge(untrack(index))
			end,
			hand.Events,
		}),
	})

	return card, Arrive.LEAVE_SECONDS
end

-- The row's slots after the gun's, whose slot's middle is `at` and side `gunSize`: `state.Charges` drawn,
-- `actions.CastCharge` on a press or a tap.
function Charges.Build(state: Types.THudState, actions: Types.TActions, at: UDim2, gunSize: number): { Instance }
	local charges = state.Charges
	local now = state.Now

	local spread = Charges.Spread(state)
	-- What the last copy in, the last cast and the last refusal were on, as the slots stood then (the server's word on
	-- a cast comes after the press; the HUD sets the list before it stamps).
	local gotAbility = derive(function(): TData.TAbility?
		charges.GotAt()
		return untrack(function()
			return charges.Abilities()[charges.GotIndex()]
		end)
	end)
	local deniedAbility = derive(function(): TData.TAbility?
		charges.DeniedAt()
		return untrack(function()
			return charges.Abilities()[charges.DeniedIndex()]
		end)
	end)
	local usedCloses = derive(function(): boolean
		charges.UsedAt()
		return untrack(function()
			return (charges.Counts()[charges.UsedIndex()] or 0) <= 1
		end)
	end)
	-- Where the last cast left from, kept as it was then: the row closes up under its picture as it rises.
	local usedOffset = derive(function(): number
		charges.UsedAt()
		return untrack(function()
			return slotOffset(charges.UsedIndex(), spread(), gunSize)
		end)
	end)

	-- Seconds since one came and since one was cast, held once their gesture is over, the gap's share still to run
	-- and the refusal's share: each derived, so a step that does not move it redraws nothing here.
	local gotFor = derive(function(): number
		return math.min(now() - charges.GotAt(), GOT_SECONDS)
	end)
	local usedFor = derive(function(): number
		return math.min(now() - charges.UsedAt(), Used.SECONDS)
	end)
	local gap = derive(function(): number
		return 1 - Motion.Progress(now(), charges.UsedAt(), AbilitiesCore.CHARGE_GAP)
	end)
	local denied = derive(function(): number
		return Motion.Progress(now(), charges.DeniedAt(), DENIED_SECONDS)
	end)
	local flight = function(): number
		if not charges.From() then return 1 end
		return math.clamp(gotFor() / Got.FLY, 0, 1)
	end
	local landing = function(seconds: number): number
		local after = gotFor() - (if charges.From() then Got.FLY else 0)
		return math.clamp(after / seconds, 0, 1)
	end
	local usedShare = function(): number
		return math.clamp(usedFor() / Used.SECONDS, 0, 1)
	end
	local row: TRow = {
		At = at,
		GunSize = gunSize,
		Spread = spread,
		GotAbility = gotAbility,
		Flight = flight,
		Landing = landing,
		Landed = function(): number
			local t = landing(Got.LAND_SECONDS)
			if t <= 0 then return 0 end
			return (1 - t) * (1 - t)
		end,
		LandedAt = function(): number
			return charges.GotAt() + (if charges.From() then Got.FLY else 0)
		end,
		Used = usedShare,
		UsedCloses = usedCloses,
		Gap = gap,
		DeniedAbility = deniedAbility,
		Denied = denied,
		Flinch = Charges.Flinch(state),
	}

	local slots = create("Frame")({
		Name = "BoughtSlots",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		vide.values(charges.Abilities, function(ability: TData.TAbility, index: () -> number, present: () -> boolean)
			return slot(state, actions, ability, index, present, row)
		end),
	})

	-- The one just cast, thrown up out of its slot as it goes.
	local cast = picture(function()
		return charges.Used()
	end, {
		Name = "ChargeCast",
		Size = UDim2.fromOffset(Layout.SLOT * Layout.PICTURE, Layout.SLOT * Layout.PICTURE),
		ZIndex = 8,
		Visible = function()
			local t = usedShare()
			return t > 0 and t < 1
		end,
		Position = function()
			local rise = math.round(Used.RISE * Motion.Decelerate(usedShare()))
			return at + UDim2.fromOffset(usedOffset(), -rise)
		end,
		ImageTransparency = function()
			return Motion.Accelerate(usedShare())
		end,
		create("UIScale")({
			Scale = function()
				local side = sideOf(spread(), gunSize) / Layout.SLOT
				return side * (1 + Used.GROW * Motion.Decelerate(usedShare()))
			end,
		}),
	})

	-- The one in the air: its picture along an arc from where it was set down to its slot, spinning in; one handed over
	-- from the world starts as its model stood, and turns and shrinks only as it goes.
	local flying = picture(gotAbility, {
		Name = "ChargeFlight",
		Size = UDim2.fromOffset(Layout.SLOT * Layout.PICTURE, Layout.SLOT * Layout.PICTURE),
		ZIndex = 8,
		Visible = function()
			return flight() < 1
		end,
		Position = function()
			local index = indexOf(charges.Abilities(), gotAbility()) or charges.GotIndex()
			local to = at + UDim2.fromOffset(slotOffset(index, spread(), gunSize), 0)
			local from = charges.From()
			if not from then return to end
			local t = flight()
			local u = Motion.Accelerate(t)
			local high = if charges.FromSize() then Got.HANDED_HIGH else Got.HIGH
			local x = from.X.Offset + (to.X.Offset - from.X.Offset) * u
			local y = from.Y.Offset + (to.Y.Offset - from.Y.Offset) * u - high * 4 * t * (1 - t)
			return UDim2.new(to.X.Scale * u, x, to.Y.Scale * u, y)
		end,
		Rotation = function()
			if charges.FromSize() then return Got.HANDED_TURN * Motion.Accelerate(flight()) end
			return Got.SPIN * (1 - flight())
		end,
		create("UIScale")({
			Scale = function()
				local side = sideOf(spread(), gunSize) / Layout.SLOT
				local size = charges.FromSize()
				if not size then return side * (Got.START + (1 - Got.START) * Motion.Decelerate(flight())) end
				local start = size * Got.HANDED_FIT / (Layout.SLOT * Layout.PICTURE)
				start = math.clamp(start, Got.HANDED_LEAST, Got.HANDED_MOST)
				return start + (side - start) * Motion.Accelerate(flight())
			end,
		}),
	})

	return { slots, cast, flying }
end

return Charges
