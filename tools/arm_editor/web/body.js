// Where third person draws an R6 body and what it holds: BodyPoseController's Motion.Pose and Aim.Hold, line for line, standing still and
// aiming straight ahead; and, for a tool that poses itself, its own controller's arms (animate). check_body.mjs holds it against the game's own code.
// Everything is in the space of the body's root: its middle, 3 studs over the floor, +x to its right, +y up, -z ahead.
// `hold` is a gun's THold by its own names, with Right and Left (each hand's place moved on the weapon) and, for a tool that poses
// itself, Move, Turn, Right and Left: README.md, "The fields third person needs".
import { add, sub, times, dot, cross, length, unit, at, position, turnOf, unturn, point, unpoint, mul, about, angles, fromMatrix } from "./pose.js";

const clamp = (v, low, high) => Math.min(high, Math.max(low, v));
const ZERO = [0, 0, 0], UP = [0, 1, 0];
export const inverse = (f) => {
	const p = unturn(f, times(f, -1));
	return [...p, f[3], f[6], f[9], f[4], f[7], f[10], f[5], f[8], f[11]];
};
const rotationOf = (f) => [0, 0, 0, ...f.slice(3)];
const axisAngle = (axis, angle) => {
	const [x, y, z] = unit(axis), c = Math.cos(angle), s = Math.sin(angle), k = 1 - c;
	return [0, 0, 0, c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k];
};
const lookAt = (from, to, up) => {
	const back = unit(sub(from, to)), right = unit(cross(up, back));
	return fromMatrix(from, right, cross(back, right));
};

// Every avatar's R6 joints: C0, C1
const TURNED = fromMatrix(ZERO, [-1, 0, 0], [0, 0, 1]), RIGHT = fromMatrix(ZERO, [0, 0, -1], UP), LEFT = fromMatrix(ZERO, [0, 0, 1], UP);
const joint = (c0, c1, turn) => ({ C0: mul(at(c0), turn), C1Inverse: inverse(mul(at(c1), turn)) });
const JOINTS = {
	Root: joint(ZERO, ZERO, TURNED), Neck: joint([0, 1, 0], [0, -0.5, 0], TURNED),
	Right: joint([1, 0.5, 0], [-0.5, 0.5, 0], RIGHT), Left: joint([-1, 0.5, 0], [0.5, 0.5, 0], LEFT),
	RightHip: joint([1, -1, 0], [0.5, 1, 0], RIGHT), LeftHip: joint([-1, -1, 0], [-0.5, 1, 0], LEFT),
};
const HAND = [0, -1, 0], ARM_TOP = [0, 1, 0]; // the arm's two ends (its grip attachment is at the first)
export const SIZES = { Torso: [2, 2, 1], Head: [1.25, 1.25, 1.25], "Right Arm": [1, 2, 1], "Left Arm": [1, 2, 1], "Right Leg": [1, 2, 1], "Left Leg": [1, 2, 1] };
export const FLOOR = -3;
const TARGET = 60; // how far off what is aimed at is, studs

// Motion.Pose: the torso turned by the hold, the legs half as far, the head turned back onto the aim
function bodyOf(hold, pitch, tune, own) {
	const blade = hold.Blade ?? 0, swing = own.Twist ?? 0;
	const twist = -blade;
	const chest = mul(at([0, -(own.Drop ?? 0), 0]), at([0, -tune.HIP, 0]), about(1, twist + swing), about(0, own.Chest ?? 0), at([0, tune.HIP, 0]));
	const { Root, Neck } = JOINTS;
	const rootC0 = mul(chest, Root.C0);
	const torso = mul(rootC0, Root.C1Inverse);
	const legTurn = -blade * tune.LEG_BLADE + swing * tune.LEG_SWING;
	const hipFrame = mul(inverse(torso), Root.C0, Root.C1Inverse, about(1, legTurn));
	const leg = (name) => mul(torso, hipFrame, JOINTS[name].C0, JOINTS[name].C1Inverse);
	const turn = clamp(-twist - swing, -tune.TWIST_HEAD, tune.TWIST_HEAD + blade);
	const neckC0 = mul(at(position(Neck.C0)), about(1, turn), about(0, pitch * tune.HEAD_SHARE), about(2, hold.HeadRoll ?? 0), rotationOf(Neck.C0));
	const head = mul(torso, neckC0, angles(own.Nod ?? 0, 0, 0), Neck.C1Inverse);
	return { Torso: torso, Head: head, "Right Leg": leg("RightHip"), "Left Leg": leg("LeftHip") };
}

