import * as THREE from "three";
import { OrbitControls } from "./three/OrbitControls.js";
import { pose, point, add, sub, times, unit, length, withHand, withShoulder, withThickness } from "./pose.js";
import { surface, checks } from "./checks.js";

const $ = (id) => document.getElementById(id);
const SIDES = ["Left", "Right"];
const KEPT = "arm-editor"; // localStorage
const START = "python3 tools/arm_editor/start.py";
// What a hold may have that the game's THoldShape has not (README.md); nought when missing.
const NOUGHTS = ["LeftAhead", "RightSide", "RightDrop", "RightAhead", "RightRoll"];
const NOT_IN_GAME = ["LeftAhead", "RightSide", "RightAhead", "RightRoll", "LeftArm", "ScopeDrop"];

let weapons = [], tune = {}, home = "", current = null;
let saved = {}; // by name: what saved.json has
let edits = {}; // by name: { changes, at }, changes null for "as it was before any edit"; kept in the page and beside saved.json
const past = {}; // by name: { back: [hold], forward: [hold] }
const seen = JSON.parse(localStorage.getItem(`${KEPT}-look`) ?? "{}");
let focus = seen.focus ?? 0, isBefore = false, chosen = { side: "Left", kind: "hand" };
let live = null; // the hold while a point or a slider is being dragged

// ---- holds ----
const rounded = (v, places = 4) => (Array.isArray(v) ? v.map((x) => rounded(x, places)) : Math.round(v * 10 ** places) / 10 ** places + 0);
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const byName = (name) => weapons.find((w) => w.name === name);
const changesOf = (name) => (name in edits ? edits[name].changes : (saved[name]?.changes ?? null));
const holdOf = (name) => ({ ...byName(name).hold, ...changesOf(name) });
const now = () => (isBefore ? current.hold : (live ?? holdOf(current.name)));
const isUnsaved = (name) => name in edits && !same(edits[name].changes ?? {}, saved[name]?.changes ?? {});

// Only what differs from the weapon's own hold, in one order.
function differences(weapon, hold) {
	const out = {};
	for (const key of Object.keys(hold).sort()) {
		const value = rounded(hold[key]), was = weapon.hold[key];
		if (was === undefined && value === 0 && NOUGHTS.includes(key)) continue;
		if (key === "LeftArm" && was === undefined && value === rounded(hold.Arm ?? 1)) continue;
		if (key === "Arm" && was === undefined && value === 1) continue;
		if (was !== undefined && same(value, rounded(was))) continue;
		out[key] = value;
	}
	return Object.keys(out).length ? out : null;
}

const kept = () => {
	try {
		return JSON.parse(localStorage.getItem(KEPT)) ?? {};
	} catch {
		return {};
	}
};
const settled = {}; // by name: when the edit that was last saved from here was made
// Every unsaved edit goes in the page's own store at once and beside saved.json a moment later; another window's are left in.
function keep() {
	const all = { ...edits };
	for (const [name, edit] of Object.entries(kept())) if (!all[name] && edit.at > (settled[name] ?? saved[name]?.at ?? 0)) all[name] = edit;
	localStorage.setItem(KEPT, JSON.stringify(all));
	clearTimeout(keep.timer);
	keep.timer = setTimeout(() => ask("draft", all).catch(() => {}), 400);
}

let lastEdit = { what: "", at: 0 };
// The one way a hold is changed. `what`: edits of the same word close together are one step of Undo.
function change(hold, what = "") {
	const name = current.name, before = changesOf(name), after = differences(current, hold);
	live = null;
	if (!same(before, after)) {
		const steps = (past[name] ??= { back: [], forward: [] });
		const isSame = what && lastEdit.what === `${name} ${what}` && Date.now() - lastEdit.at < 700;
		if (!isSame) steps.back.push(before);
		steps.forward = [];
		lastEdit = { what: `${name} ${what}`, at: Date.now() };
		edits[name] = { changes: after, at: Date.now() };
		keep();
	}
	show();
}

function step(from, to) {
	const steps = past[current.name];
	if (!steps?.[from].length) return;
	steps[to].push(changesOf(current.name));
	edits[current.name] = { changes: steps[from].pop(), at: Date.now() };
	lastEdit.what = "";
	isBefore = false;
	keep();
	show();
}

