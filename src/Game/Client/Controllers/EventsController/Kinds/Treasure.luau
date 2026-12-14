-- A treasure body's run (EventsService) as this client draws it: its glints and light while it runs, its loot burst out
-- at every spill and thrown at whoever earned it, its dig into the floor, the jackpot as it falls, the moments the HUD
-- puts on its banner (OnStarted, OnEnded) and what its boss bar shows (Bar). The look is Utils/treasureFx; its outline
-- through walls is the body's own Highlight (EnemiesController), its mark on the screen's edge EdgeMarkController's;
-- its coins and gems are CoinsController's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local treasureFx = require(script.Parent.Parent.Parent.Parent.Utils.treasureFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events

local ENEMIES = DataCore.Enemies.ById
local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- The jackpot punches the view of a camera this near.
	PUNCH_DEGREES = 2.6,
	PUNCH_SECONDS = 0.3,
	PUNCH_STUDS = 80,
	-- The dig: it claws at the floor with its set's Slam, looped this fast, a puff of its floor this often.
	DIG_CLIP = "Slam",
	DIG_CLIP_SPEED = 1.9,
	DIRT_EVERY = 0.22,
	-- Its loot's jingle (a looped Sound riding it while it runs) fades in this long as it comes on and out as it stops.
	RUN_FADE_IN = 0.3,
	RUN_FADE_OUT = 0.25,
	-- Its mark points at its head's top: this far over its feet.
	MARK_UP = 5.6,
})

-- Every cue is a node of Sounds.Treasure (Assets/sounds/Review/Treasure), silent until the bank has it.
local SOUNDS = "Treasure"
-- Its start's call (GoldArrive, GemArrive), heard flat by everybody: with every event's call under Sounds.Events.
local CALL_SOUNDS = "Events"

-- How an event ended (Events.TreasureEnded), as EventsService numbers it.
local EOutcome = table.freeze({
	Killed = 0,
	DugOut = 1,
	Gone = 2,
})

type TRun = {
	InstanceId: number,
	Data: TData.TEnemy,
	Treasure: TData.TEnemyTreasure,
	Kit: treasureFx.TKit,
	-- Its dig: the enemy clock it started at, its length, the next puff, where it stood, and whether it is under yet.
	DigStartedAt: number?,
	DigSeconds: number,
	NextDirtAt: number,
	DigFrom: CFrame?,
	IsBuried: boolean,
	HasDived: boolean,
	-- Its jingle while it runs (on its own Attachment), the Volume the bank gives it, and when it started (os.clock),
	-- nil once it is in at full Volume.
	RunSound: Sound?,
	RunVolume: number,
	RunStartedAt: number?,
	-- Set once it stops running (dig or end): no jingle starts again.
	HasStopped: boolean,
}

-- A jingle let go: faded out from its Volume at `At` (os.clock), then its Attachment destroyed.
type TFading = { Sound: Sound, Volume: number, At: number }

local Treasure = {}

-- (enemyData) as a treasure body comes on: the HUD's banner.
Treasure.OnStarted = Signal.new()
-- (enemyData, outcome (EOutcome), what this player was paid for the kill).
Treasure.OnEnded = Signal.new()
Treasure.EOutcome = EOutcome

