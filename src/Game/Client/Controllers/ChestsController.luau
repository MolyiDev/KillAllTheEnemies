-- The run's chests that are no event's as this client draws them (ChestsService, ChestsCore): each chest its own model
-- (huntPieces, its opening by its grade: chestFx) under a stream of light up into the sky in its rarity's colour
-- (chestBeam), seen from across the map, with its price (or whose it is) over it and an OPEN prompt (PromptController).
-- A chest for sale strikes down out of the sky and comes up out of the floor, nudges now and then, flickers in its
-- last seconds and sinks unbought; bought, its Gold flies out of its buyer into it, it rattles and pops, its light
-- falling into it as its relic comes out (RelicsController). A boss's chest throws its player's Gold and Gems as it
-- pops. What it draws moves on the match's clock, so a stopped match holds it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local CoinsController = require(script.Parent.CoinsController)
local MatchController = require(script.Parent.MatchController)
local chestBeam = require(script.Parent.Parent.Utils.chestBeam)
local chestFx = require(script.Parent.Parent.Utils.chestFx)
local huntPieces = require(script.Parent.Parent.Utils.huntPieces)
local sceneProps = require(script.Parent.Parent.Utils.sceneProps)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local UiComponents = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local chestShapes = require(ReplicatedStorage.Shared.Utils.chestShapes)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local LocalPlayer = Players.LocalPlayer
local ServerNetworkChests = Network.Server.Chests
local ClientNetworkChests = Network.Client.Chests
local Models = ReplicatedStorage:WaitForChild("Models")

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Layout = ChestsCore.Tune
local UP = Vector3.yAxis
local TAU = 2 * math.pi
local EVENTS = "Events"

local Tune = table.freeze({
	-- A chest waiting nudges every NUDGE_MIN to NUDGE_MAX seconds, its knocks heard within NUDGE_HEARD studs of the
	-- camera, none within KNOCK_GAP real seconds of the last from any chest (chestFx's rattle keeps the same gap).
	NUDGE_MIN = 3.2,
	NUDGE_MAX = 6,
	NUDGE_HEARD = 70,
	KNOCK_GAP = 0.08,
	-- Bought: up to COINS coins (one more a grade) fly out of its buyer into its mouth over the first COIN_SPREAD of
	-- ChestsCore's COIN_SECONDS, each on an arc COIN_HIGH over the line, COIN_FLIGHT long, spinning COIN_SPIN turns a
	-- second; each landing climbs COIN_CLIMB in pitch.
	COINS = 9,
	COIN_SPREAD = 0.55,
	COIN_HIGH = 7,
	COIN_FLIGHT = 0.42,
	COIN_SPIN = 3,
	COIN_CLIMB = 0.05,
	-- The view's answer to a chest landing or popping near it: shaken by distance (full within SHAKE_NEAR, none past
	-- SHAKE_REACH), and a lens punch for its opener.
	LAND_SHAKE = 0.55,
	POP_SHAKE = 0.8,
	SHAKE_SECONDS = 0.35,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 90,
	SHAKE_ROUGHNESS = 0.35,
	POP_PUNCH = 2.5,
	POP_PUNCH_SECONDS = 0.35,
	-- Its tag shows while this player stands within TAG_NEAR studs of it (flat): farther than its prompt reaches
	-- (ChestsCore's REACH), so a buy is weighed on the way. It fades in and out at TAG_FADE a second, growing from
	-- TAG_FROM of its size, written in steps of TAG_STEP. It stands TAG_REACH_OVER studs (the Wooden Chest's round
	-- reach, grown with a bigger chest) up the screen from the chest's middle. Its words TAG_TEXT px (the seconds
	-- TAG_SECONDS) in a TAG_STROKE px outline, in a TAG_WIDTH by TAG_HEIGHT box.
	TAG_NEAR = 34,
	TAG_FADE = 7,
	TAG_FROM = 0.8,
	TAG_STEP = 0.1,
	TAG_REACH_OVER = 3.6,
	TAG_TEXT = 34,
	TAG_SECONDS = 24,
	TAG_STROKE = 2.5,
	TAG_WIDTH = 220,
	TAG_HEIGHT = 64,
	-- A refused press (not enough Gold) flashes its tag for this long.
	REFUSE_FLASH = 0.5,
	GEMS_LIFT = 1.4,
})

-- Its tag's outline, its price's grey while this player is short, and its warning red.
local OUTLINE = Color3.fromRGB(26, 20, 12)
local SHORT = Color3.fromRGB(176, 176, 182)
local WARN_RED = Color3.fromRGB(230, 60, 72)

