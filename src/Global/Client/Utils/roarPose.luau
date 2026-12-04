-- The Rex Skull's roar as its wearer's body plays it, one timeline for the body (BodyPoseController) and the skull's
-- jaw (EquipmentWearController's Joints), so they stay in step: a breath in (the head dips), the chest thrown back and
-- the head rearing as the jaw eases open, the head shaking side to side through the roar's breath with the jaw
-- trembling, then the jaw shutting with a clack and everything settling back with a small nod. Every beat starts
-- before the last one ends. The head only turns on the neck (the hood rides it): a roll or a rear of more than a few
-- degrees would sink the hood's jaw bars into the shoulders (make_rex.py's JOINT_LIMITS note), so the shake is a turn.
-- Pure: angles in radians from the seconds since the roar began and the seconds its breath lasts.
local roarPose = {}

local Tune = table.freeze({
	-- The breath in: the head dips this far, peaking at this second.
	DIP = math.rad(3),
	DIP_AT = 0.08,
	-- The rear: the chest back and the head up this far, reached over RISE seconds from RISE_FROM.
	CHEST = math.rad(7),
	REAR = math.rad(5),
	RISE_FROM = 0.06,
	RISE = 0.32,
	-- The shake: turns either way this far (and rolls a little), this many times a second, fading in over SHAKE_IN
	-- from SHAKE_FROM and out over the breath's last SHAKE_OUT.
	SHAKE = math.rad(7),
	SHAKE_ROLL = math.rad(1.2),
	SHAKE_HZ = 4.6,
	SHAKE_FROM = 0.18,
	SHAKE_IN = 0.25,
	SHAKE_OUT = 0.3,
	-- The jaw: open this far, eased over OPEN seconds from OPEN_FROM, a little past it on the way; trembling this much
	-- this fast once open; shut over SHUT seconds ending as the breath does.
	JAW = math.rad(26),
	JAW_PAST = math.rad(2.5),
	OPEN_FROM = 0.05,
	OPEN = 0.34,
	TREMBLE = math.rad(1.6),
	TREMBLE_HZ = 13,
	SHUT = 0.24,
	-- After the breath, the chest and head come back over SETTLE seconds, nodding this far under rest on the way.
	SETTLE = 0.5,
	NOD = math.rad(2.5),
})

-- 0 to 1 with no speed at either end.
local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- 0 up to 1 at the middle and back to 0, smoothly.
local function bump(u: number): number
	if u <= 0 or u >= 1 then return 0 end
	return math.sin(u * math.pi) ^ 2
end

-- Seconds a roar of `seconds` of breath plays on the body, all told.
function roarPose.Length(seconds: number): number
	return seconds + Tune.SETTLE
end

-- The body at `elapsed` into a roar of `seconds`: the chest thrown back, the head reared (both + up), and the head's
-- turn and roll off the aim. All 0 outside it.
function roarPose.Body(elapsed: number, seconds: number): (number, number, number, number)
	if elapsed < 0 or elapsed > seconds + Tune.SETTLE then return 0, 0, 0, 0 end
	local up = smooth((elapsed - Tune.RISE_FROM) / Tune.RISE)
	local back = (elapsed - seconds) / Tune.SETTLE
	local held = up * (1 - smooth(back))
	local nod = Tune.NOD * bump(back)
	local dip = Tune.DIP * bump(elapsed / (2 * Tune.DIP_AT))
	local chest = Tune.CHEST * held - nod * 0.5
	local rear = Tune.REAR * held - dip - nod

	local fadeIn = smooth((elapsed - Tune.SHAKE_FROM) / Tune.SHAKE_IN)
	local fadeOut = 1 - smooth((elapsed - (seconds - Tune.SHAKE_OUT)) / Tune.SHAKE_OUT)
	local shake = fadeIn * fadeOut
	local phase = (elapsed - Tune.SHAKE_FROM) * Tune.SHAKE_HZ * 2 * math.pi
	return chest, rear, Tune.SHAKE * shake * math.sin(phase), Tune.SHAKE_ROLL * shake * math.sin(phase - 0.9)
end

-- How far open (radians, + open) the skull's jaw is at `elapsed` into a roar of `seconds`; 0 outside it.
function roarPose.Jaw(elapsed: number, seconds: number): number
	if elapsed < 0 or elapsed > seconds then return 0 end
	local u = (elapsed - Tune.OPEN_FROM) / Tune.OPEN
	local open = Tune.JAW * smooth(u) + Tune.JAW_PAST * bump(u * 0.75)
	local shut = (elapsed - (seconds - Tune.SHUT)) / Tune.SHUT
	-- Shutting speeds up into the teeth: a clack, not a drift.
	local closing = if shut > 0 then math.min(shut, 1) ^ 2 else 0
	local tremble = Tune.TREMBLE * smooth(u - 1) * math.sin(elapsed * Tune.TREMBLE_HZ * 2 * math.pi)
	return math.max((open + tremble) * (1 - closing), 0)
end

return roarPose