// ---- the server ----
async function ask(path, body) {
	const reply = await fetch(`api/${path}`, body === undefined ? {} : { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
	const answer = await reply.json();
	if (!reply.ok) throw new Error(answer.error ?? reply.statusText);
	return answer;
}

function say(text, isBad = false) {
	$("message").textContent = text;
	$("message").className = `on${isBad ? " bad" : ""}`;
	clearTimeout(say.timer);
	say.timer = setTimeout(() => ($("message").className = ""), isBad ? 9000 : 2600);
}

// A weapon's arms as saved.json has them: README.md says what each word is.
function entry(name) {
	const weapon = byName(name), changes = changesOf(name);
	if (!changes) return null;
	const hold = Object.fromEntries(Object.entries({ ...weapon.hold, ...changes }).map(([k, v]) => [k, rounded(v, 6)]));
	const still = pose(weapon, hold, 0, tune), aimed = pose(weapon, hold, 1, tune);
	const newFields = Object.keys(changes).filter((k) => NOT_IN_GAME.includes(k) || (k === "Arm" && !hold.Fist) || (weapon.isPosed && /Side|Drop/.test(k)));
	const points = Object.fromEntries(SIDES.map((side) => {
		const arm = still[side], inGun = sub(weapon.grips[side], ["Side", "Drop", "Ahead"].map((k) => hold[side + k] ?? 0));
		return [side, {
			...(weapon.isPosed ? {} : { handInHandleSpace: rounded(inGun, 5) }), handInViewHeld: rounded(arm.hand, 5), handInViewAimed: rounded(aimed[side].hand, 5), shoulderInHoldSpace: hold[side],
			armCenterInViewHeld: rounded(arm.frame.slice(0, 3), 5), armCenterInViewAimed: rounded(aimed[side].frame.slice(0, 3), 5), thickness: rounded(arm.thick, 5), length: rounded(arm.long, 5), handEndPastPoint: rounded(arm.reach, 5), rollRadians: hold[`${side}Roll`] ?? 0,
		}];
	}));
	return { at: edits[name]?.at, file: weapon.file, kind: weapon.kind, isNewModel: weapon.isNew, signature: weapon.signature, changes, newFields, hold, points };
}

async function save() {
	const names = Object.keys(edits).filter((n) => byName(n) && isUnsaved(n));
	if (!names.length) return true;
	const sent = Object.fromEntries(names.map((n) => [n, entry(n)])), at = Object.fromEntries(names.map((n) => [n, edits[n].at]));
	try {
		saved = (await ask("save", sent)).weapons;
	} catch (error) {
		say(error instanceof TypeError ? `The tool has stopped. Your changes are kept in this page. Start it again with: ${START}` : `Not saved: ${error.message}. Your changes are kept in this page.`, true);
		return false;
	}
	for (const name of names) {
		settled[name] = at[name];
		if (edits[name].at === at[name]) delete edits[name];
	}
	keep();
	show();
	return true;
}

async function copy() {
	const box = $("line");
	try {
		await navigator.clipboard.writeText(box.value);
		return true;
	} catch {
		box.select();
		return document.execCommand("copy");
	}
}

async function send() {
	if (!(await save())) return;
	const count = Object.keys(saved).length;
	if (!count) return say("You have not changed any arms yet.");
	$("line").value = `Use my arms for ${count} weapon${count === 1 ? "" : "s"}: ${home}`;
	$("sent").showModal();
	const isCopied = await copy();
	$("sentTitle").textContent = isCopied ? "Saved and copied" : "Saved";
	$("sentText").textContent = isCopied ? "Paste this line to Claude:" : "It could not be copied. Select this line, copy it, and paste it to Claude:";
	$("line").select();
}

// ---- drawing ----
const renderer = new THREE.WebGLRenderer({ canvas: $("canvas"), antialias: true });
renderer.setScissorTest(true);
const scene = new THREE.Scene();
const FIRST = 1, OUTSIDE = 2; // layers: what only that kind of view draws
const sun = new THREE.DirectionalLight(0xffffff, 0.75);
sun.position.set(0.55, 1, 0.65);
const light = [sun, new THREE.HemisphereLight(0xffffff, 0x8f96a8, 1.25)];
scene.add(...light);
for (const l of light) l.layers.enableAll();

// The films' stage (film.luau), the eye 5.5 studs up, and three bodies nearer
const block = (size, at, color, layer = FIRST) => {
	const mesh = new THREE.Mesh(new THREE.BoxGeometry(...size), new THREE.MeshLambertMaterial({ color }));
	mesh.position.set(at[0], at[1] - 5.5, at[2] - 40);
	mesh.layers.set(layer);
	scene.add(mesh);
};
block([300, 1, 400], [0, -0.5, -60], 0x6e6e87);
block([200, 14, 2], [0, 7, -170], 0xc86e50);
block([8, 6, 8], [-14, 3, -30], 0x3cc85a);
block([8, 10, 8], [22, 5, -60], 0x5096dc);
block([6, 6, 6], [-20, 3, -80], 0xe6b43c);
for (const [x, z] of [[-6, -22], [3, -26], [11, -18], [-9, -110], [4, -118], [13, -104], [-4.5, 14], [8, 8]]) {
	block([2, 2, 1], [x, 3, z], 0x5a5046);
	block([1.2, 1.2, 1.2], [x, 4.6, z], 0x6e965a);
	block([2, 2, 1], [x, 1, z], 0x3c3c5a);
	for (const side of [-1.5, 1.5]) block([1, 2, 1], [x + side, 3, z], 0x6e965a);
}

const matrix = (mesh, f, size) => mesh.matrix.set(f[3] * size[0], f[4] * size[1], f[5] * size[2], f[0], f[6] * size[0], f[7] * size[1], f[8] * size[2], f[1], f[9] * size[0], f[10] * size[1], f[11] * size[2], f[2], 0, 0, 0, 1);
const drawn = new THREE.Group();
scene.add(drawn);
const arms = Object.fromEntries(SIDES.map((side) => {
	const mesh = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshLambertMaterial());
	mesh.matrixAutoUpdate = false;
	mesh.layers.enableAll();
	scene.add(mesh);
	return [side, mesh];
}));
// What the player's eye takes in, drawn in the outside views
const cone = new THREE.LineSegments(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.45 }));
cone.layers.set(OUTSIDE);
scene.add(cone);