-- A coin flying into a bought chest: shown once its turn comes (Start, chestClock).
type TCoinFlight = { Part: BasePart, From: Vector3, To: Vector3, Start: number, Pitch: number, IsOut: boolean }

type TShown = {
	Id: number,
	Grade: number,
	Round: number,
	Owner: Player?,
	Feet: Vector3,
	Piece: huntPieces.TChest,
	Beam: chestBeam.TBeam,
	Prompt: ProximityPrompt,
	-- Clock (chestClock) it sinks or opens itself at, whether its last seconds are warned, the clock it pops at (once
	-- opened) and its next nudge.
	EndsAt: number,
	IsWarned: boolean,
	PopsAt: number?,
	NudgeAt: number,
	IsRaised: boolean,
	IsPopped: boolean,
	IsGone: boolean,
	-- Who opened it, and what it throws them as it pops.
	Opener: Player?,
	Gold: number,
	Gems: number,
	-- Its tag's sources (its price worked out for this player's count of chests opened, PricedFor) and its unmount.
	Price: vide.Source<number>,
	PricedFor: number,
	IsShort: vide.Source<boolean>,
	Seconds: vide.Source<number>,
	Flash: vide.Source<number>,
	-- Which of its nudge's knocks is heard next (past the last: none due) and the clock its nudge started at.
	KnockNext: number,
	NudgeFrom: number,
	-- Clock its rarity's build sound starts at (nil: none due).
	BuildAt: number?,
	-- How far its tag is shown (0 to 1, in steps), and whether it is for anyone to open still.
	Shown: vide.Source<number>,
	ShownLevel: number,
	IsUp: boolean,
	FlashUntil: number,
	Unmount: () -> (),
	Connections: { RBXScriptConnection },
}

local ChestsController = {}

local shown: { [number]: TShown } = {}
local coinFlights: { TCoinFlight } = {}
local coinParts: { BasePart } = {}
local folder: Folder? = nil
local lastFrameAt = os.clock()
local chestClock = 0
-- This player's chests opened this run (their next prices).
local opened = 0
local random = Random.new()
local playerGui: PlayerGui? = nil
-- When a nudge's knock was last heard (os.clock), for KNOCK_GAP across every chest.
local lastKnockAt = -math.huge
local coinPoolsClink = SoundsCore.CreateVariantPools("Coin", "Clink", 4)
local coinPoolsBell = SoundsCore.CreateVariantPools("Coin", "Bell", 2)

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "Chests"
	made.Parent = Workspace
	folder = made
	return made
end

local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function play(group: string, name: string, at: Vector3, speed: number?)
	local _, sound = SoundsCore.PlayWorldNamed(group, name, at)
	if sound and speed then
		sound.PlaybackSpeed *= speed
	end
end

-- The view shaken by a blow at `at`, by distance.
local function shakeBy(at: Vector3, magnitude: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

local function mouthOf(chest: TShown): Vector3
	return huntPieces.MouthOf(chest.Piece)
end

-- What chest `chest` costs this player now, worked out again only once they opened another.
local function priceOf(chest: TShown): number
	if chest.PricedFor ~= opened then
		chest.PricedFor = opened
		chest.Price(ChestsCore.Price(chest.Round, chest.Grade, opened))
	end
	return chest.Price()
end

-- A coin to fly, out of the pool (the Wooden Chest's coin, or a plain disc until it is in the place).
local function takeCoin(): BasePart
	local part = table.remove(coinParts)
	if part then return part end
	local template = Models:FindFirstChild("Coin")
	local made: BasePart
	if template and template:IsA("BasePart") then
		made = template:Clone()
	else
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, 1.3, 1.3)
		disc.Color = Color3.fromRGB(255, 196, 40)
		disc.Material = Enum.Material.Neon
		made = disc
	end
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	return made
end

local function putCoin(part: BasePart)
	part.Parent = nil
	table.insert(coinParts, part)
end

-- Its Gold flying out of its buyer into its mouth, a coin at a time: none with the settings' REWARD FLIGHTS off.
local function throwCoins(chest: TShown, buyer: Player)
	if not rewardFlights.IsShown then return end
	local root = rootOf(buyer)
	if not root then return end
	local from = root.Position + UP
	local to = mouthOf(chest)
	local count = Tune.COINS + chest.Grade
	local spread = Layout.COIN_SECONDS * Tune.COIN_SPREAD
	for index = 1, count do
		table.insert(coinFlights, {
			Part = takeCoin(),
			From = from + Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0, 1), random:NextNumber(-1, 1)),
			To = to,
			Start = chestClock + spread * (index - 1) / math.max(count - 1, 1),
			Pitch = 1 + Tune.COIN_CLIMB * (index - 1),
			IsOut = false,
		})
	end
