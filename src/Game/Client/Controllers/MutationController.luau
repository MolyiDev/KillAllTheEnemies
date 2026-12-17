--!nonstrict
-- The Mutation Lab's part of a match on this player's screen: the shards a kill dropped for them (Mutation.EnergyDropped),
-- each popping out of the body and flying into a chip right of the money plate that counts it as it lands, and the
-- potions they drank as the run started (Mutation.Drunk), on a banner over the money plate. Built from his panel and
-- his flat tags.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
-- By the StarterPlayer path: the copy SettingsController writes.
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local ServerNetworkMutation = NetworkMeta.Server.Mutation
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Layout = table.freeze({
	DESIGN_HEIGHT = 1080,
	-- Right of his money plate (its right edge 1096, its middle 901), clear of the hotbar under it: the chip's left middle,
	-- so it punches out from the plate's side and never over it.
	CHIP = Vector2.new(1120, 902),
	-- The chip at its narrowest; a longer word (a boss's, a big count) widens it to the right. Its words start at
	-- CHIP_TEXT_X and stand CHIP_TEXT_END clear of its right edge, measured on a label CHIP_TEXT_ROOM wide.
	CHIP_SIZE = Vector2.new(250, 44),
	CHIP_TEXT_X = 48,
	CHIP_TEXT_END = 16,
	CHIP_TEXT_ROOM = 480,
	BOLT = 26,
	-- The picture's middle in from the chip's left: where a shard lands.
	CHIP_PICTURE_X = 26,
	CHIP_TEXT = 17,
	-- Over the money plate, under the middle of the view.
	BANNER_BOTTOM = 840,
	ROW = 64,
	-- Effects go two to a line; a potion of a boss's shards (three or four) takes this much more for its second line.
	EFFECT_LINE = 18,
	BANNER_WIDTH = 560,
	BOTTLE = 48,
	-- Room round a panel inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
})

local Timing = table.freeze({
	-- A chip stays this long after its last drop, then fades; another drop of the same kind within it counts up.
	CHIP = 2.6,
	CHIP_IN = 0.2,
	CHIP_OUT = 0.3,
	PUNCH = 0.25,
	-- The banner: in, held, out; its rows land one after another.
	BANNER = 5,
	BANNER_IN = 0.3,
	BANNER_OUT = 0.35,
	ROW_STAGGER = 0.18,
})

-- A shard's flight from its kill into the chip (UI.md 5j's recipe, as GemPayout throws Gems): it pops out of the body
-- against drag and hangs, then is pulled home on a bend, carrying on the way it was thrown before it turns. Distances
-- are design px at 1080.
local Flight = table.freeze({
	POOL = 24,
	-- Born this high over where the body died (its chest), thrown up give or take SPREAD degrees.
	LIFT = 2,
	SPREAD = 60,
	REACH_MIN = 70,
	REACH_MAX = 130,
	-- 1 - e^(-k t): half its reach in 0.09 s.
	DRAG = 8,
	HANG_MIN = 0.24,
	HANG_MAX = 0.36,
	PULL_MIN = 0.42,
	PULL_MAX = 0.56,
	-- Shards dropped together (a nuke's) land at least this far apart, so each tick is heard and seen.
	GAP = 0.08,
	-- The pull: how far it carries on along its throw, its bend as a share of the trip, and where its last control
	-- point stands back along the trip.
	CARRY = 90,
	BEND_MIN = 0.2,
	BEND_MAX = 0.45,
	HOME_SHARE = 0.35,
	-- Its size (the shard's own height) flying, popped in over BIRTH, white-hot over FLASH, drawn down to the chip's
	-- picture as it arrives; its spin in degrees a second, dying as e^(-SPIN_DECAY t).
	SIZE = 44,
	BIRTH = 0.14,
	FLASH = 0.18,
	SPIN = 540,
	SPIN_DECAY = 2.4,
	-- The streak behind it: the distance it covers in this long, up to MAX.
	STREAK_SECONDS = 0.05,
	STREAK_MAX = 90,
	STREAK_WIDTH = 0.3,
	STREAK_TRANSPARENCY = 0.25,
	-- A kill off the screen starts this far in from its edge.
	EDGE = 60,
})

local MutationController = {}

local scale = source(1)
-- Seconds on screen: it stands still while the chip and the banner are hidden (isUp), so a drop or a potion landing
-- under the upgrade cards waits for them to go instead of running out unseen.
local clock = 0
local now = source(clock)
local motionUntil = -math.huge
-- Sounds of drops and potions that landed while hidden, by name, played as the chip and the banner come back (voice).
local heldSounds: { [string]: boolean } = {}
-- The chip: the kind on it, how many in a row, the last drop's stamp and the first's.
local chipKind = source(0)
local chipCount = source(0)
local chipAt = source(-math.huge)
local chipStartedAt = source(-math.huge)
-- The banner: what was drunk ({ Recipe, Rarity }) and when.
local drunk = source({} :: { { Recipe: number, Rarity: number } })
local drunkAt = source(-math.huge)

-- A shard in the air: its kind, where its body died, its throw (a screen direction and reach in px), its spin's way,
-- its bend, the clock's stamps of its birth, hang and landing, where it hung (set once it turns home) and where it
-- was drawn last (for its streak).
type TShard = {
	IsLive: boolean,
	Type: number,
	Color: Color3,
	World: Vector3,
	Out: Vector2,
	Reach: number,
	Spin: number,
	Bend: number,
	BornAt: number,
	HangAt: number,
	LandAt: number,
	Hang: Vector2?,
	Last: Vector2?,
}
local shards: { TShard } = table.create(Flight.POOL)
local shardIcons: { ImageLabel } = table.create(Flight.POOL)
local shardStreaks: { Frame } = table.create(Flight.POOL)
-- How many are up (the Flights layer is on only while any is), and when the last one is due.
local flying = source(0)
local lastLandAt = -math.huge
local flightRandom = Random.new()
-- Drops told this frame, thrown together at the next step grouped by kind, so a blast's shards land a kind at a time
-- and the chip counts each kind up instead of turning to another on every landing.
local dropped: { { Type: number, At: Vector3 } } = {}
-- The design frame the chip is laid out in: where a shard lands is measured off it.
local root: Frame? = nil

local function stir(seconds: number)
	motionUntil = math.max(motionUntil, clock + seconds)
end

-- Drawn when the HUD is: the settings screen hides it as it hides the HUD, and so does a boss's intro (UiFade).
local function isUp(): boolean
	return not SettingsController.IsOpen() and UiFade.IsUp()
end

-- `name`'s sound now, or as the chip and the banner come back if hidden: a sound is heard with what it voices, once
-- however many drops landed meanwhile.
local function voice(name: string)
	if isUp() then
		SoundsCore.PlayUINamed("UI.Mutation", name)
	else
		heldSounds[name] = true
	end
end

local function rarityOf(rarity: number)
	for name, value in ERarities do
		if value == rarity then return Theme.Rarities[name] end
	end
	return Theme.Rarities.Common
end

-- A panel fading as a whole, body and all: the group stands MARGIN out round its holder, so the panel's glow and
-- brackets are not clipped. It is the panel's group for its whole life, never switched on for the way out (a group
-- made mid screen draws nothing for its first frames).
local function fading(shown: () -> number, panel: Frame): CanvasGroup
	return create("CanvasGroup")({
		Name = "Fade",
		Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
		Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		panel,
	})
end

local function chip(): Frame
	local shown = derive(function(): number
		local since = now() - chipAt()
		local first = now() - chipStartedAt()
		if since < 0 or since > Timing.CHIP then return 0 end
		return math.min(
			Motion.Decelerate(math.clamp(first / Timing.CHIP_IN, 0, 1)),
			(Timing.CHIP - since) / Timing.CHIP_OUT,
			1
		)
	end)
	local punch = derive(function(): number
		return 1 + 0.18 * (1 - Motion.Decelerate(Progress(now(), chipAt(), Timing.PUNCH)))
	end)
	local color = derive(function(): Color3
		local kind = DataCore.Shards.ById[chipKind()]
		return if kind then kind.Color else Palette.White
	end)
	-- The words' drawn width in design px: TextBounds is screen px under every UIScale above the label (the root's, the
	-- chip's punch), so it is read as a share of the label's own drawn width.
	local wordsWidth = source(0)
	local function measure(label: TextLabel)
		local drawn = label.AbsoluteSize.X
		if drawn <= 0 or label.TextBounds.X <= 0 then return end
		wordsWidth(math.ceil(label.TextBounds.X * Layout.CHIP_TEXT_ROOM / drawn))
	end

	return create("Frame")({
		Name = "EnergyChip",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.CHIP.X - math.round(24 * (1 - shown())), Layout.CHIP.Y)
		end,
		Size = function()
			local width = Layout.CHIP_TEXT_X + wordsWidth() + Layout.CHIP_TEXT_END
			return UDim2.fromOffset(math.max(Layout.CHIP_SIZE.X, width), Layout.CHIP_SIZE.Y)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return (0.85 + 0.15 * shown()) * punch()
			end,
		}),
		fading(
			shown,
			Components.Panel({ Glow = color, GlowTransparency = 0.6, HasInsetLine = false }, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(EIcons.Shard, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CHIP_PICTURE_X, Layout.CHIP_SIZE.Y / 2),
					Size = Components.PictureBox(Layout.BOLT),
					ImageColor3 = color,
					ZIndex = 3,
				}),
				create("TextLabel")({
					Position = UDim2.fromOffset(Layout.CHIP_TEXT_X, (Layout.CHIP_SIZE.Y - Layout.CHIP_TEXT) / 2),
					Size = UDim2.fromOffset(Layout.CHIP_TEXT_ROOM, Layout.CHIP_TEXT),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.CHIP_TEXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = color,
					Text = function()
						local kind = DataCore.Shards.ById[chipKind()]
						if not kind then return "" end
						local word = PotionsCore.ShardWord(kind)
						return `+{chipCount()} {word} {if chipCount() == 1 then "SHARD" else "SHARDS"}`
					end,
					vide.action(function(instance: Instance)
						local label = instance :: TextLabel
						label:GetPropertyChangedSignal("TextBounds"):Connect(function()
							measure(label)
						end)
						label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							measure(label)
						end)
					end),
					ZIndex = 3,
				}),
			})
		),
	})
