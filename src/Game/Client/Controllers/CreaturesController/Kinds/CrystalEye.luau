-- The Crystal Eye as this client draws it: its beam, from the moment the server says it is on its way (told to everybody,
-- whether they hold the body or not: ECreatureActs.EyeBeam), leaving its pupil as its clip carries it; what a shot that
-- kills it holding its light sets off; its blades. The drawing is crystalEyeFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local crystalEyeFx = require(script.Parent.Parent.Parent.Parent.Utils.crystalEyeFx)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- How long the beam burns (CreaturesService's CrystalEye) and where it leaves the eye, off its Eye bone
	-- (clips/CrystalEye.json `places`); with no rig posed here, this high and far ahead of its feet.
	BURN = 0.8,
	PUPIL = 1.625,
	HIGH = 3.4,
	AHEAD = 1.6,
	-- Its Stab's blades: how far ahead and to each side of its feet they come down, in the clip's own time.
	BLADE_AHEAD = 6.6,
	BLADE_SIDE = 1.5,
	STAB_SEEN = 90,
})

local CrystalEye: Types.TCreatureKind = {}

local beams: { [number]: crystalEyeFx.TBeam } = {}

-- Where body `id`'s pupil is this frame and the way it looks, nil when it is not posed here.
local function pupilOf(id: number): (Vector3?, Vector3)
	local bone = EnemiesController.BoneOf(id, "Eye")
	if not bone then return nil, UP end
	local way = bone.ZVector
	return bone.Position + way * Tune.PUPIL, way
end

function CrystalEye.Acted(id: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number)
	if act == ECreatureActs.EyeBurned then
		crystalEyeFx.Burned(at)
		return
	end

	local beam = beams[id]
	if act == ECreatureActs.EyeStopped then
		beams[id] = nil
		if beam then crystalEyeFx.Stop(beam, other == 1) end
		return
	end
	if act ~= ECreatureActs.EyeBeam then return end

	if beam then crystalEyeFx.Stop(beam, false) end
	local way = (to - at) * Vector3.new(1, 0, 1)
	local usual = at + UP * Tune.HIGH + (if way.Magnitude > 1e-3 then way.Unit * Tune.AHEAD else Vector3.zero)
	local made = crystalEyeFx.Begin(function(): Vector3?
		return pupilOf(id) or usual
	end, at, to, seconds, Tune.BURN)
	beams[id] = made :: any
end

function CrystalEye.AttackStarted(id: number, _: number, attack: TData.TEnemyAttack)
	if attack.Kind ~= "Melee" then return end
	creatureFx.Later(attack.Delay, function()
		local cframe = EnemiesController.GetCFrame(id)
		local _, way = pupilOf(id)
		local flat = way * Vector3.new(1, 0, 1)
		if not cframe or flat.Magnitude < 1e-3 then return end
		if not creatureFx.IsNear(cframe.Position, Tune.STAB_SEEN) then return end
		local ahead = flat.Unit
		local middle = cframe.Position + ahead * Tune.BLADE_AHEAD
		local side = ahead:Cross(UP) * Tune.BLADE_SIDE
		crystalEyeFx.Stab(middle - side, middle + side)
	end)
end

function CrystalEye.Step(dt: number)
	crystalEyeFx.Step(dt)
end

return CrystalEye