end

-- Each coin on its arc once its turn comes (hidden until then); landed, a clink a step higher than the last.
local function stepCoins()
	for index = #coinFlights, 1, -1 do
		local flight = coinFlights[index]
		local t = (chestClock - flight.Start) / Tune.COIN_FLIGHT
		if t < 0 then continue end
		if not flight.IsOut then
			flight.IsOut = true
			flight.Part.Parent = folderOf()
		end
		if t >= 1 then
			table.remove(coinFlights, index)
			putCoin(flight.Part)
			SoundsCore.PlayPooledRandom(coinPoolsClink, flight.To, flight.Pitch)
			SoundsCore.PlayPooledRandom(coinPoolsBell, flight.To, flight.Pitch, 0.6)
			continue
		end
		-- Thrown up off the body and dropped in, faster as it falls.
		local u = t * t * (3 - 2 * t)
		local at = flight.From:Lerp(flight.To, u) + UP * (4 * Tune.COIN_HIGH * t * (1 - t))
		local spin = CFrame.Angles(0, (chestClock - flight.Start) * Tune.COIN_SPIN * TAU, 0)
		flight.Part.CFrame = CFrame.new(at) * spin * CFrame.Angles(0, 0, math.pi / 2)
	end
end

-- Plain words over it in the house's display face with a dark outline, no plate (Survive a Million Monkeys' price
-- over a chest), fading with `chest.Shown`.
local function word(chest: TShown, order: number, size: number, text: () -> string, color: () -> Color3): TextLabel
	return create("TextLabel")({
		Name = "Word",
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = size,
		TextColor3 = color,
		TextTransparency = function()
			return 1 - chest.Shown()
		end,
		AutoLocalize = false,
		Text = text,
		create("UIStroke")({
			Color = OUTLINE,
			Thickness = Tune.TAG_STROKE,
			Transparency = function()
				return 1 - chest.Shown()
			end,
		}),
	})
end

-- Its tag: its price in Gold beside the coin (gold while this player can pay it, grey while not, flushing red as a
-- press is refused), or whose it is, and its seconds in its last ones. Never its rarity: the chest, its light and its
-- sounds tell that, and a player learns it by playing. It stands over the chest on the screen whatever the camera's
-- tilt: hung on the chest's middle, raised along the camera's up by the chest's round reach (StudsOffset is the
-- camera's), its foot there (SizeOffset), so a camera looking down never puts it on the chest.
local function mountTag(chest: TShown): () -> ()
	local owner = chest.Owner
	local gui = playerGui or LocalPlayer:WaitForChild("PlayerGui")
	local drawn = chest.Piece.Drawn
	local reach = Tune.TAG_REACH_OVER * drawn.Shape.Size / chestShapes("WoodenChest").Size
	return vide.mount(function()
		local priceRow: Instance
		if owner then
			priceRow = word(chest, 2, Tune.TAG_TEXT, function()
				return if owner == LocalPlayer then "YOURS" else string.upper(owner.DisplayName)
			end, function()
				return Palette.White
			end)
		else
			priceRow = create("Frame")({
				Name = "Price",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Tune.TAG_TEXT),
				BackgroundTransparency = 1,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
				UiComponents.Mark(EIcons.GoldCoin, Tune.TAG_TEXT, nil, {
					LayoutOrder = 1,
					ImageTransparency = function()
						return 1 - chest.Shown()
					end,
				}),
				word(chest, 2, Tune.TAG_TEXT, function()
					return tostring(chest.Price())
				end, function()
					local base = if chest.IsShort() then SHORT else Palette.Gold
					local flash = chest.Flash()
					return if flash > 0 then base:Lerp(WARN_RED, flash) else base
				end),
			})
		end
		return create("BillboardGui")({
			Name = `ChestTag{chest.Id}`,
			Adornee = chest.Beam.Anchor,
			ResetOnSpawn = false,
			AlwaysOnTop = true,
			LightInfluence = 0,
			Size = UDim2.fromOffset(Tune.TAG_WIDTH, Tune.TAG_HEIGHT),
			StudsOffsetWorldSpace = UP * (drawn.Height * 0.5),
			StudsOffset = Vector3.new(0, reach, 0),
			SizeOffset = Vector2.new(0, 0.5),
			Enabled = function()
				return chest.Shown() > 0
			end,
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				create("UIScale")({
					Scale = function()
						return Tune.TAG_FROM + (1 - Tune.TAG_FROM) * chest.Shown()
					end,
				}),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 0),
				}),
				word(chest, 1, Tune.TAG_SECONDS, function()
					local seconds = chest.Seconds()
					return if seconds > 0 then `{seconds}s` else ""
				end, function()
					return WARN_RED
				end),
				priceRow,
			}),
		})
	end, gui)
