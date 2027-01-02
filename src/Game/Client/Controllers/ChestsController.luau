-- The run's chests that are no event's as this client draws them (ChestsService, ChestsCore): each chest its own model
-- (huntPieces, its opening by its grade: chestFx) under a stream of light up into the sky in its rarity's colour
-- (chestBeam), seen from across the map, with its price (or whose it is) over it and an OPEN prompt (PromptController).
-- A chest for sale strikes down out of the sky and comes up out of the floor, nudges now and then, flickers in its
-- last seconds and sinks unbought; bought, its Gold flies out of its buyer into it, it rattles and pops, its light
-- falling into it as its relic comes out (RelicsController). This player's own from a boss is asked for until they open
-- it: arrows to it (goalGuide) and a mark over it, on the screen's edge out of view. A boss's chest throws its player's
-- Gold and Gems as it pops. Every chest's opening, an event's too, stands a ward round it (chestWard:
-- ChestsService.Ward). What it draws
-- moves on the match's clock, so a stopped match holds it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local CoinsController = require(script.Parent.CoinsController)
local CutsceneController = require(script.Parent.CutsceneController)
local EdgeMarkController = require(script.Parent.EdgeMarkController)
local MatchController = require(script.Parent.MatchController)
local chestBeam = require(script.Parent.Parent.Utils.chestBeam)
local chestFx = require(script.Parent.Parent.Utils.chestFx)
local chestWard = require(script.Parent.Parent.Utils.chestWard)
local clearWords = require(script.Parent.Parent.Utils.clearWords)
local goalGuide = require(script.Parent.Parent.Utils.goalGuide)
local huntPieces = require(script.Parent.Parent.Utils.huntPieces)
local navRoute = require(script.Parent.Parent.Utils.navRoute)
local sceneProps = require(script.Parent.Parent.Utils.sceneProps)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local SiegeCore = require(ReplicatedStorage.Shared.Core.SiegeCore)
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
	-- A ward's push throwing the crowd off a chest.
	WARD_SHAKE = 0.6,
	-- With this player out of its prompt's reach a chest stands still, its light a steady column (the user, 2026-12-31), this
	-- long after the last thing it did.
	REST_AFTER = 2.5,
	-- Its tag shows while this player stands within TAG_NEAR studs of it (flat): farther than its prompt reaches
	-- (ChestsCore's REACH), so a buy is weighed on the way. It stands TAG_REACH_OVER studs (the Wooden Chest's round
	-- reach, grown with a bigger chest) up the screen from the chest's middle. Its words TAG_TEXT px (the seconds
	-- TAG_SECONDS), in a TAG_WIDTH by TAG_HEIGHT box their slams and hops draw out of.
	TAG_NEAR = 34,
	TAG_REACH_OVER = 3.6,
	TAG_TEXT = 34,
	TAG_SECONDS = 24,
	TAG_WIDTH = 220,
	TAG_HEIGHT = 64,
	-- A refused press (not enough Gold) flashes its tag for this long.
	REFUSE_FLASH = 0.5,
	GEMS_LIFT = 1.4,
	-- This player's own from a boss: the arrows to it end GOAL_STOP studs off its middle, its beat runs out to
	-- GOAL_RING, and in view its mark folds away nearer than MARK_FROM, where its tag says whose it is.
	GOAL_STOP = 5,
	GOAL_RING = 9,
	-- Half a chest's floor, across and deep, in its shape's Size.
	HALF_WIDE = 2.27,
	HALF_DEEP = 1.67,
	MARK_FROM = 30,
	MARK_OVER = 1.5,
})

