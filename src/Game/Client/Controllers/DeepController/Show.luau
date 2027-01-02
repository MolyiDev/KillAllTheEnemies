-- What is drawn of the map after wave 20 (Utils/coreLava), handed over by DeepController alone: the stages with their
-- shakes and what they do to the map's own crystals, the bursts under players, the Core's flood and the strips torn out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local MapCrystalsController = require(script.Parent.Parent.MapCrystalsController)
local coreLavaModule = require(script.Parent.Parent.Parent.Utils.coreLava)
local coreSafe = require(script.Parent.Parent.Parent.Utils.coreSafe)
local giantLens = require(script.Parent.Parent.Parent.Utils.giantLens)
local tideSafe = require(script.Parent.Parent.Parent.Utils.tideSafe)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)

-- Its flood and its torn strips come with the later stages' drawing: asked for before they are called.
local coreLava: any = coreLavaModule

local Tune = table.freeze({
	-- The view shakes full within NEAR studs of a blow of the ground, and by LEAST of it past REACH: it is felt all over.
	NEAR = 40,
	REACH = 200,
	LEAST = 0.25,
	ROUGHNESS = 0.4,
})

local Show = {}

local steppedAt = 0

local function feel(at: Vector3, shake: number, seconds: number, punch: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.NEAR) / (Tune.REACH - Tune.NEAR), 0, 1 - Tune.LEAST)
	CameraController.Shake(shake * share, Tune.ROUGHNESS, seconds)
	if punch then fovPunch.Punch(punch * share, seconds * 0.6) end
end

-- The map comes to `stage`, `since` seconds after that began.
function Show.Start(mapName: string, stage: number, since: number)
	local raw = DeepCore.Raw(mapName, stage)
	if not raw then return end
	-- Come in on it, with nothing made ready before.
	warmAssets.Ground()
	coreLava.Hook(feel, MapCrystalsController.Blue(DeepCore.Drained(mapName, stage)))
	-- By its own number, whichever ground it is played on: the last stage is the one before's ground, dead.
	coreLava.Start(mapName, raw, since, stage)
end

-- One step toward the stage after this one being ready to draw: false once it is.
function Show.Prepare(): boolean
	warmAssets.Ground()
	return coreLava.Prepare()
end

function Show.Clear()
	MapCrystalsController.Unblue()
	tideSafe.Clear()
	coreLava.Clear()
end

function Show.Step(dt: number, scale: number)
	coreLava.Step(dt, scale)
	-- What stays is marked from the first of a tide, before the giant is up and after he is gone; never over a scene of his.
	if giantLens.IsOn() then
		tideSafe.Clear()
		if giantLens.IsGliding() then
			-- (They go out as the lens leaves: the match's own time stands.)
			coreSafe.LetGo()
			dt = math.min(os.clock() - steppedAt, 0.1)
		else
			coreSafe.Clear()
		end
	else
		tideSafe.Step(dt)
	end
	steppedAt = os.clock()
	coreSafe.StepAlone(dt)
end

function Show.Burst(at: Vector3, seconds: number)
	if coreLava.Burst then coreLava.Burst(at, seconds, DeepCore.Burst.RADIUS) end
end

function Show.Flood(level: number, seconds: number)
	if coreLava.Flood then coreLava.Flood(level, seconds) end
end

function Show.Ebb()
	if coreLava.Ebb then coreLava.Ebb() end
end

-- The tide of a giant's fight, once a frame while there is one: `number` is the giant's in the run.
function Show.Tide(phase: number, seconds: number, number: number)
	if coreLava.Tide then coreLava.Tide(phase, seconds, number) end
end

-- None of it is left. `isFallen`: it ran back to its end, and the platforms that came as it did stay.
function Show.TideEnd(isFallen: boolean)
	if coreLava.TideEnd then coreLava.TideEnd(isFallen) end
end

function Show.Sink(number: number, seconds: number)
	if coreLava.Sink then coreLava.Sink(number, seconds) end
end

-- One step toward the next giant's tide being ready to draw: false once it is.
function Show.TideReady(): boolean
	return coreLava.TideReady ~= nil and coreLava.TideReady()
end

function Show.Tear(mapName: string, number: number, seconds: number)
	local tear = DeepCore.Tears(mapName)[number]
	if not coreLava.Tear or not tear then return end
	coreLava.Tear(tear.At, tear.Yaw, tear.Long, tear.Wide, seconds, DeepCore.TEAR_SECONDS)
end

return Show