end

-- Its prompt at its mouth (a prompt on the floor loses its line of sight to the floor and flickers): OPEN and its price
-- (none on a boss's, only its player's).
local function newPrompt(chest: TShown): ProximityPrompt
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = UP * chest.Piece.Drawn.Shape.Mouth
	spot.Parent = chest.Beam.Anchor
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = ChestsCore.PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = "OPEN"
	prompt.ObjectText = if chest.Owner then "" else `{priceOf(chest)} GOLD`
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free (the pod's).
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = Layout.HOLD
	prompt.MaxActivationDistance = Layout.REACH
	prompt.RequiresLineOfSight = true
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = chest.Owner == nil or chest.Owner == LocalPlayer
	prompt.Parent = spot
	return prompt
end

-- A press of its prompt: opened at once when it is this player's or they can pay, else refused here with a word.
local function onTriggered(chest: TShown)
	if chest.Opener or chest.IsGone then return end
	if not chest.Owner and MatchController.Gold < priceOf(chest) then
		chest.FlashUntil = chestClock + Tune.REFUSE_FLASH
		DamageNumbersController.ShowWord(mouthOf(chest) + UP * 2, "NOT ENOUGH GOLD")
		play(EVENTS, "HuntTooFar", mouthOf(chest))
		cannotAfford("Chest")
		return
	end
	ClientNetworkChests.OpenChest.Fire(chest.Id)
end

-- Lets `chest` go at once: its model, light, tag and prompt.
local function release(chest: TShown)
	shown[chest.Id] = nil
	for _, connection in chest.Connections do
		connection:Disconnect()
	end
	chest.Unmount()
	sceneProps.Remove(chest.Beam.Anchor)
	sceneProps.Remove(chest.Piece.Drawn.Model)
	chestBeam.Destroy(chest.Beam)
	chest.Piece.Drawn.Model:Destroy()
end

-- It stops being for anyone to open: its prompt and tag go.
local function shut(chest: TShown)
	chest.Prompt.Enabled = false
	chest.IsUp = false
end

-- It pops: its light falls into it, its burst, the view's answer, and a boss's Gold and Gems thrown to its player.
local function pop(chest: TShown)
	chest.IsPopped = true
	huntPieces.Open(chest.Piece, chestClock)
	chestBeam.Collapse(chest.Beam, chestClock)
	local mouth = mouthOf(chest)
	local grade = huntPieces.GradeOf(chest.Piece)
	play(EVENTS, grade.OpenCue, mouth)
	shakeBy(chest.Feet, Tune.POP_SHAKE * grade.Shake)
	local opener = chest.Opener
	if opener == LocalPlayer then fovPunch.Punch(Tune.POP_PUNCH + grade.Punch, Tune.POP_PUNCH_SECONDS) end
	if not opener then return end
	if chest.Gold > 0 then CoinsController.Throw(mouth, chest.Gold, false, "Fountain", opener) end
	if chest.Gems > 0 then CoinsController.Throw(mouth, chest.Gems, true, "Fountain", opener) end
	if opener ~= LocalPlayer then return end
	if chest.Gold > 0 then DamageNumbersController.ShowGold(mouth, chest.Gold) end
	if chest.Gems > 0 then DamageNumbersController.ShowGems(mouth + UP * Tune.GEMS_LIFT, chest.Gems) end
end

-- A nudge's knocks, each heard as its lid lands.
local function stepKnocks(chest: TShown, clock: number)
	local landsAt = huntPieces.NUDGE_LANDS[chest.KnockNext]
	if not landsAt or clock < chest.NudgeFrom + landsAt then return end
	chest.KnockNext += 1
	local camera = Workspace.CurrentCamera
	local real = os.clock()
	if not camera or real - lastKnockAt < Tune.KNOCK_GAP then return end
	if (camera.CFrame.Position - chest.Feet).Magnitude >= Tune.NUDGE_HEARD then return end
	lastKnockAt = real
	play(EVENTS, huntPieces.GradeOf(chest.Piece).KnockCue, mouthOf(chest))
end

-- Waiting to be opened: a nudge now and then, its last seconds warned, its price and whether this player can pay it,
-- and a refused press's flash.
local function stepWaiting(chest: TShown, clock: number)
	if chest.IsRaised and clock >= chest.NudgeAt then
		chest.NudgeAt = clock + random:NextNumber(Tune.NUDGE_MIN, Tune.NUDGE_MAX)
		huntPieces.Nudge(chest.Piece, clock)
		chest.NudgeFrom = clock
		chest.KnockNext = 1
	end
	stepKnocks(chest, clock)

	local left = chest.EndsAt - clock
	if not chest.Owner and left <= Layout.WARN and not chest.IsWarned then
		chest.IsWarned = true
		chestBeam.Warn(chest.Beam, clock, chest.EndsAt)
	end
	local seconds = if chest.IsWarned then math.max(math.ceil(left), 0) else 0
	if chest.Seconds() ~= seconds then chest.Seconds(seconds) end
	if not chest.Owner then
		local shownPrice = chest.Price()
		local price = priceOf(chest)
		if price ~= shownPrice then chest.Prompt.ObjectText = `{price} GOLD` end
		local isShort = MatchController.Gold < price
		if chest.IsShort() ~= isShort then chest.IsShort(isShort) end
	end
	local flash = if clock < chest.FlashUntil then 0.5 + 0.5 * math.cos((chest.FlashUntil - clock) * 30) else 0
	local flashStep = math.round(flash * 10) / 10
	if chest.Flash() ~= flashStep then chest.Flash(flashStep) end
end

-- Its tag fading in while this player (standing at `root`) is near it and it is theirs to open, out otherwise.
local function stepTag(chest: TShown, dt: number, root: BasePart?)
	local isNear = false
	if chest.IsUp and chest.IsRaised and root then
		local away = root.Position - chest.Feet
		isNear = away.X * away.X + away.Z * away.Z < Tune.TAG_NEAR * Tune.TAG_NEAR
	end
	local target = if isNear then 1 else 0
	local level = chest.ShownLevel + math.clamp(target - chest.ShownLevel, -Tune.TAG_FADE * dt, Tune.TAG_FADE * dt)
	chest.ShownLevel = level
	local shownStep = math.round(level / Tune.TAG_STEP) * Tune.TAG_STEP
	if chest.Shown() ~= shownStep then chest.Shown(shownStep) end
end

-- One frame of `chest` in `view`, this player at `root`. Returns false once it is gone (its owner lets it go).
local function stepChest(chest: TShown, dt: number, view: chestBeam.TView, root: BasePart?): boolean
	local clock = chestClock
	local isStanding, isLanding = chestBeam.Step(chest.Beam, clock, dt, view)
	if isLanding then
		huntPieces.Raise(chest.Piece, false)
		chest.IsRaised = true
		chest.NudgeAt = clock + random:NextNumber(Tune.NUDGE_MIN, Tune.NUDGE_MAX)
		play(EVENTS, "SiegePrize", chest.Feet + UP * 2, 0.9 + 0.08 * chest.Grade)
		play(EVENTS, "HuntChestRise", chest.Feet)
		shakeBy(chest.Feet, Tune.LAND_SHAKE * (1 + 0.25 * (chest.Grade - 1)))
	end

	local popsAt = chest.PopsAt
	if popsAt and not chest.IsPopped and clock >= popsAt then pop(chest) end
	if not chest.Opener and not chest.IsGone then stepWaiting(chest, clock) end
	-- Its rarity's build under its rattle, timed so its beat lands on the pop (chestFx's BuildCue).
	local buildAt = chest.BuildAt
	if buildAt and clock >= buildAt then
		chest.BuildAt = nil
		play(EVENTS, huntPieces.GradeOf(chest.Piece).BuildCue, mouthOf(chest))
	end
	stepTag(chest, dt, root)

	local isPiece, isSinkStart = huntPieces.StepChest(chest.Piece, clock, dt)
	if isSinkStart then play(EVENTS, "HuntChestSink", chest.Feet) end
	return isStanding or isPiece