-- A Crystal Siege's prizes' ward: its own light (ChestWarded's look 0).
local SIEGE_WARD: chestWard.TPalette = table.freeze({
	Pale = SiegeCore.COLOR:Lerp(Color3.new(1, 1, 1), 0.6),
	Hue = SiegeCore.COLOR,
	Deep = SiegeCore.DEEP,
})
-- Each chest's ward in its stream of light's colours, by grade.
local CHEST_WARDS: { chestWard.TPalette } = {}
for grade, colors in chestBeam.COLORS do
	CHEST_WARDS[grade] = table.freeze({ Pale = colors.Pale, Hue = colors.Hue, Deep = colors.Deep })
end
table.freeze(CHEST_WARDS)

-- Its price's grey while this player is short, and its warning red.
local SHORT = Color3.fromRGB(176, 176, 182)
local WARN_RED = Color3.fromRGB(230, 60, 72)
-- A boss's chest tag: its owner's name in the boss bar's share colours (this player's green, anybody else's steel),
-- never white, which leaves the lettering's lower half and block without a colour.
local OWN_TAG = Palette.Green
local OTHER_TAG = Palette.Steel

-- A coin flying into a bought chest: shown once its turn comes (Start, chestClock).
type TCoinFlight = { Part: BasePart, From: Vector3, To: Vector3, Start: number, Pitch: number, IsOut: boolean }

-- Its tag over it: its words (its price beside the coin, or whose it is) and its seconds over them, each the world's
-- lettering (WorldWords).
type TTag = {
	Gui: BillboardGui,
	Main: WorldWords.TWords,
	Seconds: WorldWords.TWords,
	Clear: clearWords.TWords,
	IsEnabled: boolean,
}

type TShown = {
	Id: number,
	Grade: number,
	Round: number,
	Owner: Player?,
	Feet: Vector3,
	Yaw: number,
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
	-- Its price worked out for this player's count of chests opened (PricedFor), and what its tag shows: whether this
	-- player is short, its seconds, its refusal's flash (in tenths).
	Price: number,
	PricedFor: number,
	IsShort: boolean,
	Seconds: number,
	Flash: number,
	-- Which of its nudge's knocks is heard next (past the last: none due) and the clock its nudge started at.
	KnockNext: number,
	NudgeFrom: number,
	-- When it last did anything (Tune.REST_AFTER).
	StirredAt: number,
	-- Clock its rarity's build sound starts at (nil: none due).
	BuildAt: number?,
	-- Whether its tag is shown (this player near), and whether it is for anyone to open still.
	IsNear: boolean,
	IsUp: boolean,
	FlashUntil: number,
	Tag: TTag,
	Connections: { RBXScriptConnection },
}

local ChestsController = {}

-- This player's own chests from a boss, as what the run asks of them.
local goal = goalGuide.New({
	Priority = goalGuide.EPriority.Chest,
	Until = "Near",
	InRest = true,
	Beat = function(name: string, isLoud: boolean)
		if isLoud then EdgeMarkController.Hit(name) end
	end,
})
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
		chest.Price = ChestsCore.Price(chest.Round, chest.Grade, opened)
	end
	return chest.Price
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

-- Its price's colour: gold while this player can pay it, grey while not, flushing red as a press is refused.
local function priceAccent(chest: TShown): Color3
	local base = if chest.IsShort then SHORT else Palette.Gold
	return if chest.Flash > 0 then base:Lerp(WARN_RED, chest.Flash) else base
end

-- Its tag: its price in Gold beside the coin, or whose it is, and its seconds in its last ones, in the world's
-- lettering with no plate (Survive a Million Monkeys' price over a chest). Never its rarity: the chest, its light and
-- its sounds tell that, and a player learns it by playing. It stands over the chest on the screen whatever the camera's
-- tilt: hung on the chest's middle, raised along the camera's up by the chest's round reach (StudsOffset is the
-- camera's), its foot there (SizeOffset), so a camera looking down never puts it on the chest.
local function newTag(chest: TShown): TTag
	local owner = chest.Owner
	local drawn = chest.Piece.Drawn
	local reach = Tune.TAG_REACH_OVER * drawn.Shape.Size / chestShapes("WoodenChest").Size
	local gui = Instance.new("BillboardGui")
	gui.Name = `ChestTag{chest.Id}`
	gui.Adornee = chest.Beam.Anchor
	gui.ResetOnSpawn = false
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ClipsDescendants = false
	gui.Size = UDim2.fromOffset(Tune.TAG_WIDTH, Tune.TAG_HEIGHT)
	gui.StudsOffsetWorldSpace = UP * (drawn.Height * 0.5)
	gui.StudsOffset = Vector3.new(0, reach, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.Enabled = false
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = gui

	local isOwn = owner == LocalPlayer
	local main = WorldWords.new({
		Name = "Main",
		Size = Tune.TAG_TEXT,
		Lead = if owner then nil else EIcons.GoldCoin,
		-- Another player's name.
		IsVerbatim = owner ~= nil and not isOwn,
	})
	if owner then
		main.Accent(if isOwn then OWN_TAG else OTHER_TAG)
		main.Set(if isOwn then "YOURS" else string.upper(owner.DisplayName))
	else
		main.Accent(priceAccent(chest))
		main.Set(tostring(priceOf(chest)))
	end
	main.Root.LayoutOrder = 2
	main.Root.Parent = gui

	local seconds = WorldWords.new({ Name = "Seconds", Size = Tune.TAG_SECONDS, IsVerbatim = true })
	seconds.Accent(WARN_RED)
	seconds.Set("")
	seconds.Root.LayoutOrder = 1
	seconds.Root.Parent = gui

	gui.Parent = playerGui or LocalPlayer:WaitForChild("PlayerGui")
	return { Gui = gui, Main = main, Seconds = seconds, Clear = clearWords.New(), IsEnabled = false }
end

local function freeTag(tag: TTag)
	tag.Main.Destroy()
	tag.Seconds.Destroy()
	tag.Gui:Destroy()
	clearWords.Drop(tag.Clear)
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
	prompt.ActionText = Translate.Mark("OPEN")
	prompt.ObjectText = if chest.Owner then "" else tostring(priceOf(chest))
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

-- A press of its prompt: opened at once when it is this player's or they can pay, else refused here, on its plate.
local function onTriggered(chest: TShown)
	if chest.Opener or chest.IsGone then return end
	if not chest.Owner and MatchController.Gold < priceOf(chest) then
		chest.FlashUntil = chestClock + Tune.REFUSE_FLASH
		chest.Tag.Main.Shake()
		WorldPrompt.Refuse(chest.Prompt, Translate.Mark("NOT ENOUGH GOLD"))
		play(EVENTS, "HuntTooFar", mouthOf(chest))
		cannotAfford("Chest")
		return
	end
	ClientNetworkChests.OpenChest.Fire(chest.Id)
end

local function markKey(chest: TShown): string
	return `BossChest{chest.Id}`
end

local function isOwn(chest: TShown): boolean
	return chest.Owner == LocalPlayer
end

-- Down: the way to it and its mark come.
local function ask(chest: TShown)
	if not isOwn(chest) or chest.Opener or chest.IsGone then return end
	local key = markKey(chest)
	local top = chest.Feet + UP * (chest.Piece.Drawn.Height + Tune.MARK_OVER)
	goalGuide.Stand(goal, key, chest.Feet, Tune.GOAL_STOP, Tune.GOAL_RING, mouthOf(chest))
	EdgeMarkController.Add(key, {
		Picture = EIcons.TreasureChest,
		Accent = (chestBeam.COLORS[chest.Grade] or chestBeam.COLORS[1]).Hue,
		ShowFrom = Tune.MARK_FROM,
		Height = top.Y - chest.Feet.Y,
		Where = function(): Vector3
			return top
		end,
	})
end

-- Opened (`isDone`) or gone: neither is needed.
local function endAsk(chest: TShown, isDone: boolean)
	if not isOwn(chest) then return end
	goalGuide.Drop(goal, markKey(chest), isDone)
	EdgeMarkController.End(markKey(chest), if isDone then "Done" else "Gone")
end

-- The squad's other chests from a boss stand side by side with this player's: their arrows go round them.
local function blockOthers()
	local boxes: { navRoute.TBox } = {}
	for _, chest in shown do
		if not chest.Owner or isOwn(chest) then continue end
		local size = chest.Piece.Drawn.Shape.Size
		local frame = CFrame.new(chest.Feet) * CFrame.Angles(0, chest.Yaw, 0)
		table.insert(boxes, { Frame = frame, HalfX = size * Tune.HALF_WIDE, HalfZ = size * Tune.HALF_DEEP })
	end
	navRoute.Block("Chests", if boxes[1] then boxes else nil)
end

-- Lets `chest` go at once: its model, light, tag and prompt.
local function release(chest: TShown)
	shown[chest.Id] = nil
	endAsk(chest, false)
	if chest.Owner and not isOwn(chest) then blockOthers() end
	for _, connection in chest.Connections do
		connection:Disconnect()
	end
	freeTag(chest.Tag)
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
local function stepWaiting(chest: TShown, clock: number, isStill: boolean)
	if chest.IsRaised and not isStill and clock >= chest.NudgeAt then
		chest.NudgeAt = clock + random:NextNumber(Tune.NUDGE_MIN, Tune.NUDGE_MAX)
		huntPieces.Nudge(chest.Piece, clock)
		chest.NudgeFrom = clock
		chest.KnockNext = 1
		chest.Tag.Main.Hop()
		chest.Tag.Seconds.Hop()
	end
	stepKnocks(chest, clock)

	local left = chest.EndsAt - clock
	if not chest.Owner and left <= Layout.WARN and not chest.IsWarned then
		chest.IsWarned = true
		chestBeam.Warn(chest.Beam, clock, chest.EndsAt)
	end
	local tag = chest.Tag
	local seconds = if chest.IsWarned then math.max(0, math.ceil(left)) else 0
	if chest.Seconds ~= seconds then
		chest.Seconds = seconds
		tag.Seconds.Set(if seconds > 0 then `{seconds}s` else "")
		if seconds > 0 and chest.IsNear then tag.Seconds.Show() end
	end
	if chest.Owner then return end
	local shownPrice = chest.Price
	local price = priceOf(chest)
	if price ~= shownPrice then
		chest.Prompt.ObjectText = tostring(price)
		tag.Main.Set(tostring(price))
	end
	local isShort = MatchController.Gold < price
	local flash = if clock < chest.FlashUntil then 0.5 + 0.5 * math.cos((chest.FlashUntil - clock) * 30) else 0
	local flashStep = math.round(flash * 10) / 10
	if isShort == chest.IsShort and flashStep == chest.Flash then return end
	chest.IsShort, chest.Flash = isShort, flashStep
	tag.Main.Accent(priceAccent(chest))
end

-- Its tag slamming in while this player (standing at `root`) is near it, it is theirs to open and nothing covers it
-- (the HUD, a nearer chest's: clearWords), dropping out otherwise; its billboard on only while anything of it is drawn.
local function stepTag(chest: TShown, root: BasePart?)
	local isNear = false
	if chest.IsUp and chest.IsRaised and root then
		local away = root.Position - chest.Feet
		isNear = away.X * away.X + away.Z * away.Z < Tune.TAG_NEAR * Tune.TAG_NEAR
	end
	local tag = chest.Tag
	if isNear then
		local gui = tag.Gui
		local up = Workspace.CurrentCamera.CFrame.UpVector * gui.StudsOffset.Y
		local foot = chest.Beam.Anchor.Position + gui.StudsOffsetWorldSpace + up
		local height = Tune.TAG_TEXT + (if chest.Seconds > 0 then Tune.TAG_SECONDS else 0)
		isNear = clearWords.Place(tag.Clear, foot, 0, tag.Main.Root.Size.X.Offset, height)
	else
		clearWords.Lift(tag.Clear)
	end
	if isNear ~= chest.IsNear then
		chest.IsNear = isNear
		if isNear then
			tag.Main.Show()
			if chest.Seconds > 0 then tag.Seconds.Show() end
		else
			tag.Main.Hide()
			tag.Seconds.Hide()
		end
	end
	-- Never in a scene's picture: a boss may come with the last one's chest still shut.
	local isEnabled = not CutsceneController.IsPlaying() and (tag.Main.IsDrawn() or tag.Seconds.IsDrawn())
	if isEnabled == tag.IsEnabled then return end
	tag.IsEnabled = isEnabled
	tag.Gui.Enabled = isEnabled
end

-- Whether `chest` stands with nothing to do: up, nobody's yet, not in its last seconds and this player (at `root`) out of its
-- prompt's reach, a moment after it last was otherwise.
local function isAtRest(chest: TShown, clock: number, root: BasePart?): boolean
	local isWaiting = chest.IsRaised and not chest.Opener and not chest.IsGone and not chest.IsWarned
	local away = if root then root.Position - chest.Feet else nil
	local isReached = away ~= nil and away:Dot(away) <= Layout.REACH * Layout.REACH
	if not isWaiting or isReached then chest.StirredAt = clock end
	return clock - math.max(chest.StirredAt, chest.NudgeFrom) > Tune.REST_AFTER
end

-- One frame of `chest` in `view`, this player at `root`. Returns false once it is gone (its owner lets it go).
local function stepChest(chest: TShown, dt: number, view: chestBeam.TView, root: BasePart?): boolean
	local clock = chestClock
	local isStill = isAtRest(chest, clock, root)
	local isStanding, isLanding = chestBeam.Step(chest.Beam, clock, dt, view, isStill)
	if isLanding then
		huntPieces.Raise(chest.Piece, false)
		chest.IsRaised = true
		chest.NudgeAt = clock + random:NextNumber(Tune.NUDGE_MIN, Tune.NUDGE_MAX)
		play(EVENTS, "SiegePrize", chest.Feet + UP * 2, 0.9 + 0.08 * chest.Grade)
		play(EVENTS, "HuntChestRise", chest.Feet)
		shakeBy(chest.Feet, Tune.LAND_SHAKE * (1 + 0.25 * (chest.Grade - 1)))
		ask(chest)
	end

	local popsAt = chest.PopsAt
	if popsAt and not chest.IsPopped and clock >= popsAt then pop(chest) end
	if not chest.Opener and not chest.IsGone then stepWaiting(chest, clock, isStill) end
	-- Its rarity's build under its rattle, timed so its beat lands on the pop (chestFx's BuildCue).
	local buildAt = chest.BuildAt
	if buildAt and clock >= buildAt then
		chest.BuildAt = nil
		play(EVENTS, huntPieces.GradeOf(chest.Piece).BuildCue, mouthOf(chest))
	end
	stepTag(chest, root)
	if isStill then return true end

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
			Yaw = yaw,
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
			Price = 0,
			PricedFor = -1,
			IsShort = false,
			Seconds = 0,
			Flash = 0,
			IsNear = false,
			BuildAt = nil,
			KnockNext = #huntPieces.NUDGE_LANDS + 1,
			NudgeFrom = 0,
			StirredAt = chestClock,
			IsUp = true,
			FlashUntil = 0,
			Tag = nil :: any,
			Connections = {},
		}
		chest.IsShort = MatchController.Gold < priceOf(chest)
		chest.Prompt = newPrompt(chest)
		chest.Tag = newTag(chest)
		table.insert(
			chest.Connections,
			chest.Prompt.Triggered:Connect(function()
				onTriggered(chest)
			end)
		)
		shown[id] = chest
		if owner and not isOwn(chest) then blockOthers() end
		-- Out of a scene camera's way (clearView): the chest by its bounds, its stream of light by its halo.
		local _, bounds = piece.Drawn.Model:GetBoundingBox()
		sceneProps.Add(piece.Drawn.Model, feet, Vector2.new(bounds.X, bounds.Z).Magnitude * 0.5, bounds.Y)
		sceneProps.Add(beam.Anchor, feet, chestBeam.RadiusOf(beam), beam.Tall)
		if isNew then
			-- The way there is worked out as it comes.
			if isOwn(chest) then goalGuide.Expect(goal, markKey(chest), feet) end
			return
		end
		ask(chest)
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
		endAsk(chest, true)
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

ServerNetworkChests.ChestWarded.On(
	function(feet: Vector3, radius: number, seconds: number, look: number, isPushed: boolean)
		local palette = if look == 0 then SIEGE_WARD else CHEST_WARDS[look] or CHEST_WARDS[1]
		chestWard.Raise(feet, radius, palette, seconds, isPushed)
		if isPushed then shakeBy(feet, Tune.WARD_SHAKE) end
	end
)

ServerNetworkChests.ChestGone.On(function(id: number)
	local chest = shown[id]
	if not chest or chest.IsGone then return end
	chest.IsGone = true
	shut(chest)
	endAsk(chest, false)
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
	-- A hunt's and a siege's wards stand with no chest of this controller's.
	chestWard.StepFrame()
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
	PromptController.Draw(ChestsCore.PROMPT, EIcons.TreasureChest, { Around = 2.2, SubLead = EIcons.GoldCoin })
	RunService.PreRender:Connect(frameLabel("ChestsController", step))
end

-- A run over again (PLAY AGAIN, Studio's loop): this player has opened none yet (their prices start over, as the
-- server's do).
MatchController.OnMatchStarted:Connect(function()
	opened = 0
	chestWard.Clear()
end)

return Ignis.Register(ChestsController)
