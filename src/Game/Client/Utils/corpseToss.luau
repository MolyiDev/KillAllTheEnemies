-- A creature's corpse thrown by what killed it (EnemiesController's clip corpses: a body with no R6 limbs to ragdoll):
-- out of a blast (Utils/blasts), on the flight a bat sent it on (Utils/launches), or knocked out of the air by a shot (a
-- leaping Cave Scorpion), its Death clip playing on it all the way. It turns whole times over, so it comes down the way its clip lies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local launches = require(script.Parent.Parent.Parent.GlobalClient.Utils.launches)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local corpseToss = {}

local Tune = table.freeze({
	-- A blast's throw, studs a second out and up (EnemiesController's ragdolls'), as hard as LEAST of it at its edge.
	OUT = 26,
	UP = 38,
	LEAST = 0.45,
	GRAVITY_SCALE = 0.6,
	BLAST_TURNS = 1,
	BAT_TURNS = 2,
	-- Thrown up slower than this it is not thrown.
	UP_MIN = 1,
	-- Killed this far off its floor it was in the air: knocked back the way the shot came at these, turning over.
	AIR_MIN = 1,
	AIR_OUT = 24,
	AIR_UP = 20,
	-- A flier shot down drops under where it was, on the floor this long after: its Death clip lands then, turns over by
	-- itself and skids (pteroTune.FALL).
	FALL_SECONDS = 0.45,
})

export type TToss = {
	From: CFrame,
	Velocity: Vector3,
	Gravity: number,
	Seconds: number,
	Axis: Vector3,
	Turn: number,
	Middle: Vector3,
	Age: number,
}

-- The throw of a body standing at `cframe` whose middle is `middle` over its feet, nil when nothing threw it, and what
-- comes over it in place of the ash (a fire's); `floorOf(at, fallback)` is the floor's height under a point. `from`:
-- where its killer stands; `isFlier`: it falls by its own clip.
function corpseToss.Start(
	cframe: CFrame,
	middle: number,
	launch: launches.TLaunch?,
	floorOf: (at: Vector3, fallback: number) -> number,
	from: Vector3?,
	isFlier: boolean?
): (TToss?, Color3?)
	local feet = cframe.Position
	local center = feet + Vector3.new(0, middle, 0)
	local velocity: Vector3
	local gravity = TimeCore.GRAVITY * Tune.GRAVITY_SCALE
	local turns = Tune.BLAST_TURNS
	local ash: Color3? = nil
	if launch then
		local flight = launch.Flight
		velocity = flight.Way * flight.Speed + Vector3.yAxis * flight.Up
		gravity = flight.Gravity
		turns = Tune.BAT_TURNS
	else
		local blastAt, closeness, burn, lift = blasts.Near(center)
		local height = if blastAt then 0 else feet.Y - floorOf(feet, feet.Y)
		if not blastAt and height < Tune.AIR_MIN then return nil, nil end
		if not blastAt and isFlier then
			return {
				From = cframe,
				Velocity = Vector3.zero,
				Gravity = 2 * height / (Tune.FALL_SECONDS * Tune.FALL_SECONDS),
				Seconds = Tune.FALL_SECONDS,
				Axis = Vector3.xAxis,
				Turn = 0,
				Middle = Vector3.new(0, middle, 0),
				Age = 0,
			},
				nil
		end
		local origin = blastAt or from or center
		local away = Vector3.new(center.X - origin.X, 0, center.Z - origin.Z)
		local way = if away.Magnitude > 0.1 then away.Unit else -cframe.LookVector
		if blastAt then
			local force = (Tune.LEAST + (1 - Tune.LEAST) * closeness) * (0.85 + math.random() * 0.3)
			velocity = (way * Tune.OUT + Vector3.yAxis * (Tune.UP * lift)) * force
			if burn then ash = burn.AshColor end
		else
			velocity = (way * Tune.AIR_OUT + Vector3.yAxis * Tune.AIR_UP) * (0.85 + math.random() * 0.3)
		end
	end
	if velocity.Y <= Tune.UP_MIN then return nil, ash end

	-- Down on the floor under where it would come down on the level: past an edge it falls on to the floor below.
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local floorY = floorOf(feet + flat * (2 * velocity.Y / gravity), feet.Y)
	local fall = math.max(velocity.Y * velocity.Y + 2 * gravity * (feet.Y - floorY), 0)

	return {
		From = cframe,
		Velocity = velocity,
		Gravity = gravity,
		Seconds = (velocity.Y + math.sqrt(fall)) / gravity,
		Axis = if flat.Magnitude > 1e-3 then Vector3.yAxis:Cross(flat.Unit) else Vector3.xAxis,
		Turn = 2 * math.pi * turns,
		Middle = Vector3.new(0, middle, 0),
		Age = 0,
	},
		ash
end

-- The body's ground frame `dt` further on, and whether it has landed.
function corpseToss.Step(toss: TToss, dt: number): (CFrame, boolean)
	toss.Age = math.min(toss.Age + dt, toss.Seconds)
	local t = toss.Age
	local at = toss.From.Position + toss.Velocity * t - Vector3.yAxis * (0.5 * toss.Gravity * t * t)
	local turned = CFrame.fromAxisAngle(toss.Axis, toss.Turn * t / math.max(toss.Seconds, 1e-3))
	return CFrame.new(at + toss.Middle) * turned * CFrame.new(-toss.Middle) * toss.From.Rotation, t >= toss.Seconds
end

return corpseToss