// Aim's `reach`: the arm pointed at `target`, its front face turned to `up`, slid along itself for what a stiff arm cannot make
function reach(shoulder, frame, target, up, slideIn, slideOut) {
	const to = unpoint(frame, target), hand = point(shoulder.C1Inverse, HAND), long = length(hand);
	const from = unit(hand), line = unit(to);
	const axis = cross(from, line);
	let rotation = length(axis) > 1e-5 ? axisAngle(axis, Math.acos(clamp(dot(from, line), -1, 1))) : at(ZERO);
	let face = times(turnOf(mul(rotation, shoulder.C1Inverse), [0, 0, 1]), -1);
	let toward = unturn(frame, up);
	toward = sub(toward, times(line, dot(line, toward)));
	face = sub(face, times(line, dot(line, face)));
	if (length(toward) > 1e-3 && length(face) > 1e-3) rotation = mul(axisAngle(line, Math.atan2(dot(line, cross(face, toward)), dot(face, toward))), rotation);
	const slide = clamp(length(to) - long, -slideIn, slideOut);
	return { frame: mul(frame, at(times(line, slide)), rotation, shoulder.C1Inverse), slide, wanted: length(to) - long };
}
function handPoint(grip, shoulderAt, up, drop, inset) {
	const along = unit(sub(grip, shoulderAt));
	return sub(add(grip, times(along, inset)), times(sub(up, times(along, dot(along, up))), drop));
}
function pull(shift, shoulderAt, to, long, slideIn, slideOut) {
	const span = sub(add(to, shift), shoulderAt), distance = length(span);
	if (distance < 1e-4) return shift;
	return add(shift, times(span, (clamp(distance, long - slideIn, long + slideOut) - distance) / distance));
}

// Aim.Hold: the gun put by its hold and turned onto the target, then both arms on it
function holdGun(weapon, hold, pitch, tune, body) {
	const from = position(body.Head), way = [0, Math.sin(pitch), -Math.cos(pitch)];
	const frame = mul(at([0, tune.PIVOT, 0]), about(0, pitch), at([0, -tune.PIVOT, 0]));
	// the aim's frame is the root's turned about the chest: what the torso's turn is taken back from
	const { grips } = weapon;
	const barrel = point(frame, hold.Grip);
	const aimed = mul(lookAt(barrel, add(from, times(way, TARGET)), turnOf(frame, UP)), angles(hold.Tilt ?? 0, 0, 0));
	const gun = mul(aimed, at(times(grips.Barrel, -1)));
	const up = turnOf(gun, UP), shoulders = { Right: mul(body.Torso, JOINTS.Right.C0), Left: mul(body.Torso, JOINTS.Left.C0) };
	const grip = { Right: point(gun, add(grips.Right, hold.Right ?? ZERO)), Left: point(gun, add(grips.Left, hold.Left ?? ZERO)) };
	const to = {
		Right: handPoint(grip.Right, position(shoulders.Right), up, hold.Drop[0], tune.HAND_INSET),
		Left: handPoint(grip.Left, position(shoulders.Left), up, hold.Drop[1], tune.HAND_INSET),
	};
	const long = length(point(JOINTS.Right.C1Inverse, HAND));
	let shift = ZERO;
	for (let i = 0; i < tune.SETTLE_ROUNDS; i++) for (const side of ["Left", "Right"]) shift = pull(shift, position(shoulders[side]), to[side], long, tune.ARM_SLIDE_IN, tune.ARM_SLIDE_OUT);
	const arm = (side) => {
		const { frame: drawn, slide, wanted } = reach(JOINTS[side], shoulders[side], add(to[side], shift), up, tune.ARM_SLIDE_IN, tune.ARM_SLIDE_OUT);
		return { frame: drawn, slide, short: wanted - slide, isAtEnd: slide > tune.ARM_SLIDE_OUT - 1e-3, hand: add(grip[side], shift), end: point(drawn, HAND) };
	};
	const handle = mul(at(shift), gun);
	return { handle, Right: arm("Right"), Left: arm("Left"), shift, frame, middle: point(handle, grips.Barrel) };
}