const meshes = {}, textures = {};
const loadMesh = (name) => (meshes[name] ??= fetch(`data/meshes/${name}.bin`).then((r) => r.arrayBuffer()).then((bytes) => new Float32Array(bytes)));
const loadTexture = (name) => (textures[name] ??= new THREE.TextureLoader().loadAsync(`data/textures/${name}.png`).then((t) => {
	t.magFilter = t.minFilter = THREE.NearestFilter;
	t.generateMipmaps = t.flipY = false;
	t.colorSpace = THREE.SRGBColorSpace;
	return t;
}));

let points = [];
async function open(name) {
	const weapon = byName(name) ?? weapons[0];
	const data = await Promise.all(weapon.parts.map((p) => (p.mesh ? loadMesh(p.mesh) : null)));
	const maps = await Promise.all(weapon.parts.map((p) => (p.texture ? loadTexture(p.texture) : null)));
	if (open.last !== name) return;
	drawn.clear();
	weapon.parts.forEach((part, index) => {
		const geometry = data[index] ? new THREE.BufferGeometry() : new THREE.BoxGeometry(1, 1, 1);
		if (data[index]) {
			const rows = new THREE.InterleavedBuffer(data[index], 8);
			[["position", 3, 0], ["normal", 3, 3], ["uv", 2, 6]].forEach(([word, size, from]) => geometry.setAttribute(word, new THREE.InterleavedBufferAttribute(rows, size, from)));
		}
		const look = { map: maps[index], color: new THREE.Color().setRGB(...part.color, THREE.SRGBColorSpace) };
		const mesh = new THREE.Mesh(geometry, part.glow ? new THREE.MeshBasicMaterial(look) : new THREE.MeshLambertMaterial(look));
		mesh.matrixAutoUpdate = false;
		mesh.frustumCulled = false;
		mesh.layers.enableAll();
		drawn.add(mesh);
	});
	for (const side of SIDES) arms[side].material.color.setRGB(...weapon.skin, THREE.SRGBColorSpace);
	points = surface(weapon, data);
	const isNew = current !== weapon;
	current = weapon;
	live = null;
	if (isNew) {
		isBefore = false;
		for (const view of outside) view.frame();
	}
	show();
}
function pick(name) {
	open.last = name;
	open(name).catch(() => say("This weapon's model could not be read.", true));
}

// ---- views ----
const pixels = (view, p) => {
	const v = new THREE.Vector3(...p).applyMatrix4(view.camera.matrixWorldInverse);
	const isBehind = v.z > -0.02;
	v.applyMatrix4(view.camera.projectionMatrix);
	return { x: ((v.x + 1) / 2) * view.w, y: ((1 - v.y) / 2) * view.h, isBehind };
};
// The place under the pixel, as deep in the view as `p`
const under = (view, p, x, y) => {
	const ray = new THREE.Vector3((x / view.w) * 2 - 1, 1 - (y / view.h) * 2, 0.5).unproject(view.camera).sub(view.camera.position);
	const ahead = new THREE.Vector3();
	view.camera.getWorldDirection(ahead);
	const deep = new THREE.Vector3(...p).sub(view.camera.position).dot(ahead);
	return ray.multiplyScalar(deep / ray.dot(ahead)).add(view.camera.position).toArray();
};
const isInside = (view, s, room) => !s.isBehind && s.x > room && s.y > room && s.x < view.w - room && s.y < view.h - room;

