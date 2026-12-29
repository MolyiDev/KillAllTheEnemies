// Where first person draws a weapon and its two arms: ViewmodelController.luau's build, armFrame and place, line for line, at rest.
// check.mjs holds it against the game's own code. A frame is Roblox's twelve numbers: x, y, z, then the turn row by row; the view looks along -z.
// `hold` is a THoldShape by its own field names, vectors as [x, y, z], with the fields README.md lists as new.

export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const times = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
export const length = (a) => Math.hypot(a[0], a[1], a[2]);
export const unit = (a) => times(a, 1 / length(a));
const lerp3 = (a, b, t) => [0, 1, 2].map((i) => a[i] + (b[i] - a[i]) * t);

export const at = (p) => [p[0], p[1], p[2], 1, 0, 0, 0, 1, 0, 0, 0, 1];
export const position = (f) => [f[0], f[1], f[2]];
export const turnOf = (f, v) => [f[3] * v[0] + f[4] * v[1] + f[5] * v[2], f[6] * v[0] + f[7] * v[1] + f[8] * v[2], f[9] * v[0] + f[10] * v[1] + f[11] * v[2]];
export const unturn = (f, v) => [f[3] * v[0] + f[6] * v[1] + f[9] * v[2], f[4] * v[0] + f[7] * v[1] + f[10] * v[2], f[5] * v[0] + f[8] * v[1] + f[11] * v[2]];
export const point = (f, p) => add(turnOf(f, p), f);
export const unpoint = (f, p) => unturn(f, sub(p, f));
export const column = (f, i) => [f[3 + i], f[6 + i], f[9 + i]];
export const mul = (...frames) =>
	frames.reduce((a, b) => {
		const p = point(a, b);
		const [x, y, z] = [0, 1, 2].map((i) => turnOf(a, column(b, i)));
		return [...p, x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]];
	});
export const about = (axis, angle) => {
	const c = Math.cos(angle), s = Math.sin(angle);
	if (axis === 0) return [0, 0, 0, 1, 0, 0, 0, c, -s, 0, s, c];
	if (axis === 1) return [0, 0, 0, c, 0, s, 0, 1, 0, -s, 0, c];
	return [0, 0, 0, c, -s, 0, s, c, 0, 0, 0, 1];
};
// CFrame.Angles (X, then Y, then Z) and CFrame.fromEulerAnglesYXZ
export const angles = (x, y, z) => mul(about(0, x), about(1, y), about(2, z));
const anglesYXZ = (x, y, z) => mul(about(1, y), about(0, x), about(2, z));
export const fromMatrix = (p, x, y) => {
	const z = cross(x, y);
	return [...p, x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]];
};
// CFrame:Lerp between two turns about one place, the shortest way round
const lerpTurn = (a, b, t) => {
	if (t <= 0) return a;
	if (t >= 1) return b;
	const d = mul([0, 0, 0, a[3], a[6], a[9], a[4], a[7], a[10], a[5], a[8], a[11]], b);
	const axis = [d[10] - d[8], d[5] - d[9], d[6] - d[4]];
	const angle = Math.atan2(length(axis), d[3] + d[7] + d[11] - 1) * t;
	if (length(axis) < 1e-9) return a;
	const [x, y, z] = unit(axis), c = Math.cos(angle), s = Math.sin(angle), k = 1 - c;
	return mul(a, [0, 0, 0, c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k]);
};

const STILL = { RigMove: [0, 0, 0], RigTurn: [0, 0, 0], GunMove: [0, 0, 0], GunTurn: [0, 0, 0] };
const ON_TOOL = { Axe: true, Guitar: true }; // both hands are on it; the other tools' left hand hangs out of the view
const TARGET = 60; // how far off what is aimed at is, studs
const clamp = (v, low, high) => Math.min(high, Math.max(low, v));

// The grip that puts a gun's front sight on the middle of the view (sightedGrip)
function sightedGrip(weapon, anchor, reach) {
	let back = -Infinity;
	for (const part of weapon.parts) {
		const f = part.offset;
		const depth = (Math.abs(f[9]) * part.size[0] + Math.abs(f[10]) * part.size[1] + Math.abs(f[11]) * part.size[2]) / 2;
		back = Math.max(back, f[2] - anchor[2] + depth);
	}
	const tip = sub(weapon.sight, anchor);
	return [-tip[0], -tip[1], -reach - back];
}

