-- Rescue Bravo (MissionsService/Kinds/Bravo) on this client: the server's word handed to Utils/breakerShow (the crystals,
-- the breaker, its key and its ray) and Utils/bravoAllies (the four, shut in and freed), and the world they need filled
-- in. The key's carriers glow in the breaker's blue and each wears a mark on the screen; while a crystal is being opened
-- the mark is on it. The HUD reads Bar: the key's pieces in, then how much of the opening is left to hold for.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local DialogueController = require(script.Parent.Parent.Parent.DialogueController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local bravoAllies = require(script.Parent.Parent.Parent.Parent.Utils.bravoAllies)
local BravoStage = require(script.Parent.Parent.Parent.Parent.Utils.bravoHome.Stage)
local breakerShow = require(script.Parent.Parent.Parent.Parent.Utils.breakerShow)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local dapRays = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dapRays)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkMissions = NetworkMeta.Server.Missions
local LocalPlayer = Players.LocalPlayer
local PIECES = breakerTune.PIECES
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local GiantsQuery = EnemyWorld:query(Components.InstanceId, Components.Data):cached()
local HEAD_UP = Vector3.new(0, 1.5, 0)
local KANE, DOC = 2, 4

-- The mission's own blue (Data/Missions/Bravo's Accent).
local ACCENT = Color3.fromRGB(89, 191, 255)
local CRYSTAL_MARK = "BravoCrystal"
-- A crystal's mark, over its top, and the studs off the camera's focus it shows from.
local CRYSTAL_UP = Vector3.new(0, 17, 0)
local CRYSTAL_FROM = 45
-- A carrier's: over the piece it carries.
local CARRIER_UP = Vector3.new(0, 6, 0)

-- What the HUD's plate says to do (MissionPanel's words): kill the carriers, hold while it opens, or who is out.
local EWord = table.freeze({ Carriers = 40, Hold = 41, Freed = 50 })

local Bravo = {}

Bravo.Name = "Bravo"
Bravo.EWord = EWord
Bravo.Bar = {
	IsUp = false,
	Places = { { State = 0, Health = 0 } },
	Rescue = EWord.Carriers,
}
-- (), as a stage's carriers come; and as its trooper is out (false: taken away).
Bravo.OnStarted = Signal.new()
Bravo.OnEnded = Signal.new()

-- Kane and Doc's palms met: the squad is whole.
Bravo.OnReunited = bravoAllies.OnDap

-- Each one's colour on the radio, by number (TutorialCore.BRAVO; the tutorial's own).
local MARKS = table.freeze({
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(255, 110, 70),
	Color3.fromRGB(90, 230, 255),
	Color3.fromRGB(110, 230, 120),
})

local bar = Bravo.Bar
local lastFrameAt = os.clock()
-- The bodies lit and marked as carriers, by instance id, each with its mark's key.
local marked: { [number]: string } = {}
-- The opening going on: whose, and the game clock it began at.
local opening: { Who: number, At: number }? = nil