function makeView(id) {
	const el = $(id), isFirst = id === "first";
	const view = { id, el, isFirst, camera: new THREE.PerspectiveCamera(40, 1, isFirst ? 0.05 : 0.02, 600), w: 1, h: 1, points: {} };
	view.camera.layers.enable(isFirst ? FIRST : OUTSIDE);
	const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
	el.prepend(svg);
	view.lines = {};
	for (const side of SIDES) {
		if (!isFirst) {
			const line = document.createElementNS("http://www.w3.org/2000/svg", "line");
			line.setAttribute("class", side);
			line.setAttribute("style", "stroke: var(--color); stroke-width: 2; stroke-dasharray: 5 5");
			svg.append(line);
			view.lines[side] = line;
		}
		for (const kind of ["shoulder", "hand"]) {
			const dot = document.createElement("div");
			dot.className = `point ${side} ${kind === "shoulder" && isFirst ? "turn" : ""}`;
			dot.dataset.point = `${id}-${side}-${kind}`;
			dot.append(document.createElement("span"));
			dot.addEventListener("pointerdown", (event) => grab(view, side, kind, event));
			el.append(dot);
			view.points[side + kind] = dot;
		}
	}
	if (isFirst) return view;
	view.eye = Object.assign(document.createElement("div"), { className: "eye", textContent: "Your eye" });
	el.append(view.eye);
	view.orbit = new OrbitControls(view.camera, el);
	view.orbit.enableDamping = false;
	view.orbit.addEventListener("change", () => draw());
	el.querySelector(".home").addEventListener("click", () => (view.frame(), draw()));
	el.querySelector(".home").addEventListener("pointerdown", (event) => event.stopPropagation());
	// From its side, near enough to see the weapon and both arms whole
	view.box = (aim) => {
		const at = pose(current, current.hold, aim, tune), box = new THREE.Box3();
		const corners = (f, size) => { for (const x of [-0.5, 0.5]) for (const y of [-0.5, 0.5]) for (const z of [-0.5, 0.5]) box.expandByPoint(new THREE.Vector3(...point(f, [x * size[0], y * size[1], z * size[2]]))); };
		current.parts.forEach((part, i) => corners(at.parts[i], part.size));
		for (const side of SIDES) corners(at[side].frame, at[side].size);
		return box;
	};
	view.frame = () => {
		const box = view.box(focus), middle = box.getCenter(new THREE.Vector3()), size = box.getSize(new THREE.Vector3());
		const far = (Math.max(size.z / Math.min(1.6, view.w / view.h), size.y, size.x) / 2 / Math.tan((20 * Math.PI) / 180)) * 1.28 + size.x / 2;
		view.camera.position.copy(middle).add(new THREE.Vector3(...(id === "left" ? [-1, 0.12, 0] : [-0.38, -1, 0])).setLength(far));
		view.orbit.target.copy(middle);
		view.orbit.update();
	};
	return view;
}
const first = makeView("first"), outside = [makeView("left"), makeView("below")], views = [first, ...outside];

// Where along the arm the point that turns it is: its true place, or as far towards it as the view shows
function turnPoint(view, arm) {
	const from = view.isFirst ? add(arm.hand, arm.offset) : arm.hand;
	const far = view.isFirst ? arm.long - arm.reach : length(sub(arm.shoulder, arm.hand));
	const room = view.isFirst ? 34 : 18;
	const whole = add(from, times(arm.up, far));
	if (isInside(view, pixels(view, whole), room)) return { p: whole, far, isTrue: true };
	for (let i = 200; i >= 1; i--) {
		const p = add(from, times(arm.up, (far * i) / 200));
		if (isInside(view, pixels(view, p), room)) return { p, far: (far * i) / 200, isTrue: false };
	}
	return null;
}

function place(view, shown) {
	const spots = [], taken = [];
	if (view.eye) {
		const s = pixels(view, [0, 0, 0]);
		view.eye.hidden = !isInside(view, s, 12);
		view.eye.style.transform = `translate(${s.x}px, ${s.y}px) translate(${s.x > view.w - 70 ? "-100%, -120%" : "8px, -50%"})`;
		if (!view.eye.hidden) taken.push(s.x > view.w - 70 ? [s.x - 66, s.y - 24, s.x, s.y] : [s.x, s.y - 10, s.x + 72, s.y + 10]);
	}
	for (const side of SIDES) {
		const arm = shown[side], turn = turnPoint(view, arm);
		const put = (kind, p, text) => {
			const dot = view.points[side + kind];
			const s = p && pixels(view, p);
			dot.hidden = !s || s.isBehind;
			if (dot.hidden) return;
			const x = Math.min(view.w - 14, Math.max(14, s.x)), y = Math.min(view.h - 14, Math.max(14, s.y));
			dot.style.transform = `translate(${x}px, ${y}px)`;
			dot.classList.toggle("chosen", chosen.side === side && chosen.kind === kind);
			const isOut = Math.abs(x - s.x) + Math.abs(y - s.y) > 1;
			dot.firstChild.textContent = isOut ? `${text}, out of view` : text;
			spots.push({ dot, x, y, side });
		};
		put("hand", arm.hand, `${side} hand`);
		put("shoulder", turn?.p, view.isFirst ? `Turn ${side.toLowerCase()} arm` : turn?.isTrue ? `${side} shoulder` : `${side} shoulder, ${length(sub(arm.shoulder, arm.hand)).toFixed(1)} away`);
		if (!view.lines[side]) continue;
		const a = pixels(view, arm.hand), b = turn && pixels(view, turn.p);
		view.lines[side].setAttribute("visibility", b ? "visible" : "hidden");
		if (b) for (const [k, v] of Object.entries({ x1: a.x, y1: a.y, x2: b.x, y2: b.y })) view.lines[side].setAttribute(k, v);
	}
	label(view, spots, taken);
}

