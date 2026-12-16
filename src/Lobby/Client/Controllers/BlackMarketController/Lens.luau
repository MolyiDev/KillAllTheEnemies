-- The shop's shot as it answers what happens in her lair while she holds this player: it turns a little toward the
-- cocoon the hand is on, follows a sale (up with the cocoon she hauls, a knock as she cuts it open, down with its weapon
-- into the hands, and back) and looks up into the roof as she restocks. Laid over Visit.View's shot on springs, so no
-- change of what it looks at ever jumps; let go of, it settles back onto the shot. A plain module: the controller keeps
-- one lens and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local Lair = require(script.Parent.Lair)
local Timing = require(script.Parent.Timing)

local Lens = {}

local Tune = table.freeze({
	-- Picked: the look turns this share of the way to the cocoon, the eye steps this share of its way aside, in this many
	-- studs, and the lens shuts this much (degrees). Slight: the cards under the cocoons stay where they are.
	PICK_TURN = 0.2,
	PICK_SIDE = 0.08,
	PICK_IN = 1.2,
	PICK_FOV = -2,
	-- A sale: the look goes this share of the way to the cocoon hauled up beside her face (then to its weapon, and the
	-- hands that catch it), the eye in this many studs and the lens shut this much, creeping further in (CREEP) as the
	-- cut comes; after the cut it stands back to AFTER, and lets go as the cards come back.
	SALE_TURN = 0.42,
	SALE_IN = 3,
	SALE_FOV = -5,
	CREEP_IN = 1.2,
	CREEP_FOV = -1.5,
	AFTER_TURN = 0.32,
	AFTER_IN = 2.2,
	AFTER_FOV = -3,
	-- A restock: the look goes up into the roof as she flings the old ones up, and out wider, down again as she hauls
	-- the new ones down.
	SPIN_UP = 7,
	SPIN_OUT = -1.5,
	SPIN_FOV = 4,
	-- The springs the shot moves on (radians a second, damping): smooth and a hair past; and the knocks', fast and
	-- ringing a little.
	MOVE_RATE = 5.2,
	MOVE_DAMP = 0.85,
	KICK_RATE = 17,
	KICK_DAMP = 0.42,
	-- The knocks, as speeds thrown into those springs: the cut's lens (degrees a second, out) and eye (studs a second,
	-- back from the cut), the catch's (in, and down), each by the weapon's grade (Cocoon.Grade).
	CUT_FOV = 95,
	CUT_BACK = 12,
	CATCH_FOV = -40,
	CATCH_DOWN = 8,
	-- The shakes (magnitude, seconds: 3.5 swings each, the house band).
	REAR_SHAKE = { 0.18, 0.35 },
	CUT_SHAKE = { 0.5, 0.42 },
	CATCH_SHAKE = { 0.22, 0.3 },
	SPIN_SHAKE = { 0.22, 0.4 },
	HEAVE_SHAKE = { 0.3, 0.45 },
	SWINGS = 3.5,
	-- Substeps no longer than this keep the springs steady through a long frame.
	SUBSTEP = 1 / 120,
	MOST_DT = 0.1,
})
-- The shot's look and the way into it, and how far the eye stands off what it looks at.
local LOOK = LairCore.LOOK
local INTO = (LairCore.LOOK - LairCore.EYE).Unit
local REACH = (LairCore.LOOK - LairCore.EYE).Magnitude
local RIGHT = INTO:Cross(Vector3.yAxis).Unit

type TSpring3 = { At: Vector3, Speed: Vector3 }
type TSpring = { At: number, Speed: number }
export type TLens = {
	-- Where the look goes off the shot's, where the eye does, and the lens (degrees), on the move's springs; the knocks
	-- on their own, always heading back to nothing.
	Look: TSpring3,
	Eye: TSpring3,
	Fov: TSpring,
	KickEye: TSpring3,
	KickFov: TSpring,
	-- The show of hers last seen (its start), and its beats already played.
	ShowAt: number,
	Done: { [string]: boolean },
	IsAtRest: boolean,
}

function Lens.New(): TLens
	return {
		Look = { At = Vector3.zero, Speed = Vector3.zero },
		Eye = { At = Vector3.zero, Speed = Vector3.zero },
		Fov = { At = 0, Speed = 0 },
		KickEye = { At = Vector3.zero, Speed = Vector3.zero },
		KickFov = { At = 0, Speed = 0 },
		ShowAt = -math.huge,
		Done = {},
		IsAtRest = true,
	}
end

local function still(lens: TLens)
	lens.Look.At, lens.Look.Speed = Vector3.zero, Vector3.zero
	lens.Eye.At, lens.Eye.Speed = Vector3.zero, Vector3.zero
	lens.Fov.At, lens.Fov.Speed = 0, 0
	lens.KickEye.At, lens.KickEye.Speed = Vector3.zero, Vector3.zero
	lens.KickFov.At, lens.KickFov.Speed = 0, 0
	lens.IsAtRest = true
end

-- Back on the shot at once, with nothing moving and no beat played: a visit begun, over or dropped.
function Lens.Reset(lens: TLens)
	still(lens)
	lens.ShowAt = -math.huge
	table.clear(lens.Done)
end

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

local function shake(preset: { number }, grade: number)
	local seconds = preset[2]
	CameraController.Shake(preset[1] * grade, 4 * seconds / Tune.SWINGS, seconds)
end

-- A beat of the show, once, as it comes due.
local function once(lens: TLens, name: string, isDue: boolean): boolean
	if not isDue or lens.Done[name] then return false end
	lens.Done[name] = true
	return true
end

local function knock(lens: TLens, eye: Vector3, fov: number)
	local felt = CameraController.ShakeMultiplier
	if felt <= 0 then return end
	lens.KickEye.Speed += eye * felt
	lens.KickFov.Speed += fov * felt