// bodyFit.ReachArm (and DiceController's, WhipController's kin): the arm turned the least that points its end at `target`
function reachArm(body, target) {
	const { C0, C1Inverse } = JOINTS.Right, frame = mul(body.Torso, C0);
	const rest = unit(point(C1Inverse, HAND)), to = unit(unpoint(frame, target)), axis = cross(rest, to);
	const rotation = length(axis) > 1e-5 ? axisAngle(axis, Math.acos(clamp(dot(rest, to), -1, 1))) : at(ZERO);
	return mul(frame, rotation, C1Inverse);
}
// guitarMotion.ArmFrame and axeMotion.ArmFrame, in the torso's space
function guitarArm(m, shoulder, hand) {
	const span = sub(hand, shoulder), distance = length(span), down = distance > 1e-3 ? times(span, 1 / distance) : [0, -1, 0];
	const slide = clamp(distance + m.HAND_INSET - m.ARM_REACH, -m.SLIDE_IN, m.SLIDE_OUT);
	const up = times(down, -1), side = sub([1, 0, 0], times(up, up[0]));
	return fromMatrix(add(shoulder, times(down, 0.5 + slide)), unit(length(side) < 1e-3 ? [0, 0, 1] : side), up);
}
function axeArm(m, side, hand) {
	const shoulder = side > 0 ? m.RIGHT_JOINT : m.LEFT_JOINT, span = sub(hand, shoulder), distance = length(span);
	const way = distance > 1e-3 ? times(span, 1 / distance) : [0, -1, 0], from = unit([side * 0.5, -1.5, 0]), axis = cross(from, way);
	let turn = at(ZERO);
	if (length(axis) > 1e-5) turn = axisAngle(axis, Math.acos(clamp(dot(from, way), -1, 1)));
	else if (dot(from, way) < 0) turn = axisAngle([0, 0, 1], Math.PI);
	return mul(at(add(shoulder, times(way, clamp(distance + m.HAND_INSET - m.ARM_REACH, -m.SLIDE_IN, m.SLIDE_OUT)))), turn, at([side * 0.5, -0.5, 0]));
}

