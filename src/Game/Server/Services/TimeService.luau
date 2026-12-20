-- The match's clock for everybody. Every change to the server's TimeCore scale goes through here and is mirrored to
-- every client (TimeController), eased the same way, so a pause, a pick's hold or the console's time scale slows
-- both sides at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkGame = Network.Server.Game

local Tune = table.freeze({
	-- A beat of slow motion: down to this share of the speed in SLOW_IN, held SLOW_HOLD, back over SLOW_OUT (real
	-- seconds). The match runs about 0.7 s of game time behind real time after it.
	SLOW_SCALE = 0.25,
	SLOW_IN_SECONDS = 0.08,
	SLOW_HOLD_SECONDS = 0.5,
	SLOW_OUT_SECONDS = 0.6,
})

local TimeService = {}

-- The os.clock the slow motion lets go at, 0 for none, and how long it takes to let go.
local slowEndsAt = 0
local slowOutSeconds = Tune.SLOW_OUT_SECONDS

local function sync(seconds: number)
	ServerNetworkGame.TimeScale.FireAll(TimeCore.GetTargetTimeScale(), seconds, TimeCore.EnemyTimeScale)
end

function TimeService.SetTimeScale(value: number)
	TimeCore.SetTimeScale(value)
	sync(0)
end

function TimeService.SetManualPause(isPaused: boolean)
	TimeCore.SetManualPause(isPaused)
	sync(0)
end

function TimeService.SetMenuPause(isPaused: boolean)
	if TimeCore.IsMenuPaused == isPaused then return end
	TimeCore.SetMenuPause(isPaused)
	sync(0)
end

function TimeService.SetEnemiesPaused(isPaused: boolean)
	TimeCore.SetEnemiesPaused(isPaused)
	sync(0)
end

-- Stops the whole match at once for a boss's intro, or lets it go at once (BossIntroService).
function TimeService.SetCutscene(isCutscene: boolean)
	if TimeCore.IsCutscene == isCutscene then return end
	TimeCore.SetCutscene(isCutscene)
	sync(0)
end

-- A beat of slow motion for everybody: a boss falling at Tune's, an execution's beat at its own (BossesCore's
-- EXECUTION_SLOW: scale, and real seconds in, held and out). Another one while it holds holds it longer.
function TimeService.SlowMotion(beat: BossesCore.TSlowBeat?)
	local scale = if beat then beat.Scale else Tune.SLOW_SCALE
	local easeIn = if beat then beat.In else Tune.SLOW_IN_SECONDS
	local hold = if beat then beat.Hold else Tune.SLOW_HOLD_SECONDS
	-- one already holding keeps the slower of the two
	local held = if slowEndsAt > 0 then TimeCore.SlowScale else 1
	slowEndsAt = math.max(slowEndsAt, os.clock() + easeIn + hold)
	slowOutSeconds = if beat then beat.Out else Tune.SLOW_OUT_SECONDS
	TimeCore.SetSlowScale(math.min(scale, held), easeIn)
	sync(easeIn)
end

-- The slow motion holding lets go `afterSeconds` (real) from now, over `outSeconds`, however long it was held for (the
-- tutorial's Orbital Cannon: time comes back as its scene ends).
function TimeService.EndSlowMotion(afterSeconds: number, outSeconds: number)
	if slowEndsAt == 0 then return end
	slowEndsAt = os.clock() + afterSeconds
	slowOutSeconds = outSeconds
end

-- The monsters' clock at `scale` of the match's (1 gives it back), under a slow motion that slows the rest less: the
-- tutorial's T-Rex crawls through the Cannon's scene while the beam's own second of game time runs out.
function TimeService.SetEnemyCrawl(scale: number)
	TimeCore.SetEnemyTimeScale(scale)
	sync(0)
end

-- A new run: the clocks start over at full speed.
function TimeService.Reset()
	slowEndsAt = 0
	TimeCore.Reset()
	sync(0)
end

RunService.Heartbeat:Connect(function()
	if slowEndsAt == 0 or os.clock() < slowEndsAt then return end
	slowEndsAt = 0
	TimeCore.SetSlowScale(1, slowOutSeconds)
	sync(slowOutSeconds)
end)

TimeService.OnPlayerConnected = function(player: Player)
	ServerNetworkGame.TimeScale.Fire(player, TimeCore.GetTargetTimeScale(), 0, TimeCore.EnemyTimeScale)
end :: TPlayerEvents.OnPlayerConnected

return Ignis.Register(TimeService)
