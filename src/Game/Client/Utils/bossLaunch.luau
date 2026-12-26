-- A boss killed by a mega dap (EmotesController.IsLaunching): never its own death, but thrown off its feet away from the
-- hands, over and over, far past the map's edge, until it is a star. EnemiesController flies its corpse by Start and Step;
-- BossController gets the way out ready while the two run at each other (Ready) and tells the rest.
-- Under a rock roof there is no sky to go out in and down the cave a wall stops it: it goes straight up into the rock,
-- sticks there by its head with its legs going, and is through like a cork. The hole it leaves stays for the run, as
-- whatever drills in there leaves one, and the star winks in the dark of it.
-- It ends as skyExit does, pushed off along the camera's line: a mesh is never sized (EnemiesController's header).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local GlobalClient = Players.LocalPlayer.PlayerScripts.GlobalClient
local GraphicsQualityController = require(GlobalClient.Controllers.GraphicsQualityController)
local blasts = require(GlobalClient.Utils.blasts)
local dapFx = require(GlobalClient.Utils.dapFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local bossLaunch = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- Out of the hands' way at OUT studs a second and up at RISE, pulled back at PULL: over the cliffs round a map by the
	-- time it is at them, and low enough over the horizon that whoever does not look up sees it go.
	SECONDS = 2.1,
	OUT = 38,
	RISE = 40,
	PULL = 21,
	-- Head over heels, radians a second, and round itself.
	TUMBLE = 7.4,
	ROLL = 1.9,
	-- From this share of its flight on it goes away faster than it flies, to this many times as far.
	SHRINK_FROM = 0.68,
	SHRINK = 9,
	-- Never drawn past this share of what this client draws, nor this far.
	DRAWN = 0.88,
	FAR = 2200,
	-- White on the blow for WHITE seconds, falling over WHITE_FALL, and again over its last WHITE_LAST.
	WHITE = 0.07,
	WHITE_FALL = 0.16,
	WHITE_LAST = 0.35,
	-- Its star's size, a share of how far off it is.
	STAR = 0.2,
	-- And no further off than this, on the same line: past it the air takes its white.
	STAR_FAR = 170,
	-- Under a roof: this long to the rock, this much of the way across toward it; stuck in it by the head, legs going and
	-- the rock crumbling, until it gives this long after the throw; on up out of sight this long after that, and its star.
	ROOF_SECONDS = 0.45,
	ROOF_OUT = 14,
	ROOF_GIVES = 1.25,
	ROOF_ON = 0.3,
	ROOF_STAR = 0.75,
	ROOF_STAR_SIZE = 17,
	-- How far of its own height (its middle to its feet) it hangs under the rock, and how hard it kicks there.
	ROOF_HANG = 0.95,
	KICK = 0.16,
	KICK_RATE = 27,
	-- A way out got ready is its own while it stands within this of it.
	READY_NEAR = 45,
	-- The star's cue starts this long before it.
	STAR_LEAD = 0.08,
	HOLE = "Mega",
	RADIUS = 11,
	-- The hole goes on cooling (boreFx has to be stepped) this long.
	COOLS = 18,
	-- Under the floor (a dive), it comes up out of it.
	BURIED = 4,
})

-- The rock over `At`, a point of the floor.
type TRoof = { At: Vector3, High: number, Color: Color3? }
export type TFlight = {
	-- The ground frame it stood in, and its middle over that.
	From: CFrame,
	Middle: Vector3,
	Way: Vector3,
	Age: number,
	Seconds: number,
	Roof: TRoof?,
	Runner: boreFx.TRunner?,
	IsThrough: boolean,
	-- Heard hitting the roof, and going out.
	IsStuckHeard: boolean,
	IsStarHeard: boolean,
	IsGone: boolean,
}

local ready: TRoof? = nil
local coolsFor = 0

