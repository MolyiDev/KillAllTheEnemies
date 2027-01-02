-- The map after wave 20 on this client (DeepService's word, Deep.Told): the one that starts, steps and clears what is drawn
-- of it (Show: coreLava), moves this player's own body while the ground does, and has this client's grid baked again once it
-- lies still. Whoever else draws by it (the giants) reads its clock and its stage here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local MatchController = require(script.Parent.MatchController)
local TelegraphController = require(script.Parent.TelegraphController)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local bodyFit = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyFit)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local creatureFx = require(script.Parent.Parent.Utils.creatureFx)
local escapeWords = require(script.Parent.Parent.Utils.escapeWords)
local giantEnding = require(script.Parent.Parent.Utils.giantEnding)
local reviveFx = require(script.Parent.Parent.Utils.reviveFx)
local Body = require(script.Body)
local Show = require(script.Show)
local Tide = require(script.Tide)
local EDeepActs = require(ReplicatedStorage.Types.Enums.EDeepActs)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkDeep = Network.Server.Deep

local Tune = table.freeze({
	-- What the server took and laid reaches a client a moment after its word.
	BAKE_AFTER = 0.6,
	-- The ground is still by this many seconds into a stage, and this long after its last plate is: the body is let be.
	LIFTS_FOR = 6.5,
	LIFTS_AFTER = 0.5,
	-- The next stage's ground is read and its drawing loaded this many waves ahead, a step a frame.
	READY_WAVES = 8,
	-- And a giant's platforms and lava this many before his.
	TIDE_WAVES = 1,
})

local DeepController = {}

-- (stage), as the server says it: 0 the map as it was.
DeepController.OnStage = Signal.new()

-- Whether this client knows which map is played (MatchController.MapName is a guess until the match starts).
local hasMap = false
-- Whether the run on it has any of this.
local isOn = false
local stage = 0
local field: coreField.TField? = nil
-- The stage's clock, the server's a trip behind (DeepCore.ClockFrom), and what it began at.
local clock = 0
local startedAt = 0
-- The stage made ready ahead, and how many of its steps are done (nil once all are).
local readyStage = 0
local readySteps: number? = nil
-- The giant whose tide was last made ready, by his number in the run, and whether it is.
local readyBoss = 0
local isTideReady = true
-- Until when (the clock) the ground may lift a body.
local liftsUntil = 0
local root: BasePart? = nil
local thrown: Body.TThrow? = nil

function DeepController.Stage(): number
	return stage
end

-- Seconds of the stage's own clock, as coreField reads its times.
function DeepController.Clock(): number
	return clock
end

-- The platforms of a giant's tide as they stand on this client, nil with none on.
DeepController.Platforms = Tide.Platforms

-- The stage last told of before the map was known (somebody coming in late), and when.
local early: { Number: number, Since: number, At: number }? = nil
-- And the floods, torn strips and tide told of on it, in their order: unseen, they would burn on floor that looks dry.
local owed: { { Act: number, Number: number, At: Vector3, Seconds: number, ToldAt: number } } = {}

-- By a body's InstanceId: where its pile is to be thrown.
local piles: { [number]: { To: Vector3, Seconds: number } } = {}

local function begin(number: number, since: number)
	thrown = nil
	Tide.Reset()
	-- What was made ready is taken: another run's same stage is made ready again.
	readyStage, readySteps = 0, nil
	stage = number
	local mapName = MatchController.MapName
	field = if number > 0 then DeepCore.Field(mapName, number) else nil
	startedAt = DeepCore.ClockFrom(number)
	clock = startedAt + since
	liftsUntil = startedAt + Tune.LIFTS_FOR
	if field then
		liftsUntil = math.max(liftsUntil, coreField.StillAt(field) + Tune.LIFTS_AFTER)
		Show.Start(mapName, number, since)
	else
		Show.Clear()
	end
	DeepController.OnStage:Fire(number)
end

-- This client's grid again, once what the server did to the ground is here.
local function bakeAgain()
	task.delay(Tune.BAKE_AFTER, function()
		local bake = (TelegraphController :: any).BakeAgain
		if bake then bake() end
	end)
end

-- What is left of the downed, thrown where the server says as soon as this client knows whose body it is.
local function stepPiles()
	for id, pile in piles do
		local entity = CharacterCore.GetCharacterByInstanceId(id)
		local player = if entity then getPlayerFromCharacterEntity(entity) else nil
		if not player then continue end
		piles[id] = nil
		reviveFx.Throw(player, pile.To, pile.Seconds)
	end
end

local ACTS: { [number]: (number: number, at: Vector3, seconds: number) -> () } = {
	[EDeepActs.Stage] = function(number, _, since)
		early = if hasMap then nil else { Number = number, Since = since, At = os.clock() }
		table.clear(owed)
		if not hasMap then return end
		table.clear(piles)
		begin(number, since)
	end,
	[EDeepActs.Bake] = bakeAgain,
	[EDeepActs.Throw] = function(_, to, seconds)
		local body = root
		if not body or body.Anchored then return end
		thrown = Body.NewThrow(body.Position, to, seconds, bodyFit.Of(body))
	end,
	[EDeepActs.Burst] = function(_, at, seconds)
		Show.Burst(at, seconds)
	end,
	[EDeepActs.Tide] = function(number, at, seconds)
		local isStale, isFallen = Tide.Set(MatchController.MapName, stage, number, at.X, seconds)
		if at.X ~= coreTide.EPhases.Gone then return end
		-- Its end drawn, for who came in after it.
		if isFallen then
			local EPhases = coreTide.EPhases
			Show.Tide(EPhases.Fall, coreTide.Length(EPhases.Fall, number), number)
		end
		Show.TideEnd(isFallen)
		if isStale then bakeAgain() end
	end,
	[EDeepActs.Pile] = function(id, to, seconds)
		piles[id] = { To = to, Seconds = seconds }
	end,
	[EDeepActs.Sink] = function(number, _, seconds)
		Tide.Sink(number, seconds)
		Show.Sink(number, seconds)
	end,
	[EDeepActs.Flood] = function(level, _, seconds)
		Tide.Flood(level, seconds)
		Show.Flood(level, seconds)
	end,
	[EDeepActs.Ebb] = function()
		for index = #owed, 1, -1 do
			if owed[index].Act == EDeepActs.Flood then table.remove(owed, index) end
		end
		Tide.Ebb()
		Show.Ebb()
	end,
	[EDeepActs.Tear] = function(number, _, seconds)
		Show.Tear(MatchController.MapName, number, seconds)
	end,
}