// A tool that poses itself: `own` is what its motion says this moment (its frame at the palm, its hands), `m` its motion's numbers
function holdTool(weapon, hold, body, own) {
	const m = weapon.motion, torso = body.Torso;
	const held = mul(at(add(own.Held, hold.Move ?? ZERO)), angles(...(hold.Turn ?? ZERO)), rotationOf(own.Held));
	const palm = add(own.Palm, weapon.kind === "Guitar" || weapon.kind === "Axe" ? ZERO : (hold.Right ?? ZERO));
	const hang = { frame: mul(torso, JOINTS.Left.C0, JOINTS.Left.C1Inverse) };
	// The motion is written in a frame that stands where the torso is and faces as the body does
	const upright = at(position(torso));
	if (weapon.kind === "Guitar" || weapon.kind === "Axe") {
		const hand = (side) => point(held, add(unpoint(own.Held, own[side]), hold[side] ?? ZERO));
		const arm = (side) => {
			const to = hand(side), sign = side === "Right" ? 1 : -1;
			const frame = mul(torso, weapon.kind === "Axe" ? axeArm(m, sign, to) : guitarArm(m, sign > 0 ? m.RIGHT_SHOULDER : m.LEFT_SHOULDER, to));
			const shoulder = weapon.kind === "Axe" ? (sign > 0 ? m.RIGHT_JOINT : m.LEFT_JOINT) : sign > 0 ? m.RIGHT_SHOULDER : m.LEFT_SHOULDER;
			const wanted = length(sub(to, shoulder)) + m.HAND_INSET - m.ARM_REACH;
			return { frame, short: wanted - clamp(wanted, -m.SLIDE_IN, m.SLIDE_OUT), isAtEnd: wanted > m.SLIDE_OUT, hand: point(torso, to), end: point(frame, HAND) };
		};
		return { handle: mul(torso, held, at(times(palm, -1))), Right: arm("Right"), Left: arm("Left"), frame: torso, middle: point(torso, held) };
	}
	if (weapon.kind === "Shoulder") {
		const below = sub(sub(held, [0, m.ARM_HALF, 0]), m.SHOULDER);
		const frame = mul(torso, at(m.SHOULDER), about(0, Math.atan2(-below[2], -below[1])), at([0, -0.5, 0]));
		const hand = point(torso, held);
		return { handle: mul(torso, held, at(times(palm, -1))), Right: { frame, hand, end: point(frame, HAND), short: 0 }, Left: hang, frame: torso, middle: hand };
	}
	const place = mul(upright, held);
	const fist = weapon.kind === "Cup" ? point(place, m.GRIP) : position(place);
	const arm = reachArm(body, fist), end = point(arm, HAND);
	let palmAt = add(end, sub(place, fist)), float = 0;
	if (weapon.kind === "Cast") {
		// fireballMotion.PalmOnArm: the ball lies on the arm's hand, a stiff arm having no wrist
		const top = times(turnOf(place, [0, 0, 1]), -1), along = unit(sub(end, point(arm, ARM_TOP))), lift = sub(top, times(along, dot(top, along)));
		if (length(lift) >= 1e-3) palmAt = add(end, times(sub(times(unit(lift), m.ON_ARM_UP), times(along, m.ON_ARM_BACK)), 1 - clamp(dot(top, along), 0, 1)));
		float = own.Float;
	}
	const handle = mul(at(palmAt), rotationOf(place), at([0, 0, -float]), at(times(palm, -1)));
	return { handle, Right: { frame: arm, hand: end, end, short: 0 }, Left: hang, frame: upright, middle: palmAt };
}

// A weapon that is only shown (isFixed) has its arms and its place as the game's code left them.
// Everything third person draws of `weapon` in the hold `hold`, aimed `pitch` radians up. `own`: what a tool's own motion says; only check_body.mjs gives another.
export function stand(weapon, hold, pitch, tune, own = weapon.own) {
	const aim = clamp(pitch, tune.PITCH_MIN, tune.PITCH_MAX);
	const body = bodyOf(weapon.isGun ? hold : {}, aim, tune, own ?? {});
	const held = weapon.isGun ? holdGun(weapon, hold, aim, tune, body) : weapon.isFixed ? { handle: own.Handle, Right: { frame: own.RightArm }, Left: { frame: own.LeftArm } } : holdTool(weapon, hold, body, own);
	body["Right Arm"] = held.Right.frame;
	body["Left Arm"] = held.Left.frame;
	return { ...held, body, pitch: aim, parts: weapon.parts.map((p) => mul(held.handle, p.offset)) };
}

const HANDS_MOVE = new Set(["Guitar", "Axe"]); // both hands are on the tool, each with a place of its own there
// Whether the left hand is on the weapon and has a place there to change
export const hasLeft = (weapon) => weapon.isGun || HANDS_MOVE.has(weapon.kind);
const plus = (a, b) => add(a ?? ZERO, b);

// `hold` with the weapon and both hands moved together by `by` (the body's space), and with that hand moved along the weapon, which stays.
export function withWeapon(weapon, hold, by, pitch, tune) {
	const key = weapon.isGun ? "Grip" : "Move";
	return { ...hold, [key]: plus(hold[key], unturn(stand(weapon, hold, pitch, tune).frame, by)) };
}
export function withHand(weapon, hold, side, by, pitch, tune) {
	const was = stand(weapon, hold, pitch, tune);
	if (weapon.isGun || HANDS_MOVE.has(weapon.kind)) return { ...hold, [side]: plus(hold[side], unturn(was.handle, by)) };
	// one hand that carries the tool: the hand goes, and the tool is held at another place of it so that it stays
	const moved = { ...hold, Move: plus(hold.Move, unturn(was.frame, by)) };
	const now = stand(weapon, moved, pitch, tune);
	return { ...moved, Right: plus(hold.Right, unturn(was.handle, sub(now.handle, was.handle))) };
}