-- As loud for everybody, but for what the rock does.
local function hear(name: string, at: Vector3?)
	if at then
		SoundsCore.PlayWorldNamed("Emotes", name, at)
	else
		SoundsCore.PlayFlatNamed("Emotes", name)
	end
end

local function wayFrom(hands: Vector3?, frame: CFrame): Vector3
	local away = if hands then (frame.Position - hands) * FLAT else Vector3.zero
	-- With the hands right under it, backwards: a body faces its +Z.
	return if away.Magnitude > 1 then away.Unit else (frame.LookVector * FLAT).Unit
end

local function roofOf(feet: Vector3, way: Vector3): TRoof?
	if not bore.HasRoof() then return nil end
	local at = feet + way * Tune.ROOF_OUT
	local high, color = bore.RoofOver(at)
	if not high then return nil end
	-- Where none can be cut it breaks out through plain rock (boreFx.Break's crust).
	boreHoles.Make(Tune.HOLE, at, true, false)
	return { At = at, High = high, Color = color }
end

-- A mega dap's hands are about to meet at `hands` with a boss standing at `feet`: its way out through a roof is cut ahead,
-- a little a frame (boreHoles). Nothing on a map with a sky.
function bossLaunch.Ready(hands: Vector3, feet: Vector3)
	ready = roofOf(feet, wayFrom(hands, CFrame.new(feet)))
	if ready then coolsFor = math.max(coolsFor, 4) end
end

-- The flight of a body that stood in `frame` (its feet on the floor at `floorY`), its middle `middle` over them.
function bossLaunch.Start(frame: CFrame, middle: number, floorY: number): TFlight
	if frame.Position.Y < floorY - Tune.BURIED then
		frame += UP * (floorY - frame.Position.Y)
	end
	local way = wayFrom(blasts.Near(frame.Position + UP * middle), frame)
	local roof = ready
	ready = nil
	if roof and ((roof.At - frame.Position) * FLAT).Magnitude > Tune.READY_NEAR then roof = nil end
	roof = roof or roofOf(frame.Position, way)
	if not roof then hear("Fly") end
	return {
		From = frame,
		Middle = UP * middle,
		Way = way,
		Age = 0,
		Seconds = if roof then Tune.ROOF_GIVES + Tune.ROOF_STAR else Tune.SECONDS,
		Roof = roof,
		Runner = if roof then boreFx.NewRunner(Tune.RADIUS) else nil,
		IsThrough = false,
		IsStuckHeard = false,
		IsStarHeard = false,
		IsGone = false,
	}
end

-- White at `t` of a flight `seconds` long, 0 to 1.
local function whiteAt(t: number, seconds: number): number
	local first = 1 - math.clamp((t - Tune.WHITE) / Tune.WHITE_FALL, 0, 1)
	local last = math.clamp(1 - (seconds - t) / Tune.WHITE_LAST, 0, 1)
	return math.max(first, last)
end

-- `turn` of the body about its middle, that middle at `center`.
local function placed(flight: TFlight, center: Vector3, turn: CFrame): CFrame
	return CFrame.new(center) * turn * CFrame.new(-flight.Middle) * flight.From.Rotation
end

local function throughRoof(flight: TFlight, roof: TRoof): (CFrame?, number, boolean)
	local t = flight.Age
	local runner = flight.Runner
	local from = flight.From.Position + flight.Middle
	local over = Vector3.new(roof.At.X, roof.At.Y + roof.High, roof.At.Z)
	local hang = over - flight.Middle * Tune.ROOF_HANG
	if t >= Tune.ROOF_GIVES and not flight.IsThrough and runner then
		flight.IsThrough = true
		hear("Through", over)
		coolsFor = Tune.COOLS
		boreFx.Break(runner, over, roof.At.Y, roof.Color)
		boreFx.Through(runner, roof.At.Y)
		boreFx.FreeRunner(runner)
	end
	if t >= flight.Seconds then
		dapFx.Star(over - UP * 1.5, Tune.ROOF_STAR_SIZE)
		return nil, 1, true
	end
	if t > Tune.ROOF_GIVES + Tune.ROOF_ON then return nil, 1, false end

	-- Its head to the rock: a body faces its +Z.
	local u = math.min(t / Tune.ROOF_SECONDS, 1)
	local center = from:Lerp(hang, u ^ 0.8)
	local turn = CFrame.fromAxisAngle(UP, 7 * u) * CFrame.fromAxisAngle(flight.From.RightVector, -math.rad(80) * u)
	if t > Tune.ROOF_GIVES then
		center += UP * (roof.High * 1.2 * (t - Tune.ROOF_GIVES) / Tune.ROOF_ON)
	elseif u >= 1 then
		if not flight.IsStuckHeard then
			flight.IsStuckHeard = true
			hear("Stuck", over)
		end
		if runner then boreFx.Crumble(runner, over, (t - Tune.ROOF_SECONDS) / (Tune.ROOF_GIVES - Tune.ROOF_SECONDS)) end
		-- Harder and harder at it.
		local hard = Tune.KICK * (0.4 + 0.6 * (t - Tune.ROOF_SECONDS) / (Tune.ROOF_GIVES - Tune.ROOF_SECONDS))
		local kick = (t - Tune.ROOF_SECONDS) * Tune.KICK_RATE
		turn = CFrame.Angles(hard * math.sin(kick), 0, hard * math.cos(kick * 0.8)) * turn
		center += UP * (math.abs(math.sin(kick * 0.5)) * 0.8)
	end

	return placed(flight, center, turn), whiteAt(t, math.huge), false
end

-- `dt` of the match's clock on: the ground frame to draw it in (nil: out of sight), how white it is, and whether it is
-- over, when it has gone out as a star.
function bossLaunch.Step(flight: TFlight, dt: number): (CFrame?, number, boolean)
	flight.Age = math.min(flight.Age + dt, flight.Seconds)
	if not flight.IsStarHeard and flight.Age >= flight.Seconds - Tune.STAR_LEAD then
		flight.IsStarHeard = true
		hear("Star")
	end
	local roof = flight.Roof
	if roof then return throughRoof(flight, roof) end

	local t = flight.Age
	local center = flight.From.Position
		+ flight.Middle
		+ flight.Way * (Tune.OUT * t)
		+ UP * (Tune.RISE * t - 0.5 * Tune.PULL * t * t)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local off = center - eye
	local depth = math.max(off.Magnitude, 1)
	local u = math.clamp((t / flight.Seconds - Tune.SHRINK_FROM) / (1 - Tune.SHRINK_FROM), 0, 1)
	local most = math.min(GraphicsQualityController.DrawnStuds() * Tune.DRAWN, Tune.FAR)
	local far = math.min(depth * (1 + (Tune.SHRINK - 1) * u * u), math.max(most, depth))
	center = eye + off * (far / depth)
	if t >= flight.Seconds then
		local near = math.min(far, Tune.STAR_FAR)
		dapFx.Star(eye + off * (near / depth), near * Tune.STAR)
		return nil, 1, true
	end

	local over = UP:Cross(flight.Way)
	local turn = CFrame.fromAxisAngle(over, Tune.TUMBLE * t) * CFrame.fromAxisAngle(UP, Tune.ROLL * t)
	if dt > 0 then dapFx.Wake(center - (flight.Way * Tune.OUT + UP * Tune.RISE) * 0.1, t / flight.Seconds, dt) end
	return placed(flight, center, turn), whiteAt(t, flight.Seconds), false
end

-- Once a frame at `scale` (the match's clock): a hole on its way or left hot goes on.
function bossLaunch.Update(dt: number, scale: number)
	if coolsFor <= 0 then return end
	coolsFor -= dt * scale
	boreFx.Step(scale)
end

return bossLaunch