// Each point's name beside it, in the first place where it lies on no other point, name or button and is whole
function label(view, spots, others) {
	const taken = [...others, [0, 0, 150, 30], ...(view.isFirst ? [] : [[view.w - 108, 0, view.w, 36]]), ...spots.map(({ x, y }) => [x - 15, y - 15, x + 15, y + 15])];
	for (const { dot, x, y, side } of spots) {
		const text = dot.firstChild, w = text.offsetWidth, h = 20;
		const beside = [[x - 18 - w, y - 10], [x + 18, y - 10]];
		if (side === "Right") beside.reverse();
		const places = [...beside, ...[-26, 26].flatMap((up) => beside.map(([l, t]) => [l, t + up])), ...[-38, 18].map((up) => [x - w / 2, y + up]), ...[-50, 42, -72, 64].flatMap((up) => beside.map(([l, t]) => [l, t + up]))];
		const cost = ([l, t]) => (l < 3 || t < 3 || l + w > view.w - 3 || t + h > view.h - 3 ? 1e6 : 0) + taken.reduce((sum, [a, b, c, d]) => sum + Math.max(0, Math.min(l + w, c) - Math.max(l, a)) * Math.max(0, Math.min(t + h, d) - Math.max(t, b)), 0);
		const best = places.find((p) => cost(p) === 0) ?? places.reduce((a, b) => (cost(b) < cost(a) ? b : a));
		taken.push([best[0], best[1], best[0] + w, best[1] + h]);
		text.style.transform = `translate(${best[0] - x + 10}px, ${best[1] - y + 10}px)`;
	}
}

// The hold with that arm turned about its hand until its line goes through `p`
function turned(hold, side, p, isFirst) {
	const start = pose(current, hold, focus, tune)[side], far = length(sub(start.shoulder, start.hand));
	let out = hold, off = isFirst ? start.offset : [0, 0, 0];
	for (let i = 0; i < 4; i++) {
		const way = sub(sub(p, off), start.hand);
		if (length(way) < 0.03) return null;
		out = withShoulder(current, hold, side, add(start.hand, times(unit(way), far)), focus, tune);
		if (!isFirst) break;
		off = pose(current, out, focus, tune)[side].offset;
	}
	return out;
}

function grab(view, side, kind, event) {
	if (event.button !== 0) return;
	event.preventDefault();
	event.stopPropagation();
	document.activeElement?.blur();
	chosen = { side, kind };
	const start = now(), arm = pose(current, start, focus, tune)[side], turn = turnPoint(view, arm);
	const from = kind === "hand" ? arm.hand : turn.p, s = pixels(view, from), dot = view.points[side + kind];
	dot.setPointerCapture(event.pointerId);
	const move = (e) => {
		const p = under(view, from, s.x + e.clientX - event.clientX, s.y + e.clientY - event.clientY);
		if (kind === "hand") live = withHand(current, start, side, p, focus, tune);
		else if (turn.isTrue && !view.isFirst) live = withShoulder(current, start, side, p, focus, tune);
		else live = turned(start, side, p, view.isFirst) ?? live;
		show();
	};
	const end = (e) => {
		dot.removeEventListener("pointermove", move);
		dot.removeEventListener("pointerup", end);
		dot.removeEventListener("pointercancel", end);
		if (live) change(live);
		else show();
	};
	dot.addEventListener("pointermove", move);
	dot.addEventListener("pointerup", end);
	dot.addEventListener("pointercancel", end);
	show();
}

let isAsked = false;
function draw() {
	if (isAsked || !current) return;
	isAsked = true;
	requestAnimationFrame(() => {
		isAsked = false;
		const shown = pose(current, now(), focus, tune);
		drawn.children.forEach((mesh, i) => {
			matrix(mesh, shown.parts[i], current.parts[i].size);
			const clear = current.parts[i].clear[focus];
			mesh.visible = clear < 0.9;
			mesh.material.transparent = clear > 0;
			mesh.material.opacity = 1 - clear;
			mesh.material.depthWrite = clear === 0;
		});
		for (const side of SIDES) matrix(arms[side], shown[side].frame, shown[side].size);
		const tan = Math.tan((current.fov[focus] * Math.PI) / 360), far = 2.6 * (current.hold.Reach ?? 1);
		const edge = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => new THREE.Vector3(((x * tan * 16) / 9) * far, y * tan * far, -far)), eye = new THREE.Vector3();
		cone.geometry.setFromPoints(edge.flatMap((c, i) => [eye, c, c, edge[(i + 1) % 4]]));
		cone.frustumCulled = false;
		first.camera.fov = current.fov[focus];
		const box = $("canvas").getBoundingClientRect();
		for (const view of views) {
			view.camera.aspect = view.w / view.h;
			view.camera.updateProjectionMatrix();
			view.camera.updateMatrixWorld();
			const r = view.el.getBoundingClientRect();
			const x = r.left - box.left + 1, y = box.bottom - r.bottom + 1;
			renderer.setViewport(x, y, view.w, view.h);
			renderer.setScissor(x, y, view.w, view.h);
			renderer.setClearColor(view.isFirst ? 0x8fb4e0 : 0x64707f);
			renderer.render(scene, view.camera);
			place(view, shown);
		}
	});
}