end

ServerNetworkChests.ChestPlaced.On(
	function(
		id: number,
		grade: number,
		round: number,
		owner: Player?,
		feet: Vector3,
		yaw: number,
		left: number,
		isNew: boolean
	)
		local existing = shown[id]
		if existing then release(existing) end
		local name = ChestsCore.NAMES[grade] or ChestsCore.NAMES[1]
		local turn = CFrame.Angles(0, yaw, 0)
		local piece = huntPieces.NewChest(id, feet, turn, folderOf(), name)
		local mouth = chestShapes(name).Mouth
		local beam = chestBeam.New(grade, feet, mouth, folderOf(), chestClock, isNew)
		local chest: TShown = {
			Id = id,
			Grade = grade,
			Round = round,
			Owner = owner,
			Feet = feet,
			Piece = piece,
			Beam = beam,
			Prompt = nil :: any,
			EndsAt = chestClock + left,
			IsWarned = false,
			PopsAt = nil,
			NudgeAt = math.huge,
			IsRaised = not isNew,
			IsPopped = false,
			IsGone = false,
			Opener = nil,
			Gold = 0,
			Gems = 0,
			Price = source(0),
			PricedFor = -1,
			IsShort = source(false),
			Seconds = source(0),
			Flash = source(0),
			Shown = source(0),
			ShownLevel = 0,
			BuildAt = nil,
			KnockNext = #huntPieces.NUDGE_LANDS + 1,
			NudgeFrom = 0,
			IsUp = true,
			FlashUntil = 0,
			Unmount = function() end,
			Connections = {},
		}
		chest.IsShort(MatchController.Gold < priceOf(chest))
		chest.Prompt = newPrompt(chest)
		chest.Unmount = mountTag(chest)
		table.insert(
			chest.Connections,
			chest.Prompt.Triggered:Connect(function()
				onTriggered(chest)
			end)
		)
		shown[id] = chest
		-- Out of a scene camera's way (clearView): the chest by its bounds, its stream of light by its halo.
		local _, bounds = piece.Drawn.Model:GetBoundingBox()
		sceneProps.Add(piece.Drawn.Model, feet, Vector2.new(bounds.X, bounds.Z).Magnitude * 0.5, bounds.Y)
		sceneProps.Add(beam.Anchor, feet, chestBeam.RadiusOf(beam), beam.Tall)
		if isNew then return end
		huntPieces.Raise(piece, true)
		chest.NudgeAt = chestClock + random:NextNumber(Tune.NUDGE_MIN, Tune.NUDGE_MAX)
	end
)