-- What the HUD's boss bar draws of the treasure running (one at a time), refilled as the server says: its data (0 for
-- none), its health as a share of its max, the game clock it digs at and whether it is digging, the two who have taken
-- the most off it (UserId, share of its max health, cut so far) and this player's own, the spills paid this player,
-- and once it is over, how (EOutcome, -1 while it runs: DataId stays the last one's) and this player's whole cut of it.
Treasure.Bar = {
	DataId = 0,
	Health = 1,
	DigAt = 0,
	IsDigging = false,
	FirstId = 0,
	FirstShare = 0,
	FirstCut = 0,
	SecondId = 0,
	SecondShare = 0,
	SecondCut = 0,
	OwnShare = 0,
	OwnCut = 0,
	OwnSpilled = 0,
	Outcome = -1,
	Paid = 0,
}

local runs: { [number]: TRun } = {}
local fading: { TFading } = {}
local random = Random.new()
local bar = Treasure.Bar

local function isGem(run: TRun): boolean
	return run.Treasure.Currency == "Gems"
end

-- Its loot's cue `name` ("Spill" -> GoldSpill or GemSpill) at `at`.
local function playLoot(run: TRun, name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUNDS, (if isGem(run) then "Gem" else "Gold") .. name, at)
end

-- The jingle starts on the first frame its body is drawn, from a random point of its loop, and fades in.
local function startJingle(run: TRun, middle: Vector3)
	local _, sound = SoundsCore.PlayWorldNamed(SOUNDS, if isGem(run) then "GemRun" else "GoldRun", middle)
	if not sound then return end
	run.RunSound = sound
	run.RunVolume = sound.Volume
	run.RunStartedAt = os.clock()
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

local function stopJingle(run: TRun)
	run.HasStopped = true
	local sound = run.RunSound
	if not sound then return end
	run.RunSound = nil
	table.insert(fading, { Sound = sound, Volume = sound.Volume, At = os.clock() })
end

-- The jingle riding its body (`middle`, nil while it is not drawn here: held where it was), faded in.
local function stepJingle(run: TRun, middle: Vector3?, clock: number)
	if run.HasStopped then return end
	local sound = run.RunSound
	if not sound then
		if middle then startJingle(run, middle) end
		return
	end

	local attachment = sound.Parent
	if middle and attachment and attachment:IsA("Attachment") then attachment.WorldPosition = middle end
	local startedAt = run.RunStartedAt
	if not startedAt then return end
	local share = math.min((clock - startedAt) / Tune.RUN_FADE_IN, 1)
	sound.Volume = run.RunVolume * share
	if share >= 1 then run.RunStartedAt = nil end
end

-- A looped Sound never fires Ended, so its fade destroys the Attachment PlayWorldNamed put it on.
local function stepFading(clock: number)
	for i = #fading, 1, -1 do
		local entry = fading[i]
		local share = (clock - entry.At) / Tune.RUN_FADE_OUT
		if share < 1 then
			entry.Sound.Volume = entry.Volume * (1 - share)
			continue
		end
		local host: Instance = entry.Sound.Parent or entry.Sound
		host:Destroy()
		fading[i] = fading[#fading]
		fading[#fading] = nil
	end
end

-- The loot this player was paid, as a number over where it came from.
local function showPaid(run: TRun, feet: Vector3, amount: number)
	local middle = feet + Vector3.yAxis * treasureFx.BODY_UP
	if isGem(run) then
		DamageNumbersController.ShowGems(middle, amount)
	else
		DamageNumbersController.ShowGold(middle, amount)
	end
end

-- Where it is drawn now (its feet), or where the server last had it.
local function feetOf(instanceId: number, fallback: Vector3): Vector3
	local cframe = EnemiesController.GetCFrame(instanceId)
	return if cframe then cframe.Position else fallback
end

local function endRun(run: TRun)
	runs[run.InstanceId] = nil
	stopJingle(run)
	treasureFx.Run(run.Kit, nil)
	EnemiesController.StopClip(run.InstanceId, Tune.DIG_CLIP, 0.1)
end

-- Claws at the floor, then dives under it spinning (treasureFx.DigFrame), drawn by its driver on the enemy clock.
local function startDig(run: TRun, seconds: number)
	-- Out of view it is parked: it digs from where it was last streamed, so its dig (driven, so drawn wherever it is)
	-- and its mark over the hole still come.
	local feet = EnemiesController.GetPosition(run.InstanceId)
	if not feet then return end
	local from = EnemiesController.GetCFrame(run.InstanceId) or CFrame.new(feet)
	stopJingle(run)
	local startedAt = TimeCore.EnemyClock
	run.DigStartedAt = startedAt
	run.DigSeconds = seconds
	run.DigFrom = from
	run.NextDirtAt = startedAt
	treasureFx.StartDig(run.Kit, from.Position, seconds)
	local claw = { IsLooped = true, Speed = Tune.DIG_CLIP_SPEED }
	-- A set with no Slam claws with its Attack (the mummies' overhand chop).
	if not EnemiesController.PlayClip(run.InstanceId, Tune.DIG_CLIP, claw) then
		EnemiesController.PlayClip(run.InstanceId, "Attack", claw)
	end
	EnemiesController.Drive(run.InstanceId, function(now: number): CFrame?
		return (treasureFx.DigFrame(from, now - startedAt, seconds))
	end)
end

-- Its puffs while it claws; under the floor, its glints and outline go and it stops clawing.
local function stepDig(run: TRun, now: number)
	local startedAt = run.DigStartedAt
	local from = run.DigFrom
	if not startedAt or not from then return end
	local age = now - startedAt
	local clawSeconds = run.DigSeconds * treasureFx.DIG_SHARE
	if age < clawSeconds and now >= run.NextDirtAt then
		run.NextDirtAt = now + Tune.DIRT_EVERY
		treasureFx.DigPuff(run.Kit, from.Position)
		SoundsCore.PlayWorldNamed(SOUNDS, "DigClaw", from.Position)
	end
	if not run.HasDived and age >= clawSeconds then
		run.HasDived = true
		SoundsCore.PlayWorldNamed(SOUNDS, "Dive", from.Position)
	end

	local _, isUnder = treasureFx.DigFrame(from, age, run.DigSeconds)
	if run.IsBuried or not isUnder then return end
	run.IsBuried = true
	EnemiesController.SetBuried(run.InstanceId, true)
	EnemiesController.StopClip(run.InstanceId, Tune.DIG_CLIP, 0.2)
end

-- Once a frame from EventsController's step (PreRender).
function Treasure.Step()
	local now = TimeCore.EnemyClock
	local clock = os.clock()
	for instanceId, run in runs do
		local cframe = EnemiesController.GetCFrame(instanceId)
		treasureFx.Run(run.Kit, if run.IsBuried then nil else cframe)
		stepJingle(run, if cframe then cframe.Position + Vector3.yAxis * treasureFx.BODY_UP else nil, clock)
		stepDig(run, now)
	end
	if #fading > 0 then stepFading(clock) end

	treasureFx.Step(TimeCore.TimeScale)
end

-- The jackpot as it falls at `feet`, and this player's share fountained into them.
local function jackpot(run: TRun, feet: Vector3, amount: number)
	treasureFx.Jackpot(run.Kit, feet)
	playLoot(run, "Jackpot", feet + Vector3.yAxis * treasureFx.BODY_UP)
	local camera = Workspace.CurrentCamera
	if camera and (camera.Focus.Position - feet).Magnitude < Tune.PUNCH_STUDS then
		fovPunch.Punch(Tune.PUNCH_DEGREES, Tune.PUNCH_SECONDS)
	end
	if amount <= 0 then return end

	CoinsController.Throw(feet, amount, isGem(run), "Fountain", nil)
	showPaid(run, feet, amount)
end

-- Its mark on the screen, pointing at its head (where it dug in, once under), ticking over its last seconds before it
-- digs and going while it digs.
local function addMark(run: TRun)
	local instanceId = run.InstanceId
	EdgeMarkController.Add(instanceId, {
		Picture = if isGem(run) then EIcons.GemZombie else EIcons.GoldZombie,
		Accent = run.Treasure.Color,
		Height = Tune.MARK_UP,
		Where = function(): Vector3?
			local from = run.DigFrom
			if run.IsBuried and from then return from.Position end
			-- Out of view it is parked: marked where it was last streamed (sent wherever it is).
			local cframe = EnemiesController.GetCFrame(instanceId)
			local feet = if cframe then cframe.Position else EnemiesController.GetPosition(instanceId)
			return if feet then feet + Vector3.yAxis * Tune.MARK_UP else nil
		end,
		Alarm = function(): number?
			if bar.IsDigging then return 0 end
			return bar.DigAt - TimeCore.GameClock
		end,
	})
end

ServerNetworkEvents.TreasureStarted.On(function(instanceId: number, dataId: number, seconds: number)
	local enemyData = ENEMIES[dataId]
	local treasure = if enemyData then enemyData.Treasure else nil
	if not enemyData or not treasure or runs[instanceId] then return end
	local run: TRun = {
		InstanceId = instanceId,
		Data = enemyData,
		Treasure = treasure,
		Kit = treasureFx.Kit(treasure.Currency),
		DigStartedAt = nil,
		DigSeconds = 0,
		NextDirtAt = 0,
		DigFrom = nil,
		IsBuried = false,
		HasDived = false,
		RunSound = nil,
		RunVolume = 0,
		RunStartedAt = 0,
		HasStopped = false,
	}
	runs[instanceId] = run
	bar.DataId = dataId
	bar.Health = 1
	bar.DigAt = TimeCore.GameClock + seconds
	bar.IsDigging = false
	bar.FirstId, bar.FirstShare, bar.FirstCut = 0, 0, 0
	bar.SecondId, bar.SecondShare, bar.SecondCut = 0, 0, 0
	bar.OwnShare, bar.OwnCut, bar.OwnSpilled = 0, 0, 0
	bar.Outcome, bar.Paid = -1, 0
	-- A run just started sends its whole RunSeconds; a catch-up for a player arriving mid-run (EventsService.SendState)
	-- sends what is left, and nothing sounds on load.
	if seconds >= treasure.RunSeconds - 0.05 then
		SoundsCore.PlayFlatNamed(CALL_SOUNDS, if isGem(run) then "GemArrive" else "GoldArrive")
	end
	addMark(run)
	Treasure.OnStarted:Fire(enemyData)
end)

ServerNetworkEvents.TreasureSpill.On(function(instanceId: number, position: Vector3, player: Player, amount: number)
	local run = runs[instanceId]
	if not run or amount <= 0 then return end
	local feet = feetOf(instanceId, position)
	treasureFx.Spill(run.Kit, feet)
	playLoot(run, "Spill", feet + Vector3.yAxis * treasureFx.BODY_UP)
	CoinsController.Throw(feet, amount, isGem(run), "Spill", player)
	EdgeMarkController.Hit(instanceId)
	if player ~= LocalPlayer then return end
	showPaid(run, feet, amount)
	bar.OwnSpilled += amount
end)

ServerNetworkEvents.TreasureShares.On(
	function(
		instanceId: number,
		health: number,
		firstId: number,
		firstShare: number,
		firstCut: number,
		secondId: number,
		secondShare: number,
		secondCut: number,
		ownShare: number,
		ownCut: number
	)
		if not runs[instanceId] then return end
		bar.Health = health
		bar.FirstId, bar.FirstShare, bar.FirstCut = firstId, firstShare, firstCut
		bar.SecondId, bar.SecondShare, bar.SecondCut = secondId, secondShare, secondCut
		bar.OwnShare, bar.OwnCut = ownShare, ownCut
	end
)

ServerNetworkEvents.TreasureDigging.On(function(instanceId: number, seconds: number)
	local run = runs[instanceId]
	if not run then return end
	bar.IsDigging = true
	bar.DigAt = TimeCore.GameClock
	startDig(run, seconds)
end)

ServerNetworkEvents.TreasureEnded.On(
	function(instanceId: number, dataId: number, outcome: number, position: Vector3, amount: number)
		local run = runs[instanceId]
		if run then
			bar.Outcome = outcome
			bar.Paid = bar.OwnSpilled + amount
			if outcome == EOutcome.Killed then bar.Health = 0 end
			endRun(run)
			EdgeMarkController.End(
				instanceId,
				if outcome == EOutcome.Killed then "Done" elseif outcome == EOutcome.DugOut then "Lost" else "Gone"
			)
			if outcome == EOutcome.Killed then
				jackpot(run, position, amount)
			elseif outcome == EOutcome.DugOut then
				local hole = if run.DigFrom then run.DigFrom.Position else position
				treasureFx.Escape(run.Kit, hole)
				SoundsCore.PlayWorldNamed(SOUNDS, "Escape", hole)
			end
		end

		local enemyData = ENEMIES[dataId]
		if enemyData then Treasure.OnEnded:Fire(enemyData, outcome, amount) end
	end
)

return Treasure