end

-- A potion's effects as the banner words them, two to a line.
local function effectLines(entry: { Recipe: number, Rarity: number }): { string }
	local recipe = DataCore.Potions.ById[entry.Recipe]
	if not recipe then return {} end
	local effects = PotionsCore.Effects(recipe, entry.Rarity)
	local described = table.create(#effects)
	for index, effect in effects do
		described[index] = PotionsCore.Describe(effect)
	end

	return PotionsCore.TwoToALine(described)
end

-- A row's height for `lineCount` lines of effects: one in ROW, each further one EFFECT_LINE more.
local function rowHeight(lineCount: number): number
	return Layout.ROW + Layout.EFFECT_LINE * math.max(lineCount - 1, 0)
end

local function banner(): Frame
	local elapsed = derive(function(): number
		return math.min(now() - drunkAt(), Timing.BANNER)
	end)
	local shown = derive(function(): number
		local at = elapsed()
		if at >= Timing.BANNER then return 0 end
		local coming = Motion.Decelerate(math.clamp(at / Timing.BANNER_IN, 0, 1))
		local going = 1 - Motion.Accelerate(Progress(at, Timing.BANNER - Timing.BANNER_OUT, Timing.BANNER_OUT))
		return math.min(coming, going)
	end)
	-- Each row's effect lines, each row's top in the panel, and the panel's height under the last.
	local rowLines = derive(function(): { { string } }
		local list = {}
		for index, entry in drunk() do
			list[index] = effectLines(entry)
		end
		return list
	end)
	local tops = derive(function(): { number }
		local list = {}
		local at = 44
		for index, lines in rowLines() do
			list[index] = at
			at += rowHeight(#lines)
		end
		list[#list + 1] = at
		return list
	end)
	local height = derive(function(): number
		local list = tops()
		return list[#list] + 2
	end)

	return create("Frame")({
		Name = "Drunk",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.fromOffset(960, Layout.BANNER_BOTTOM + math.round(20 * (1 - shown())))
		end,
		Size = function()
			return UDim2.fromOffset(Layout.BANNER_WIDTH, height())
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return 0.9 + 0.1 * shown()
			end,
		}),
		fading(
			shown,
			Components.Panel({ Brackets = true, HasInsetLine = false }, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				create("TextLabel")({
					Position = UDim2.fromOffset(20, 14),
					Size = UDim2.new(1, -40, 0, 20),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = 20,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = Palette.Gold,
					Text = "POTIONS ACTIVE THIS MATCH",
					ZIndex = 3,
				}),
				vide.indexes(drunk, function(entry: () -> { Recipe: number, Rarity: number }, index: number)
					local landed = derive(function(): number
						return Motion.Decelerate(
							Progress(elapsed(), Timing.BANNER_IN + Timing.ROW_STAGGER * (index - 1), 0.3)
						)
					end)
					local look = derive(function()
						return rarityOf(entry().Rarity)
					end)
					local alpha = function(): number
						return 1 - landed()
					end
					local lines = derive(function(): { string }
						return rowLines()[index] or {}
					end)
					return create("Frame")({
						Name = `Row{index}`,
						Position = function()
							return UDim2.fromOffset(20 + math.round(30 * (1 - landed())), tops()[index] or 44)
						end,
						Size = function()
							return UDim2.new(1, -40, 0, rowHeight(#lines()) - 6)
						end,
						BackgroundTransparency = 1,
						ZIndex = 3,
						Components.Picture(EIcons.PotionBottle, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromOffset(Layout.BOTTLE / 2, (Layout.ROW - 6) / 2),
							Size = Components.PictureBox(Layout.BOTTLE),
							ImageColor3 = function()
								return look().Accent
							end,
							ImageTransparency = alpha,
						}),
						create("TextLabel")({
							Position = UDim2.fromOffset(Layout.BOTTLE + 14, 4),
							Size = UDim2.new(1, -Layout.BOTTLE - 14, 0, 20),
							BackgroundTransparency = 1,
							FontFace = Font.Display,
							TextSize = 20,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextColor3 = function()
								return look().Accent
							end,
							TextTransparency = alpha,
							Text = function()
								local recipe = DataCore.Potions.ById[entry().Recipe]
								return if recipe then `{string.upper(recipe.Name)}  ·  {look().Text}` else ""
							end,
						}),
						create("TextLabel")({
							Position = UDim2.fromOffset(Layout.BOTTLE + 14, 30),
							Size = function()
								return UDim2.new(1, -Layout.BOTTLE - 14, 0, rowHeight(#lines()) - 36)
							end,
							BackgroundTransparency = 1,
							FontFace = Font.DisplayBold,
							TextSize = 15,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextColor3 = Palette.White,
							TextTransparency = alpha,
							TextYAlignment = Enum.TextYAlignment.Top,
							LineHeight = Layout.EFFECT_LINE / 15,
							Text = function()
								return table.concat(lines(), "\n")
							end,
						}),
					})
				end),
			})
		),
	})
end

-- A shard of `shardId` arrives: the chip counts it, punched, and sounds. A chip up on another kind turns to this one in
-- place; only a chip that had gone comes in again.
local function land(shardId: number)
	local at = clock
	local isChipUp = at - chipAt() < Timing.CHIP
	local isStacking = isChipUp and chipKind() == shardId
	vide.batch(function()
		if not isStacking then
			chipKind(shardId)
			chipCount(0)
		end
		if not isChipUp then chipStartedAt(at) end
		chipCount(chipCount() + 1)
		chipAt(at)
	end)
	stir(Timing.CHIP + 0.1)
	voice("Soul")
end

-- Where `world` is on the screen, in px; a point behind the camera or off the screen is drawn on its side's edge, so
-- its shard still comes in from the way the kill was.
local function onScreen(camera: Camera, world: Vector3, viewport: Vector2, edge: number): Vector2
	local point = camera:WorldToViewportPoint(world)
	local at = Vector2.new(point.X, point.Y)
	if point.Z <= 0 then at = viewport - at end
	return Vector2.new(math.clamp(at.X, edge, viewport.X - edge), math.clamp(at.Y, edge, viewport.Y - edge))
end

local function cubic(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: number): Vector2
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

local function hideShard(index: number)
	shards[index].IsLive = false
	shardIcons[index].Visible = false
	shardStreaks[index].Visible = false
	flying(flying() - 1)
end

-- Throws a shard of `shardId` out of the body that died at `at`. With REWARD FLIGHTS off it lands at once; with every
-- slot up, the oldest lands to make room.
local function launch(shardId: number, at: Vector3)
	local kind = DataCore.Shards.ById[shardId]
	if not rewardFlights.IsShown or not kind then
		land(shardId)
		return
	end

	local slot, oldest = nil, nil
	for index, shard in shards do
		if not shard.IsLive then
			slot = index
			break
		end
		if not oldest or shard.LandAt < shards[oldest].LandAt then oldest = index end
	end
	if not slot then
		slot = oldest :: number
		local typeOut = shards[slot].Type
		hideShard(slot)
		land(typeOut)
	end

	local angle = math.rad(-90 + flightRandom:NextNumber(-Flight.SPREAD, Flight.SPREAD))
	local hangAt = clock + flightRandom:NextNumber(Flight.HANG_MIN, Flight.HANG_MAX)
	local landAt = math.max(hangAt + flightRandom:NextNumber(Flight.PULL_MIN, Flight.PULL_MAX), lastLandAt + Flight.GAP)
	lastLandAt = landAt
	local shard = shards[slot]
	shard.IsLive = true
	shard.Type = shardId
	shard.Color = kind.Color
	shard.World = at + Vector3.new(0, Flight.LIFT, 0)
	shard.Out = Vector2.new(math.cos(angle), math.sin(angle))
	shard.Reach = flightRandom:NextNumber(Flight.REACH_MIN, Flight.REACH_MAX)
	shard.Spin = if flightRandom:NextNumber() < 0.5 then Flight.SPIN else -Flight.SPIN
	shard.Bend = flightRandom:NextNumber(Flight.BEND_MIN, Flight.BEND_MAX)
	shard.BornAt = clock
	shard.HangAt = hangAt
	shard.LandAt = landAt
	shard.Hang = nil
	shard.Last = nil
	shardStreaks[slot].BackgroundColor3 = shard.Color
	flying(flying() + 1)
	stir(landAt - clock + 0.05)
end

-- Throws what dropped since the last step, the chip's own kind first (it carries on counting), then a kind at a time.
local function throwDropped()
	local showing = chipKind()
	table.sort(dropped, function(a, b)
		if a.Type == b.Type then return false end
		if a.Type == showing then return true end
		if b.Type == showing then return false end
		return a.Type < b.Type
	end)
	for _, drop in dropped do
		launch(drop.Type, drop.At)
	end
	table.clear(dropped)
end

-- Moves every shard in the air by the clock's `step`; one that is due lands.
local function stepFlights(step: number)
	if #dropped > 0 then throwDropped() end
	if flying() == 0 or not root then return end
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local unit = scale()
	local home = root.AbsolutePosition
		+ Vector2.new(Layout.CHIP.X + Layout.CHIP_PICTURE_X, Layout.CHIP.Y)
			* root.AbsoluteSize.Y
			/ Layout.DESIGN_HEIGHT
	local edge = Flight.EDGE * unit
	local flown = Flight.SIZE / Icons.PICTURE_SHARE * unit
	local arrived = Layout.BOLT / Flight.SIZE

	for index, shard in shards do
		if not shard.IsLive then continue end
		if clock >= shard.LandAt then
			local shardId = shard.Type
			hideShard(index)
			land(shardId)
			continue
		end

		local age = clock - shard.BornAt
		local reach = shard.Out * (shard.Reach * unit)
		local at: Vector2
		local size = 1
		if clock < shard.HangAt then
			at = onScreen(camera, shard.World, viewport, edge) + reach * (1 - math.exp(-Flight.DRAG * age))
		else
			local hang = shard.Hang
			if not hang then
				hang = onScreen(camera, shard.World, viewport, edge)
					+ reach * (1 - math.exp(-Flight.DRAG * (shard.HangAt - shard.BornAt)))
				shard.Hang = hang
			end
			local chord = home - hang
			local distance = math.max(chord.Magnitude, 1)
			local across = Vector2.new(-chord.Y, chord.X) / distance
			-- It bows the way it was already heading.
			local turn = if shard.Out.X * chord.Y - shard.Out.Y * chord.X >= 0 then 1 else -1
			local s = (clock - shard.HangAt) / (shard.LandAt - shard.HangAt)
			at = cubic(
				hang,
				hang + shard.Out * (Flight.CARRY * unit),
				home + (hang - home) * Flight.HOME_SHARE + across * (turn * distance * shard.Bend),
				home,
				s * s
			)
			if s > 0.5 then size = 1 - (1 - arrived) * (s - 0.5) / 0.5 end
		end
		if age < Flight.BIRTH then
			size *= Motion.OutBack(age / Flight.BIRTH)
		end

		local icon, streak = shardIcons[index], shardStreaks[index]
		local side = math.max(1, math.round(flown * size))
		icon.Position = UDim2.fromOffset(at.X, at.Y)
		icon.Size = UDim2.fromOffset(side, side)
		icon.Rotation = shard.Spin / Flight.SPIN_DECAY * (1 - math.exp(-Flight.SPIN_DECAY * age))
		-- White-hot, cooling to its colour: written until the first frame past the flash, then left.
		if age - step < Flight.FLASH then
			icon.ImageColor3 = Palette.White:Lerp(shard.Color, math.min(age / Flight.FLASH, 1))
		end
		icon.Visible = true

		-- The streak: the motion it has just made, centred half a streak back, since a frame turns about its middle.
		local last = shard.Last or at
		shard.Last = at
		local moved = at - last
		local length =
			math.min(moved.Magnitude / math.max(step, 1 / 240) * Flight.STREAK_SECONDS, Flight.STREAK_MAX * unit)
		if length > 2 then
			local heading = moved.Unit
			local middle = at - heading * (length / 2)
			streak.Position = UDim2.fromOffset(middle.X, middle.Y)
			streak.Size = UDim2.fromOffset(length, math.max(2, side * Flight.STREAK_WIDTH))
			streak.Rotation = math.deg(math.atan2(heading.Y, heading.X))
			streak.Visible = true
		else
			streak.Visible = false
		end
	end
end

-- The layer the shards fly on: a ScreenGui of its own, on only while one is up, since every write in a ScreenGui lays
-- out all of it again. Screen px with no inset, as the camera projects.
local function flights(): ScreenGui
	local picture = Icons.Pictures[EIcons.Shard]
	for index = 1, Flight.POOL do
		shards[index] = {
			IsLive = false,
			Type = 0,
			Color = Palette.White,
			World = Vector3.zero,
			Out = Vector2.zero,
			Reach = 0,
			Spin = 0,
			Bend = 0,
			BornAt = 0,
			HangAt = 0,
			LandAt = 0,
		}
		shardIcons[index] = create("ImageLabel")({
			Name = "Shard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = picture.Image,
			ImageRectOffset = picture.Offset,
			ImageRectSize = Icons.PICTURE_CELL_SIZE,
			ScaleType = Enum.ScaleType.Fit,
			Visible = false,
			ZIndex = 2,
		})
		shardStreaks[index] = create("Frame")({
			Name = "Streak",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 1,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			-- Solid at the shard, nothing at its tail.
			create("UIGradient")({ Transparency = NumberSequence.new(1, Flight.STREAK_TRANSPARENCY) }),
		})
	end

	return create("ScreenGui")({
		Name = "MutationFlights",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 3,
		Enabled = function()
			return flying() > 0 and isUp()
		end,
		shardStreaks,
		shardIcons,
	})
end

local function updateScale()
	scale(math.max(Workspace.CurrentCamera.ViewportSize.Y / Layout.DESIGN_HEIGHT, 0.01))
end

MutationController.OnStart = function()
	vide.mount(function()
		return create("ScreenGui")({
			Name = "Mutation",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 2,
			Enabled = isUp,
			UiFade.Group({
				create("Frame")({
					Name = "Root",
					vide.action(function(frame: Instance)
						root = frame :: Frame
					end),
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0),
					Size = function()
						return UDim2.fromOffset(1920, Layout.DESIGN_HEIGHT)
					end,
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = scale }),
					chip(),
					banner(),
				}),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))
	vide.mount(flights, LocalPlayer:WaitForChild("PlayerGui"))

	-- The clock runs only while a shard, the chip or the banner is up, and on screen.
	RunService.PreRender:Connect(frameLabel("MutationController", function(dt: number)
		if not isUp() then return end
		if next(heldSounds) then
			for name in heldSounds do
				SoundsCore.PlayUINamed("UI.Mutation", name)
			end
			table.clear(heldSounds)
		end
		if clock >= motionUntil then return end

		local step = math.min(dt, UiClock.MAX_STEP)
		clock += step
		now(clock)
		stepFlights(step)
	end))
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkMutation.EnergyDropped.On(function(shardId: number, at: Vector3)
	-- Hidden, nothing steps: it lands at once, and the chip waits for the HUD.
	if not isUp() then
		land(shardId)
		return
	end
	dropped[#dropped + 1] = { Type = shardId, At = at }
	stir(0.1)
end)

ServerNetworkMutation.Drunk.On(function(recipeIds: { number }, rarities: { number })
	local list = table.create(#recipeIds)
	for index, recipeId in recipeIds do
		list[index] = { Recipe = recipeId, Rarity = rarities[index] }
	end
	vide.batch(function()
		drunk(list)
		drunkAt(clock)
	end)
	stir(Timing.BANNER + 0.1)
	voice("Potions")
end)

return Ignis.Register(MutationController)