local Context = breakerShow.Context
Context.Shake = CameraController.Shake
Context.Punch = fovPunch.Punch
Context.RootOf = function(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity and World:has(entity, Tags.Alive) then World:get(entity, Components.HumanoidRootPart) else nil
end

local function noBar(): number
	return 0
end

local SceneContext = BravoStage.Context
SceneContext.Shake = CameraController.Shake
SceneContext.Punch = fovPunch.Punch
-- What one of them says as they come out: over the radio, wherever this player is, over the HUD. In a cutscene (`isAlone`)
-- its controller has told the radio where its lines stand.
SceneContext.Say = function(who: number, text: string, mood: string?, isAlone: boolean?)
	if not isAlone then
		if UiFade.IsHidden() then return end
		DialogueController.Begin(noBar, true)
	end
	if who == 0 then
		DialogueController.Goober(text, mood :: any)
		return
	end
	DialogueController.Bravo(text, who, TutorialCore.BRAVO[who], MARKS[who], mood)
end
SceneContext.Heads = function(): { Vector3 }
	local heads = {}
	for _, root in CharactersQuery do
		table.insert(heads, root.Position + HEAD_UP)
	end
	return heads
end

-- The top of body `instanceId`'s head, nil while it is not known here.
local function topOf(instanceId: number): Vector3?
	local feet = EnemiesController.GetPosition(instanceId)
	if not feet then return nil end
	local entity = EnemyWorldRef:Search(instanceId)
	local data = if entity then EnemyWorld:get(entity, Components.Data) else nil
	return feet + Vector3.new(0, if data then EnemiesCore.AimShape(data).y else 5, 0)
end
Context.TopOf = topOf
bravoAllies.WhereIs = EnemiesController.GetPosition

-- The big one the ray's strike brought up, still standing by Kane's crystal: Doc comes out facing it.
local function findGiant()
	local crystal = breakerShow.SpireOf(KANE)
	local nearest, least = nil, bravoOut.GIANT_REACH
	if not crystal then return end
	for _, instanceId, data in GiantsQuery do
		if data.Id ~= EEnemiesIds.StoneColossus then continue end
		local at = EnemiesController.GetPosition(instanceId)
		local away = if at then (at - crystal).Magnitude else math.huge
		if away < least then
			nearest, least = at, away
		end
	end
	if nearest then bravoAllies.Giant(nearest) end
end

local function start()
	if bar.IsUp then return end
	bar.IsUp = true
	Bravo.OnStarted:Fire()
end

local function finish(isDone: boolean)
	if not bar.IsUp then return end
	bar.IsUp = false
	Bravo.OnEnded:Fire(isDone)
end

local function unmark(instanceId: number, outcome: "Done" | "Gone")
	local key = marked[instanceId]
	if not key then return end
	marked[instanceId] = nil
	EnemiesController.SetGlow(instanceId, nil)
	EdgeMarkController.End(key, outcome)
end

local function mark(instanceId: number)
	if marked[instanceId] then return end
	local key = `BravoCarrier{instanceId}`
	marked[instanceId] = key
	EnemiesController.SetGlow(instanceId, ACCENT)
	EdgeMarkController.Add(key, {
		Picture = EIcons.EnergyBolt,
		Accent = ACCENT,
		Where = function(): Vector3?
			local top = topOf(instanceId)
			return if top then top + CARRIER_UP else nil
		end,
	})
end

ServerNetworkMissions.BravoSet.On(
	function(
		crystals: { Vector3 },
		yaws: { number },
		at: Vector3,
		yaw: number,
		left: number,
		freed: number,
		pieces: number
	)
		breakerShow.Set(crystals, yaws, at, yaw, left, freed, pieces)
		-- The dap's ink frames are up for three of the screen's: fetched as they show, they would never be seen.
		warmAssets.Set("Dap", dapRays.Templates(), {}, {})
		local shut = {}
		for who in crystals do
			shut[who] = not bit32.btest(freed, bit32.lshift(1, who - 1))
		end
		bravoAllies.Hang(bravoOut.Site(crystals, yaws, at), shut)
		bar.Places[1].Health = pieces / PIECES
	end
)

ServerNetworkMissions.BravoCarriers.On(function(ids: { number })
	breakerShow.Carriers(ids)
	for instanceId in marked do
		if not table.find(ids, instanceId) then unmark(instanceId, "Gone") end
	end
	for _, instanceId in ids do
		mark(instanceId)
	end
	if #ids == 0 or opening then return end
	bar.Rescue = EWord.Carriers
	start()
end)

ServerNetworkMissions.BravoPiece.On(function(count: number, from: Vector3, _: Player?)
	-- Its carrier is gone from the world by now, or about to be: its mark ends as taken.
	for instanceId in marked do
		local feet = EnemiesController.GetPosition(instanceId)
		if not feet or (feet - from).Magnitude < 4 then unmark(instanceId, "Done") end
	end
	breakerShow.Piece(count, from)
	bar.Places[1].Health = count / PIECES
end)

ServerNetworkMissions.BravoOpening.On(function(who: number, since: number)
	opening = { Who = who, At = TimeCore.GameClock - since }
	for instanceId in marked do
		unmark(instanceId, "Gone")
	end
	breakerShow.Opening(who, since)
	bravoAllies.Opening(who, since)
	bar.Rescue = EWord.Hold
	bar.Places[1].Health = 1
	start()
	local foot = breakerShow.SpireOf(who)
	if not foot then return end
	EdgeMarkController.Add(CRYSTAL_MARK, {
		Picture = EIcons.BravoHead,
		Accent = ACCENT,
		ShowFrom = CRYSTAL_FROM,
		Height = CRYSTAL_UP.Y,
		Where = function(): Vector3
			return foot + CRYSTAL_UP
		end,
	})
end)

ServerNetworkMissions.BravoRaised.On(function(who: number, spots: { Vector3 }, isBig: boolean)
	breakerShow.Raised(who, spots, isBig)
	if isBig and spots[1] then bravoAllies.Giant(spots[1]) end
end)

ServerNetworkMissions.BravoFreed.On(
	function(who: number, takers: { Player }, golds: { number }, isLast: boolean, speed: number)
		opening = nil
		if who == DOC then findGiant() end
		bravoAllies.Out(who)
		local middle = breakerShow.Freed(who, isLast, speed)
		EdgeMarkController.End(CRYSTAL_MARK, "Done")
		bar.Rescue = EWord.Freed + who
		bar.Places[1].Health = 0
		start()
		finish(true)
		if not middle then return end
		for index, taker in takers do
			local gold = golds[index] or 0
			if gold <= 0 then continue end
			CoinsController.Throw(middle, gold, false, "Fountain", taker)
			if taker == LocalPlayer then DamageNumbersController.ShowGold(middle + Vector3.new(0, 6, 0), gold) end
		end
	end
)

ServerNetworkMissions.BravoMoves.On(bravoAllies.Moves)
ServerNetworkMissions.BravoShots.On(bravoAllies.Shots)

-- Once a frame from MissionsController's step (PreRender).
function Bravo.Step()
	local now = os.clock()
	local dt = now - lastFrameAt
	lastFrameAt = now
	local one = opening
	if one then bar.Places[1].Health = math.clamp(1 - (TimeCore.GameClock - one.At) / breakerTune.OPENS_AT, 0, 1) end
	breakerShow.Step(dt)
	bravoAllies.Step(dt)
end

-- Everything of it out of sight while a story scene plays, and back after.
function Bravo.SetHidden(isHidden: boolean)
	breakerShow.SetHidden(isHidden)
	bravoAllies.SetHidden(isHidden)
end

function Bravo.Clear()
	for instanceId in marked do
		unmark(instanceId, "Gone")
	end
	if opening then EdgeMarkController.End(CRYSTAL_MARK, "Gone") end
	opening = nil
	bravoAllies.Clear()
	breakerShow.Clear()
	finish(false)
end

return Bravo