function armFrame(hand, shoulder, long, reach, away, shift, frame, roll) {
	const along = sub(shoulder, hand), span = length(along);
	const up = span > 1e-3 ? times(along, 1 / span) : column(frame, 1);
	const across = sub(away, times(up, dot(up, away)));
	const offset = length(across) > 1e-3 ? times(unit(across), shift) : [0, 0, 0];
	const right = column(frame, 0);
	const flat = sub(right, times(up, dot(up, right)));
	const side = length(flat) > 1e-3 ? unit(flat) : column(frame, 1);
	return { frame: mul(fromMatrix(add(add(hand, times(up, long / 2 - reach)), offset), side, up), about(1, roll)), up, offset };
}

// Everything first person draws of `weapon` in the hold `hold`, the aim held `focus` (0 to 1). `motion` and `posed` are only check.mjs's.
export function pose(weapon, hold, focus, tune, motion = STILL, posed = weapon.posed) {
	const { grips, isPosed } = weapon;
	const reachOf = hold.Reach ?? 1;
	// build
	const nudge = { Right: [hold.RightSide ?? 0, hold.RightDrop ?? 0, hold.RightAhead ?? 0], Left: [hold.LeftSide, hold.LeftDrop, hold.LeftAhead ?? 0] };
	const rightHand = sub(grips.Right, nudge.Right), leftHand = sub(grips.Left, nudge.Left);
	const tilt = hold.Tilt ?? 0, anchor = grips.Barrel;
	const heldCant = angles(hold.Cant[0] + tilt, hold.Cant[1], hold.Cant[2]);
	const focusCant = weapon.isSighted ? at([0, 0, 0]) : angles(hold.FocusCant[0] + tilt, hold.FocusCant[1], hold.FocusCant[2]);
	const focusGrip = weapon.isSighted ? sightedGrip(weapon, anchor, hold.SightReach) : hold.FocusGrip;
	const rest = mul(at(hold.Grip), heldCant);
	const fist = hold.Fist;
	const rightDepth = isPosed ? -hold.Grip[2] : -point(rest, sub(rightHand, anchor))[2];
	const rightThick = fist ? tune.ARM_SCALE * hold.Scale * (hold.Arm ?? 1) : tune.ARM_THICKNESS * rightDepth * (hold.Arm ?? 1);
	const leftShare = hold.LeftArm ?? hold.Arm ?? 1;
	const leftThick = fist || isPosed ? (rightThick * leftShare) / (hold.Arm ?? 1) : tune.ARM_THICKNESS * -point(rest, sub(leftHand, anchor))[2] * leftShare;
	const placed = tune.PLACED_ARM_THICKNESS * reachOf;
	const reach = (thick) => (fist ? thick * fist : tune.PLACED_ARM_REACH * reachOf);
	const shift = (thick) => (fist ? (hold.Stand ?? 0) : (thick - placed) / 2);

	// stepAim, settled: the gun turned to what is aimed at, none of it with its sights up
	const toTarget = sub([0, 0, -TARGET], hold.Grip), distance = length(toTarget);
	const share = clamp(distance / tune.CONVERGE - 1, 0, 1) * (1 - (weapon.isSighted ? focus : 0));
	const yaw = clamp(Math.atan2(-toTarget[0], -toTarget[2]), -tune.AIM_YAW_MAX, tune.AIM_YAW_MAX) * share;
	const pitch = clamp(Math.asin(toTarget[1] / distance), -tune.AIM_PITCH_MAX, tune.AIM_PITCH_MAX) * share;

	// place
	const pivot = add(hold.Grip, [0, 0, tune.AIM_PIVOT_BEHIND * reachOf]);
	const carried = mul(at(times(motion.RigMove, reachOf)), at(pivot)), unpivot = at(times(pivot, -1));
	const [rx, ry, rz] = motion.RigTurn, part = tune.AIM_SHOULDER_SHARE;
	const rig = mul(carried, anglesYXZ(rx + pitch, ry + yaw, rz), unpivot);
	const shoulders = mul(carried, anglesYXZ(rx + pitch * part, ry + yaw * part, rz), unpivot);
	const grip = lerp3(hold.Grip, focusGrip, focus);
	const swing = anglesYXZ(...motion.GunTurn);
	let handle = mul(rig, at(add(grip, motion.GunMove)), lerpTurn(heldCant, focusCant, focus), swing, at(times(anchor, -1)));
	let posedRig = rig;
	if (posed) {
		const there = position(posed.Handle);
		posedRig = mul(rig, at(add(times(motion.GunMove, reachOf), there)), swing, at(times(there, -1)));
		handle = mul(posedRig, posed.Handle);
	}
	const behind = weapon.isSighted ? [grip[0] - hold.Grip[0], 0, 0] : [0, 0, 0];
	const arm = (side) => {
		const isRight = side === "Right", thick = isRight ? rightThick : leftThick;
		// what the hand's offsets are along: the gun, or for a hand that hangs out of the view the view itself
		const nudgeFrame = posed && !isRight && !ON_TOOL[weapon.kind] ? posedRig : handle;
		let from = posed ? point(posedRig, posed[side]) : point(handle, grips[side]);
		if (!isRight && weapon.isScoped) from = sub(from, times(column(rig, 1), focus * (hold.ScopeDrop ?? 0)));
		const hand = sub(from, turnOf(nudgeFrame, nudge[side]));
		const shoulder = point(shoulders, add(hold[side], behind));
		// the scope's drop is only of the hand: the way off the barrel's line is the hold's
		const own = isRight ? rightHand : leftHand;
		const away = posed ? sub(hand, position(handle)) : turnOf(handle, [own[0] - anchor[0], own[1] - anchor[1], 0]);
		const drawn = armFrame(hand, shoulder, thick * tune.ARM_LENGTH_RATIO, reach(thick), away, shift(thick), posed ? rig : handle, (isRight ? hold.RightRoll : hold.LeftRoll) ?? 0);
		return { ...drawn, hand, shoulder, thick, long: thick * tune.ARM_LENGTH_RATIO, reach: reach(thick), size: [thick, thick * tune.ARM_LENGTH_RATIO, thick], from, nudgeFrame, shoulders, behind };
	};
	return { handle, parts: weapon.parts.map((p) => mul(handle, p.offset)), Right: arm("Right"), Left: arm("Left") };
}