function layout() {
	const stage = $("stage"), W = stage.clientWidth, H = stage.clientHeight, GAP = 10;
	const side = Math.round(Math.min(480, Math.max(300, W * 0.27)));
	const wide = Math.floor(Math.min(W - side - GAP * 3, ((H - 226 - GAP * 3) * 16) / 9)), tall = Math.floor((wide * 9) / 16);
	const set = (el, x, y, w, h) => Object.assign(el.style, { left: `${x}px`, top: `${y}px`, width: `${w}px`, height: `${h}px` });
	const rest = W - wide - GAP * 3, half = Math.floor((H - GAP * 3) / 2);
	set(first.el, GAP, GAP, wide, tall);
	set(outside[0].el, wide + GAP * 2, GAP, rest, half);
	set(outside[1].el, wide + GAP * 2, half + GAP * 2, rest, half);
	set($("panel"), GAP, tall + GAP * 2, wide, H - tall - GAP * 3);
	renderer.setPixelRatio(devicePixelRatio);
	renderer.setSize(W, H, false);
	for (const view of views) (view.w = view.el.clientWidth), (view.h = view.el.clientHeight);
	draw();
}

// ---- numbers, sliders, lists ----
const AXES = ["right", "up", "forward"];
const fields = {};
for (const card of document.querySelectorAll(".arm")) {
	const side = card.dataset.side;
	card.classList.add(side);
	card.innerHTML = `<h3>${side} arm</h3><div class="numbers"><span></span>${AXES.map((a) => `<small>${a}</small>`).join("")}
		${["hand", "shoulder"].map((kind) => `<label data-kind="${kind}">${kind[0].toUpperCase() + kind.slice(1)}</label>${AXES.map((a, i) => `<input type="text" inputmode="decimal" data-kind="${kind}" data-axis="${i}" aria-label="${side} ${kind} ${a}">`).join("")}`).join("")}</div>
		<div class="slide"><span>Thickness</span><input type="range" data-slide="thick" aria-label="${side} thickness" step="0.005"><input type="text" data-slide="thick" aria-label="${side} thickness in studs"></div>
		<div class="slide"><span>Roll</span><input type="range" data-slide="roll" min="-180" max="180" step="1" aria-label="${side} roll"><input type="text" data-slide="roll" aria-label="${side} roll in degrees"></div>`;
	fields[side] = card;
	for (const label of card.querySelectorAll("label")) label.addEventListener("click", () => ((chosen = { side, kind: label.dataset.kind }), show()));
	for (const input of card.querySelectorAll(".numbers input")) {
		const { kind, axis } = input.dataset;
		const type = (value, what) => {
			if (!isFinite(value)) return show(true);
			const p = numbersOf(now(), side, kind);
			p[axis] = value;
			change(withNumbers(now(), side, kind, p), what);
		};
		input.addEventListener("focus", () => ((chosen = { side, kind }), draw(), input.select()));
		input.addEventListener("change", () => type(parseFloat(input.value.replace(",", "."))));
		input.addEventListener("keydown", (event) => {
			if (event.key === "Enter") input.blur();
			if (event.key !== "ArrowUp" && event.key !== "ArrowDown") return;
			event.preventDefault();
			type((parseFloat(input.value) || 0) + stride(event, side, kind) * (event.key === "ArrowUp" ? 1 : -1), `type ${side}${kind}${axis}`);
			input.value = numbersOf(now(), side, kind)[axis].toFixed(3);
		});
	}
	for (const input of card.querySelectorAll("[data-slide]")) {
		const isThick = input.dataset.slide === "thick";
		const made = () => {
			const value = parseFloat(input.value.replace(",", "."));
			if (!isFinite(value)) return null;
			return isThick ? withThickness(current, holdOf(current.name), side, Math.min(9, Math.max(0.05, value)), tune) : { ...holdOf(current.name), [`${side}Roll`]: (value * Math.PI) / 180 };
		};
		if (input.type === "range") input.addEventListener("input", () => ((isBefore = false), (live = made()), show()));
		input.addEventListener("change", () => (isBefore = false, change(made() ?? holdOf(current.name)), show(true)));
		if (input.type === "text") input.addEventListener("keydown", (event) => event.key === "Enter" && input.blur());
	}
}

// A point as the page's numbers: studs right of, above and ahead of the player's eye, the weapon held
function numbersOf(hold, side, kind) {
	const p = kind === "hand" ? pose(current, hold, 0, tune)[side].hand : hold[side];
	return [p[0], p[1], -p[2]];
}
function withNumbers(hold, side, kind, [x, y, z]) {
	return kind === "hand" ? withHand(current, hold, side, [x, y, -z], 0, tune) : { ...hold, [side]: [x, y, -z] };
}
// How far one press goes: the shoulder's as much farther as it is off, so the arm turns by about as much as the hand moves
function stride(event, side, kind) {
	const size = event.ctrlKey ? 0.002 : event.shiftKey ? 0.05 : 0.01;
	if (kind === "hand") return size;
	const arm = pose(current, now(), 0, tune)[side];
	return rounded(size * Math.max(1, length(sub(arm.shoulder, arm.hand)) / arm.long), 3);
}

