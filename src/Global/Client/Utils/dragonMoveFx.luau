-- What the Dragon's two movements throw: dust off the young dragon's feet and under a beating wing, the embers a stroke
-- shakes off the wings' tips, the lick of fire it breathes standing about, and the puff it goes in. All of it is the dragon
-- fire's own kit (dragonFireFx), so without that kit it draws nothing. No --!native: this is engine calls end to end.
local dragonFireFx = require(script.Parent.dragonFireFx)
local fxBudget = require(script.Parent.fxBudget)
local houseFire = require(script.Parent.houseFire)

local dragonMoveFx = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The dust sits this far over the floor. A step's is this big by how hard it is; a landing's ring has this many.
	LIFT = 0.12,
	STEP_LEAST = 0.12,
	STEP_MORE = 0.16,
	-- Kicked out low, by chance to a side: thrown straight up it hung in the air like smoke.
	STEP_RISE = 0.25,
	LAND_PUFFS = 5,
	LAND_OUT = 1.5,
	LAND_SIZE = 0.5,
	GUST_PUFFS = 4,
	GUST_OUT = 1.9,
	GUST_SIZE = 0.42,
	-- Nothing small is thrown further than this from the camera (fxBudget says the rest).
	SMALL = 90,
	-- An ember: a fire's own voxel, small and slow to fall behind. This many boxes throw everybody's.
	EMBER = {
		Size = 0.34,
		Life = NumberRange.new(0.45, 0.9),
		Speed = NumberRange.new(0.5, 2.5),
		Spread = 60,
		Rise = 2.5,
		Drag = 1.5,
	},
	EMBER_HOSTS = 8,
	GONE = { Embers = 9, Smoke = 4, Sparks = 5 },
	GONE_SIZE = 0.8,
})
local DUST = table.freeze({ Dust = 1 }) :: { [string]: number }

local random = Random.new()
local emberPool = dragonFireFx.NewPool(function()
	return dragonFireFx.NewHost("WingEmbers", Vector3.one * 0.2, {
		Ember = function(emitter)
			houseFire.Tongue(emitter, Tune.EMBER)
			emitter.Color = houseFire.LATE_RAMP
		end,
	})
end)

local function isNear(at: Vector3): boolean
	return fxBudget.IsDrawn(at) and (workspace.CurrentCamera.CFrame.Position - at).Magnitude < Tune.SMALL
end

-- A foot set down at `at`, `strength` hard (0 to 1), by one `size` times an avatar's.
function dragonMoveFx.Step(at: Vector3, strength: number, size: number)
	if strength < 0.3 or not isNear(at) then return end
	local angle = random:NextNumber(0, 2 * math.pi)
	local way = Vector3.new(math.cos(angle), Tune.STEP_RISE, math.sin(angle)).Unit
	dragonFireFx.Burst("Dust", DUST, at + UP * Tune.LIFT, way, (Tune.STEP_LEAST + Tune.STEP_MORE * strength) * size)
end

-- Dust thrown out round `at`, each puff off its place by chance: never a fixed ring of directions.
local function ring(at: Vector3, puffs: number, out: number, size: number)
	if not fxBudget.IsDrawn(at) then return end
	local start = random:NextNumber(0, 2 * math.pi)
	for index = 1, puffs do
		local angle = start + (index + random:NextNumber(-0.3, 0.3)) / puffs * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		dragonFireFx.Burst("Dust", DUST, at + way * out + UP * Tune.LIFT, (way + UP * 0.2).Unit, size)
	end
end

function dragonMoveFx.Land(at: Vector3, strength: number, size: number)
	local hard = 0.55 + 0.45 * strength
	ring(at, Tune.LAND_PUFFS, Tune.LAND_OUT * size, Tune.LAND_SIZE * size * hard)
end

-- The air of a stroke on the floor at `at`, `strength` of it (it thins with height).
function dragonMoveFx.Gust(at: Vector3, strength: number, size: number)
	if strength < 0.15 then return end
	ring(
		at,
		math.max(2, math.round(Tune.GUST_PUFFS * strength)),
		Tune.GUST_OUT * size,
		Tune.GUST_SIZE * size * (0.5 + 0.5 * strength)
	)
end

-- One ember let go of at `at`.
function dragonMoveFx.Ember(at: Vector3)
	if not isNear(at) then return end
	-- (each stays where it let its ember go until that is out: dragonFireFx's head)
	local host = dragonFireFx.Rested(emberPool, Tune.EMBER_HOSTS)
	if not host then return end
	host.Part.CFrame = CFrame.new(at)
	dragonFireFx.Feed(host, "Ember", 1, true)
end

-- Gone, in a breath of its own smoke.
function dragonMoveFx.Gone(at: Vector3, size: number)
	if fxBudget.IsDrawn(at) then dragonFireFx.Burst("Burst", Tune.GONE, at, UP, Tune.GONE_SIZE * size) end
end

-- The lick of fire from `mouth` (asked every frame), until LickEnd.
function dragonMoveFx.Lick(key: any, mouth: () -> CFrame, size: number)
	dragonFireFx.Breath(key, mouth, 4.6 * size, 1.3 * size)
end

function dragonMoveFx.LickEnd(key: any)
	dragonFireFx.BreathEnd(key)
end

return dragonMoveFx