const NUDGES = { Right: ["RightSide", "RightDrop", "RightAhead"], Left: ["LeftSide", "LeftDrop", "LeftAhead"] };

// `hold` with that arm's hand point at `where` (in the view, at the same focus), or its shoulder point.
export function withHand(weapon, hold, side, where, focus, tune) {
	const arm = pose(weapon, hold, focus, tune)[side];
	const off = unturn(arm.nudgeFrame, sub(arm.from, where));
	return { ...hold, ...Object.fromEntries(NUDGES[side].map((name, i) => [name, off[i]])) };
}
export function withShoulder(weapon, hold, side, where, focus, tune) {
	const arm = pose(weapon, hold, focus, tune)[side];
	return { ...hold, [side]: sub(unpoint(arm.shoulders, where), arm.behind) };
}
// `hold` with that arm `thick` studs across, the other as it was.
export function withThickness(weapon, hold, side, thick, tune) {
	const now = pose(weapon, hold, 0, tune)[side].thick;
	const share = ((side === "Right" ? hold.Arm : (hold.LeftArm ?? hold.Arm)) ?? 1) * (thick / now);
	return side === "Right" ? { ...hold, LeftArm: hold.LeftArm ?? hold.Arm ?? 1, Arm: share } : { ...hold, LeftArm: share };
}

// `hold` with the whole weapon, and so the hands on it, moved until `spotOf(pose)` is at `where`. A tool that moves itself has no place of its own to change.
export function withGun(weapon, hold, where, spotOf, focus, tune) {
	const key = gripKey(weapon, focus);
	if (!key) return hold;
	let out = hold;
	for (let i = 0; i < 6; i++) out = { ...out, [key]: add(out[key], sub(where, spotOf(pose(weapon, out, focus, tune)))) };
	return out;
}
// Which field says where the weapon is: none for a tool that moves itself, nor aimed with its own sights (they put it there)
export const gripKey = (weapon, focus) => (weapon.isPosed ? null : focus !== 1 ? "Grip" : weapon.isSighted ? null : "FocusGrip");
// The point of the weapon its place is told by: its barrel
export const gunPoint = (weapon, shown) => point(shown.handle, weapon.grips.Barrel);

// Where the arm's hand is DRAWN. `arm.hand` is the hold's own point; the arm is pushed off it, away from the gun (`Stand`, or by its thickness), by up to 0.38 studs. Two holds with one
// `hand` looked different for it, so everything the page tells, drags and pastes is this one.
export const drawnHand = (arm) => add(arm.hand, arm.offset);
// `hold` with that arm's hand drawn at `where`. The way it is pushed turns a little as the hand moves, so by a few steps.
export function withDrawnHand(weapon, hold, side, where, focus, tune) {
	let out = hold;
	for (let i = 0; i < 12; i++) {
		const arm = pose(weapon, out, focus, tune)[side], off = sub(where, drawnHand(arm));
		if (length(off) < 1e-6) break;
		out = withHand(weapon, out, side, add(arm.hand, off), focus, tune);
	}
	return out;
}