end

-- What the shot goes to now (the look's and the eye's ways off it, the lens's change), and the show's beats as they
-- come due.
local function targets(lens: TLens, lair: Lair.TLair, isHeld: boolean, now: number): (Vector3, Vector3, number)
	if not isHeld then return Vector3.zero, Vector3.zero, 0 end
	local show = Lair.Show(lair, now)
	if show and show.At ~= lens.ShowAt then
		lens.ShowAt = show.At
		table.clear(lens.Done)
	end

	if show and show.Kind == "Sale" then
		local t = now - show.At
		local grade = Lair.GradeOf(lair, show.Index)
		if once(lens, "Rear", t >= Timing.HAUL) then shake(Tune.REAR_SHAKE, grade) end
		if once(lens, "Cut", t >= Timing.CUT_AT) then
			shake(Tune.CUT_SHAKE, grade)
			knock(lens, -INTO * Tune.CUT_BACK * grade, Tune.CUT_FOV * grade)
		end
		if once(lens, "Catch", t >= Timing.CATCH) then
			shake(Tune.CATCH_SHAKE, grade)
			knock(lens, Vector3.new(0, -Tune.CATCH_DOWN, 0) * grade, Tune.CATCH_FOV * grade)
		end
		local subject = Lair.Subject(lair, show.Index, now)
		if subject and t < Timing.SOLD then
			if t < Timing.CUT_AT then
				local creep = smooth((t - Timing.HAUL) / (Timing.CUT_AT - Timing.HAUL))
				return (subject - LOOK) * Tune.SALE_TURN,
					INTO * (Tune.SALE_IN + Tune.CREEP_IN * creep),
					Tune.SALE_FOV + Tune.CREEP_FOV * creep
			end
			return (subject - LOOK) * Tune.AFTER_TURN, INTO * Tune.AFTER_IN, Tune.AFTER_FOV
		end
	elseif show and show.Kind == "Spin" then
		local t = now - show.At
		if once(lens, "Fling", t >= Timing.REEL_AT) then shake(Tune.SPIN_SHAKE, 1) end
		if once(lens, "Heave", t >= Timing.DROP_AT) then shake(Tune.HEAVE_SHAKE, 1) end
		local up = smooth((t - Timing.REEL_AT) / Timing.REEL) * (1 - smooth((t - Timing.DROP_AT) / Timing.DROP))
		if up > 0 then return Vector3.new(0, Tune.SPIN_UP * up, 0), INTO * (Tune.SPIN_OUT * up), Tune.SPIN_FOV * up end
	end

	-- The cocoon the hand is on, where it hangs out toward the player.
	local picked = Lair.PickedAt(lair, now)
	if not picked then return Vector3.zero, Vector3.zero, 0 end
	local off = picked - LOOK
	local aside = RIGHT * off:Dot(RIGHT)

	return off * Tune.PICK_TURN, aside * Tune.PICK_SIDE + INTO * Tune.PICK_IN, Tune.PICK_FOV
end

local function spring3(spring: TSpring3, to: Vector3, rate: number, damp: number, h: number)
	spring.Speed += ((to - spring.At) * (rate * rate) - spring.Speed * (2 * damp * rate)) * h
	spring.At += spring.Speed * h
end

local function spring(value: TSpring, to: number, rate: number, damp: number, h: number)
	value.Speed += ((to - value.At) * (rate * rate) - value.Speed * (2 * damp * rate)) * h
	value.At += value.Speed * h
end

-- `view` and `fov` (Visit.View's) as the lens lays them now, `dt` on from the last frame. `isHeld`: she holds this
-- player in the shop's shot; else it settles back onto whatever shot it is given.
function Lens.Apply(
	lens: TLens,
	lair: Lair.TLair,
	view: CFrame,
	fov: number,
	isHeld: boolean,
	dt: number,
	now: number
): (CFrame, number)
	local look, eye, wide = targets(lens, lair, isHeld, now)
	local isStill = look == Vector3.zero and eye == Vector3.zero and wide == 0
	if isStill and lens.IsAtRest then return view, fov end

	-- A frame with no time in it moves nothing (and divides by nothing).
	local left = math.min(dt, Tune.MOST_DT)
	while left > 0 do
		local h = math.min(left, Tune.SUBSTEP)
		left -= h
		spring3(lens.Look, look, Tune.MOVE_RATE, Tune.MOVE_DAMP, h)
		spring3(lens.Eye, eye, Tune.MOVE_RATE, Tune.MOVE_DAMP, h)
		spring(lens.Fov, wide, Tune.MOVE_RATE, Tune.MOVE_DAMP, h)
		spring3(lens.KickEye, Vector3.zero, Tune.KICK_RATE, Tune.KICK_DAMP, h)
		spring(lens.KickFov, 0, Tune.KICK_RATE, Tune.KICK_DAMP, h)
	end

	local moved = lens.Look.At.Magnitude + lens.Eye.At.Magnitude + math.abs(lens.Fov.At)
	local moving = lens.Look.Speed.Magnitude + lens.Eye.Speed.Magnitude + math.abs(lens.Fov.Speed)
	local kicked = lens.KickEye.At.Magnitude + lens.KickEye.Speed.Magnitude + math.abs(lens.KickFov.Speed)
	lens.IsAtRest = isStill and moved + moving + kicked + math.abs(lens.KickFov.At) < 1e-3
	if lens.IsAtRest then
		still(lens)
		return view, fov
	end

	local at = view.Position + lens.Eye.At + lens.KickEye.At
	local aim = view.Position + view.LookVector * REACH + lens.Look.At

	return CFrame.lookAt(at, aim), fov + lens.Fov.At + lens.KickFov.At
end

return Lens