function show(isTyped = false) {
	if (!current) return;
	const name = current.name, hold = now(), shown = pose(current, hold, 0, tune);
	localStorage.setItem(`${KEPT}-look`, JSON.stringify({ name, focus }));
	$("name").textContent = name;
	$("tag").hidden = !current.isNew;
	$("crosshair").hidden = focus === 1 && current.isSighted; // the game's gives way to the sights
	$("held").classList.toggle("on", focus === 0);
	$("aimed").classList.toggle("on", focus === 1);
	$("before").classList.toggle("on", isBefore);
	$("before").textContent = isBefore ? "SHOW NOW" : "SHOW BEFORE";
	$("before").disabled = !isBefore && !changesOf(name) && !live;
	$("stage").classList.toggle("was", isBefore);
	first.el.querySelector("h2").textContent = `First person, ${focus ? "aimed" : "held"}${isBefore ? ", before your changes" : ""}`;
	$("undo").disabled = !past[name]?.back.length;
	$("redo").disabled = !past[name]?.forward.length;
	$("reset").disabled = !changesOf(name);
	const unsaved = Object.keys(edits).filter((n) => byName(n) && isUnsaved(n)).length;
	$("save").disabled = !unsaved;
	$("save").textContent = unsaved ? `Save ${unsaved}` : "Saved";
	for (const side of SIDES) {
		const thick = shown[side].thick, roll = ((hold[`${side}Roll`] ?? 0) * 180) / Math.PI, reach = current.hold.Reach ?? 1;
		for (const label of fields[side].querySelectorAll("label")) label.classList.toggle("chosen", chosen.side === side && chosen.kind === label.dataset.kind);
		for (const input of fields[side].querySelectorAll("input")) {
			if (input === document.activeElement && input.type === "text" && !isTyped) continue;
			const { kind, axis, slide } = input.dataset;
			if (kind) input.value = (numbersOf(hold, side, kind)[axis] + 0).toFixed(3);
			else if (slide === "thick") {
				if (input.type === "range") (input.min = 0.1), (input.max = rounded(0.9 * reach, 2));
				input.value = thick.toFixed(3);
			} else input.value = Math.round(roll * 10) / 10;
			input.disabled = isBefore;
		}
	}
	warn(hold);
	list();
	draw();
}

function warn(hold) {
	const lines = checks(current, hold, tune, points).map((text) => ["", text]);
	if (!lines.length) lines.push(["fine", "Nothing wrong found."]);
	const theirs = saved[current.name];
	// taken over as they are, their own numbers make the hold another one: that is no change to tell of
	const isTaken = theirs && Object.entries(theirs.changes).every(([k, v]) => [v].flat().every((x, i) => Math.abs(x - [current.hold[k] ?? NaN].flat()[i]) < 1e-4));
	if (theirs && !isTaken && theirs.signature !== current.signature) lines.push(["note", "This weapon has changed since you saved its arms. Look at them again."]);
	$("warnings").replaceChildren(...lines.map(([kind, text]) => Object.assign(document.createElement("li"), { className: kind, textContent: text })));
}

const GROUPS = [["Long guns", (w) => w.kind === "Rifle"], ["Pistols", (w) => w.kind === "Pistol"], ["Big guns", (w) => !w.isPosed], ["Hand weapons and spells", () => true]];
function order() {
	const left = [...weapons];
	return GROUPS.map(([title, fits]) => [title, left.filter(fits).map((w) => left.splice(left.indexOf(w), 1)[0]).sort((a, b) => b.isNew - a.isNew || a.name.localeCompare(b.name))]);
}
function list() {
	const wanted = $("search").value.trim().toLowerCase();
	const marks = weapons.map((w) => (isUnsaved(w.name) ? 2 : saved[w.name] ? 1 : 0)).join("");
	const key = `${wanted}|${current?.name}|${marks}`;
	if (list.key === key) return;
	const isMoved = list.shown !== current?.name;
	(list.key = key), (list.shown = current?.name);
	const rows = order().flatMap(([title, group]) => {
		const found = group.filter((w) => w.name.toLowerCase().includes(wanted));
		if (!found.length) return [];
		return [Object.assign(document.createElement("h4"), { textContent: title }), ...found.map((weapon) => {
			const row = document.createElement("button"), mark = document.createElement("i");
			row.textContent = weapon.name;
			row.classList.toggle("on", weapon === current);
			mark.className = isUnsaved(weapon.name) ? "changed" : saved[weapon.name] ? "saved" : "";
			mark.title = isUnsaved(weapon.name) ? "Changed, not saved" : saved[weapon.name] ? "Your arms are saved" : "";
			row.append(mark);
			row.addEventListener("click", () => pick(weapon.name));
			return row;
		})];
	});
	if (!rows.length) rows.push(Object.assign(document.createElement("h4"), { textContent: "No weapon has that name." }));
	$("weapons").replaceChildren(...rows);
	if (isMoved) $("weapons").querySelector(".on")?.scrollIntoView({ block: "nearest" });
}