-- What stands on a stage's ground: kept until this client knows the map.
local OWED: { [number]: boolean } = table.freeze({
	[EDeepActs.Flood] = true,
	[EDeepActs.Tear] = true,
	[EDeepActs.Tide] = true,
	[EDeepActs.Sink] = true,
})

ServerNetworkDeep.Told.On(function(act: number, number: number, at: Vector3, seconds: number)
	if not hasMap and OWED[act] then
		table.insert(owed, { Act = act, Number = number, At = at, Seconds = seconds, ToldAt = os.clock() })
		return
	end
	local answer = ACTS[act]
	if answer then answer(number, at, seconds) end
end)

-- After the player's own walk of the frame, before the physics take it.
local function stepBody(dt: number)
	local read, body = field, root
	if not read then return end
	local passed = TimeCore.GetDeltaTime(dt)
	clock += passed
	Tide.Step(dt, giantEnding.IsPlaying())
	if not body or body.Anchored or passed <= 0 then
		if body and body.Anchored then thrown = nil end
		return
	end
	local throw = thrown
	if throw then
		if not Body.StepThrow(throw, body, passed) then thrown = nil end
		return
	end
	-- Ground that stood at once (the console, a late join) can come up round a body too, and one that fell as the old ground was
	-- taken away is inside the new: found whenever it is.
	local scale = bodyFit.Of(body)
	Tide.Carry(body, passed, scale)
	-- A giant's lava lies over the plates, let through: nobody is lifted onto them.
	local isRising = clock < liftsUntil and Tide.Phase() == coreTide.EPhases.Gone
	if isRising or Body.IsBuried(read, body, scale) then Body.Lift(read, body, clock, passed, scale) end
end

-- And of the giant who comes in TIDE_WAVES, on the ground as it is.
local function stepTideReady()
	local number = (MatchController.Round + Tune.TIDE_WAVES) // DeepCore.STAGE_WAVES
	if number ~= readyBoss then
		readyBoss = number
		isTideReady = stage == 0 or DeepCore.BossOf(number) == nil
	end
	if not isTideReady then isTideReady = not Show.TideReady() end
end

-- One step a frame of the stage that comes in READY_WAVES: read as it came, its file, its field and its drawing's modules were one
-- long frame together.
local function stepReady()
	local coming = DeepCore.StageOf(MatchController.Round + Tune.READY_WAVES)
	if coming > stage and coming ~= readyStage then
		readyStage, readySteps = coming, 0
	end
	local steps = readySteps
	if not steps then return end
	readySteps = steps + 1
	local mapName = MatchController.MapName
	if steps == 0 then
		DeepCore.Raw(mapName, readyStage)
	elseif steps == 1 then
		DeepCore.Field(mapName, readyStage)
	-- The last has no drawing of its own to come: the ground before it dies.
	elseif readyStage == DeepCore.STAGES or not Show.Prepare() then
		readySteps = nil
	end
end

DeepController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	root = character.HumanoidRootPart
	thrown = nil
end :: TCharacterEvents.OnCharacterAdded

DeepController.OnSelfCharacterRemoving = function()
	root = nil
	thrown = nil
end :: TCharacterEvents.OnCharacterRemoving

DeepController.OnStart = function()
	MatchController.OnMatchStarted:Connect(function()
		hasMap = true
		isOn = DeepCore.IsOn(MatchController.MapName)
		escapeWords.IsOn = isOn
		local word = early
		early = nil
		if word then begin(word.Number, word.Since + os.clock() - word.At) end
		for _, one in owed do
			local passed = os.clock() - one.ToldAt
			-- A tide's and a sinking platform's are seconds gone, the others' seconds to go.
			local isGone = one.Act == EDeepActs.Tide or one.Act == EDeepActs.Sink
			ACTS[one.Act](one.Number, one.At, one.Seconds + (if isGone then passed else -passed))
		end
		table.clear(owed)
	end)
	RunService.PreSimulation:Connect(frameLabel("DeepBody", stepBody))
	RunService.PreRender:Connect(frameLabel("DeepShow", function(dt: number)
		if isOn then
			stepReady()
			stepTideReady()
		end
		if next(piles) ~= nil then stepPiles() end
		local phase, seconds, number = Tide.Phase()
		if phase ~= coreTide.EPhases.Gone then Show.Tide(phase, seconds, number) end
		-- The scene of a giant's death holds the match, and his lava falls back in it.
		Show.Step(if giantEnding.IsPlaying() then dt else TimeCore.GetDeltaTime(dt), creatureFx.Pace())
	end))
end

return Ignis.Register(DeepController)
