// What may be wrong with a hold, in plain words: the cut end on screen, an arm through the gun or the other arm, a hand off the gun.
// The bars are Viewmodel.md 27's; the measures are round-rivals/clip.py's.
import { pose, point, unpoint, sub, add, turnOf, times, dot, length } from "./pose.js";

const HANDS_TOGETHER = { Pistol: true }; // the second hand holds the first
const FREE_HAND = new Set(["Melee", "Staff", "Skull", "Throw", "Cup", "Cast", "Shoulder"]); // the left hand hangs out of the view; the right one may float
const THROUGH = 5, TOGETHER = 1, FLOATS = 0.06;

// Points spread evenly over the weapon's surface, in the Handle's space, each with the area it stands for and its part.
export function surface(weapon, meshes) {
	const step = 0.02 * (weapon.hold.Reach ?? 1), rows = [];
	weapon.parts.forEach((part, index) => {
		const data = meshes[index];
		if (!data) return;
		const corner = (i) => point(part.offset, [data[i * 8] * part.size[0], data[i * 8 + 1] * part.size[1], data[i * 8 + 2] * part.size[2]]);
		for (let i = 0; i < data.length / 8; i += 3) {
			const a = corner(i), ab = sub(corner(i + 1), a), ac = sub(corner(i + 2), a);
			const area = length([ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0]]) / 2;
			const count = Math.max(1, Math.ceil(area / step ** 2));
			for (let k = 0; k < count; k++) {
				let u = (k + 0.5) / count, v = (k * 0.618034 + 0.31) % 1;
				if (u + v > 1) (u = 1 - u), (v = 1 - v);
				rows.push([...add(a, add(times(ab, u), times(ac, v))), area / count, index]);
			}
		}
	});
	return rows;
}

const inView = (p, tan, room = 1) => p[2] < -0.05 && Math.abs(p[1] / p[2]) < tan * room && Math.abs(p[0] / p[2]) < (tan * room * 16) / 9;

function moment(weapon, hold, focus, tune, points) {
	const found = [];
	const now = pose(weapon, hold, focus, tune);
	const tan = Math.tan((weapon.fov[focus] * Math.PI) / 360);
	const eye = points.filter((s) => weapon.parts[s[4]].clear[focus] < 0.9).map((s) => [point(now.handle, s), s[3]]);
	for (const side of ["Left", "Right"]) {
		const arm = now[side], half = arm.thick / 2, name = side === "Left" ? "left" : "right";
		// the cut end, a grid over it: seen when it is in the view and turned to the eye
		let isCut = false;
		for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) {
			const p = point(arm.frame, [(i / 2) * half, arm.long / 2, (j / 2) * half]);
			if (inView(p, tan) && dot(arm.up, p) < 0) isCut = true;
		}
		if (isCut) found.push(`The ${name} arm's cut end shows on screen`);
		let area = 0, gap = Infinity;
		for (const [p, a] of eye) {
			const l = unpoint(arm.frame, p), along = l[1] + arm.long / 2;
			gap = Math.min(gap, Math.hypot(Math.max(Math.abs(l[0]) - half, 0), Math.max(Math.abs(along - half) - half, 0), Math.max(Math.abs(l[2]) - half, 0)));
			if (Math.abs(l[0]) > half - 0.004 || Math.abs(l[2]) > half - 0.004 || along < 0.004 || along > arm.long - 0.004) continue;
			const isHeld = along < 1.05 * arm.thick && length(sub(p, arm.hand)) < 0.95 * arm.thick;
			if (!isHeld && inView(p, tan, 1.07)) area += a;
		}
		const share = (area / (arm.thick * arm.long)) * 100;
		if (share > THROUGH) found.push([`The ${name} arm goes through the weapon`, share]);
		// the strumming hand is in front of its strings, and the hand under a scope is let down out of its glass
		const isFree = FREE_HAND.has(weapon.kind) || (weapon.kind === "Guitar" && side === "Right") || (weapon.isScoped && focus === 1 && side === "Left");
		if (gap > FLOATS && !isFree) found.push(`The ${name} hand does not touch the weapon`);
	}
	let inside = 0;
	const N = 14, l = now.Left, r = now.Right;
	for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) for (let k = 0; k < N; k++) {
		const p = point(l.frame, [i, j, k].map((v, axis) => (v / (N - 1) - 0.5) * l.size[axis]));
		const q = unpoint(r.frame, p);
		if (q.every((v, axis) => Math.abs(v) < r.size[axis] / 2) && inView(p, tan, 1.07)) inside++;
	}
	const share = (inside / N ** 3) * 100;
	if (share > (HANDS_TOGETHER[weapon.kind] ? 18 : TOGETHER)) found.push(["The arms go through each other", share]);
	return found.map((f) => (Array.isArray(f) ? f : [f, null]));
}

export function checks(weapon, hold, tune, points) {
	const both = [moment(weapon, hold, 0, tune, points), moment(weapon, hold, 1, tune, points)];
	const lines = new Map();
	both.forEach((list, focus) => list.forEach(([text, share]) => lines.set(text, { ...lines.get(text), [focus]: share ?? true })));
	return [...lines].map(([text, at]) => {
		const most = Math.max(...Object.values(at).filter((v) => v !== true));
		const when = 0 in at && 1 in at ? "" : 0 in at ? " when held" : " when aimed";
		return `${text}${when}${isFinite(most) ? ` (${Math.max(1, Math.round(most))}%)` : ""}.`;
	});
}