// ---- buttons and keys ----
function go(by) {
	const names = order().flatMap(([, group]) => group.map((w) => w.name));
	pick(names[(names.indexOf(open.last) + by + names.length) % names.length]);
}
function look(at) {
	// the outside views go along with the weapon, from wherever they look
	for (const view of outside) {
		const moved = view.box(at).getCenter(new THREE.Vector3()).sub(view.box(focus).getCenter(new THREE.Vector3()));
		view.camera.position.add(moved);
		view.orbit.target.add(moved);
		view.orbit.update();
	}
	focus = at;
	show();
}
function toggleBefore() {
	if (!isBefore && !changesOf(current.name)) return;
	isBefore = !isBefore;
	show(true);
}
$("previous").onclick = () => go(-1);
$("next").onclick = () => go(1);
$("held").onclick = () => look(0);
$("aimed").onclick = () => look(1);
$("before").onclick = toggleBefore;
$("undo").onclick = () => step("back", "forward");
$("redo").onclick = () => step("forward", "back");
$("reset").onclick = () => ((isBefore = false), change(current.hold));
$("save").onclick = async () => (await save()) && say("Saved.");
$("send").onclick = send;
$("copy").onclick = async () => ($("sentTitle").textContent = (await copy()) ? "Copied" : "Not copied: select the line and copy it");
$("close").onclick = () => $("sent").close();
$("search").oninput = list;
$("search").onkeydown = (event) => {
	if (event.key === "Enter") $("weapons").querySelector("button")?.click();
};
$("refresh").onclick = async () => {
	$("refresh").disabled = true;
	$("refresh").textContent = "Reading...";
	try {
		const { failed } = await ask("refresh", {});
		await load();
		say(failed ? "Some weapons could not be read. The rest are up to date." : "The weapons are up to date.", failed);
	} catch (error) {
		say(error instanceof TypeError ? `The tool has stopped. Start it again with: ${START}` : `The weapons could not be read: ${error.message}`, true);
	}
	$("refresh").disabled = false;
	$("refresh").textContent = "Reload the models";
};
addEventListener("keydown", (event) => {
	if ($("sent").open || !current) return;
	const key = event.key.toLowerCase();
	if (event.ctrlKey && key === "s") return event.preventDefault(), $("save").click();
	if (event.target.matches?.("input[type=text], input[type=search], textarea")) return;
	if (event.ctrlKey && key === "z") return event.preventDefault(), step(...(event.shiftKey ? ["forward", "back"] : ["back", "forward"]));
	if (event.ctrlKey && key === "y") return event.preventDefault(), step("forward", "back");
	if (event.target.matches?.("input[type=range]")) return;
	const way = { arrowleft: [0, -1], arrowright: [0, 1], arrowdown: [1, -1], arrowup: [1, 1], pagedown: [2, -1], pageup: [2, 1] }[key];
	if (way) {
		event.preventDefault();
		if (isBefore) return;
		const { side, kind } = chosen, p = numbersOf(now(), side, kind);
		p[way[0]] += stride(event, side, kind) * way[1];
		return change(withNumbers(now(), side, kind, p), `press ${side}${kind}${way[0]}`);
	}
	if (event.ctrlKey || event.altKey || event.metaKey) return;
	if (key === "b") toggleBefore();
	if (key === "[") go(-1);
	if (key === "]") go(1);
});

async function load() {
	const [data, theirs] = await Promise.all([fetch("data/weapons.json").then((r) => r.json()), ask("saved")]);
	({ weapons, tune } = data);
	for (const weapon of weapons) for (const [key, value] of Object.entries(weapon.hold)) weapon.hold[key] = rounded(value, 6);
	saved = theirs.weapons;
	home = theirs.path;
	// the newer of what this page kept and what the tool kept for it
	edits = {};
	for (const [name, edit] of [...Object.entries(theirs.draft), ...Object.entries(kept())]) if (!edits[name] || edit.at >= edits[name].at) edits[name] = edit;
	// not one that was already saved from another window
	for (const [name, edit] of Object.entries(edits)) if (saved[name]?.at >= edit.at) delete edits[name];
	const out = $("out");
	out.textContent = `Not here: ${data.leftOut.map((w) => w.name).join(", ")}. Their own code moves them.`;
	out.title = data.leftOut.map((w) => `${w.name}: ${w.why}`).join("\n");
	pick(byName(current?.name ?? seen.name)?.name ?? "AK-47");
}

new ResizeObserver(layout).observe($("stage"));
layout();
load().catch((error) => say(`The weapons could not be read. Start the tool again with: ${START} (${error.message})`, true));