ServerNetworkChests.ChestOpened.On(
	function(id: number, opener: Player, opensIn: number, count: number, gold: number, gems: number)
		if opener == LocalPlayer then opened = count end
		local chest = shown[id]
		if not chest then return end
		chest.Opener = opener
		chest.Gold = gold
		chest.Gems = gems
		local popsAt = chestClock + opensIn
		chest.PopsAt = popsAt
		shut(chest)
		huntPieces.Raise(chest.Piece, false)
		huntPieces.Dig(chest.Piece, chestClock, opensIn)
		chestBeam.Surge(chest.Beam, chestClock)
		local mouth = mouthOf(chest)
		if not chest.Owner then
			throwCoins(chest, opener)
			play("Items", "GoldPack", mouth)
		end
		chest.BuildAt = popsAt - (Layout.OPENS[chest.Grade] or Layout.OPENS[1])
	end
)

ServerNetworkChests.ChestGone.On(function(id: number)
	local chest = shown[id]
	if not chest or chest.IsGone then return end
	chest.IsGone = true
	shut(chest)
	huntPieces.SinkAway(chest.Piece, chestClock)
	chestBeam.Retract(chest.Beam, chestClock)
end)

local function step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	chestClock += dt
	stepCoins()
	chestBeam.StepFrame(TimeCore.TimeScale)
	if next(shown) == nil then return end
	local view = chestBeam.View()
	if not view then return end
	chestFx.StepFrame(TimeCore.TimeScale)
	local root = rootOf(LocalPlayer)
	for _, chest in shown do
		if not stepChest(chest, dt, view, root) then release(chest) end
	end
end

ChestsController.OnStart = function()
	playerGui = LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	PromptController.Draw(ChestsCore.PROMPT, EIcons.TreasureChest, { Around = 2.2 })
	RunService.PreRender:Connect(frameLabel("ChestsController", step))
end

-- A run over again (PLAY AGAIN, Studio's loop): this player has opened none yet (their prices start over, as the
-- server's do).
MatchController.OnMatchStarted:Connect(function()
	opened = 0
end)

return Ignis.Register(ChestsController)
