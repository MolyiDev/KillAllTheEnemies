// Third person: the R6 body holding the weapon as the game has it (body.js), and the hands, the weapon and the body moved by hand. What is changed here is
// for that weapon in third person alone (README.md, "Third person").
import * as THREE from "three";
import { OrbitControls } from "./three/OrbitControls.js";
import { stand, withHand, withWeapon, hasLeft, SIZES, FLOOR } from "./body.js";
import { point, unpoint, position, length, sub } from "./pose.js";
import { surface, bodyChecks } from "./checks.js";
import { makeStore, rounded, same } from "./store.js";
import { matrix, loadWeapon, partMeshes, showClear, cornersInto, pixels, under, label, render } from "./draw.js";

const GAP = 10, PANEL = 236;
const SKIN = 0xf5cd96, SHIRT = 0x5f7896, PANTS = 0x3d4457;
const DEGREES = 180 / Math.PI, FAR_AIM = 60;
// The game's own camera (CameraController): this far behind a point over the body's root, then to the right and up, at this field of view
const CAMERA = { over: [0, 1.5, 0], behind: 12.5, shoulder: [3, 0.5, 0], head: [0, 0.5, 0], near: 10, fov: 70 };
// Where each button looks from; the first is how a weapon opens
const VIEWS = [["Front right", [0.7, 0.2, -0.7]], ["Game", null], ["Front", [0, 0.06, -1]], ["Right", [1, 0.06, 0]], ["Left", [-1, 0.06, 0]], ["Behind left", [-0.85, 0.32, 0.55]], ["Above", [0, 1, 0.001]]];
const PLACES = { Left: "Left hand", Right: "Right hand", Weapon: "Weapon" };
const AXES = ["right", "up", "forward"];

// The sliders: which card, its words, the field (and which of its numbers), how it is shown
const degrees = { scale: DEGREES, unit: "degrees", step: 1 };
const GUN_SLIDES = [
	["Left", "Under grip", "Drop", 1, { min: -1, max: 1, step: 0.01, unit: "studs" }, "How far this hand sits under its place on the weapon. Less than 0: over it."],
	["Right", "Under grip", "Drop", 0, { min: -1, max: 1, step: 0.01, unit: "studs" }, "How far this hand sits under its place on the weapon. Less than 0: over it."],
	["Weapon", "Tip up", "Tilt", null, { min: -45, max: 45, ...degrees }, "The front of the weapon, up or down from where the player aims."],
	["Weapon", "Turn body", "Blade", null, { min: -30, max: 100, ...degrees }, "How far the chest turns to the right. It brings the left shoulder nearer to the weapon."],
	["Weapon", "Lean head", "HeadRoll", null, { min: -45, max: 45, ...degrees }, "The head leaned to the left shoulder, away from the weapon."],
];
const TOOL_SLIDES = [
	["Weapon", "Tip up", "Turn", 0, { min: -180, max: 180, ...degrees }, "The weapon turned in the hand: up and down."],
	["Weapon", "Turn", "Turn", 1, { min: -180, max: 180, ...degrees }, "The weapon turned in the hand: to the left and to the right."],
	["Weapon", "Roll", "Turn", 2, { min: -180, max: 180, ...degrees }, "The weapon turned in the hand: over to its side."],
];

// Only what differs from the game's hold, in one order
function differences(weapon, hold) {
	const out = {};
	for (const key of Object.keys(hold).sort()) {
		const value = rounded(hold[key]), was = weapon.hold[key];
		if (was === undefined ? [value].flat().every((x) => x === 0) : same(value, rounded(was))) continue;
		out[key] = value;
	}
	return Object.keys(out).length ? out : null;
}

export function makeThird({ $, renderer, ask, say, head }) {
	const store = makeStore({ key: "arm-editor-third", send: (all) => ask("third/draft", all), differences, show: () => show() });
	const out = { text: "", title: "" };
	let tune = {}, points = [], pitch = 0, chosen = "Right", isAsked = false;

	// ---- the stage ----
	const scene = new THREE.Scene();
	const sun = new THREE.DirectionalLight(0xffffff, 0.9);
	sun.position.set(0.7, 1, -0.55);
	const fill = new THREE.DirectionalLight(0xffffff, 0.45);
	fill.position.set(-0.4, 0.5, 1);
	scene.add(sun, fill, new THREE.HemisphereLight(0xffffff, 0x8f96a8, 1.25));
	const floor = new THREE.Mesh(new THREE.CircleGeometry(60, 48), new THREE.MeshLambertMaterial({ color: 0x5b6573 }));
	floor.rotation.x = -Math.PI / 2;
	floor.position.y = FLOOR;
	const grid = new THREE.GridHelper(60, 60, 0x75808f, 0x687382);
	grid.position.y = FLOOR + 0.005;
	scene.add(floor, grid);
	// An avatar's head is round, 1.25 across
	const round = new THREE.LatheGeometry([[0, -0.5], [0.38, -0.5], [0.46, -0.46], [0.5, -0.38], [0.5, 0.38], [0.46, 0.46], [0.38, 0.5], [0, 0.5]].map(([x, y]) => new THREE.Vector2(x, y)), 28);
	const cube = new THREE.BoxGeometry(1, 1, 1), edges = new THREE.EdgesGeometry(cube);
	const body = Object.fromEntries(Object.keys(SIZES).map((name) => {
		const mesh = new THREE.Mesh(name === "Head" ? round : cube, new THREE.MeshLambertMaterial({ color: name === "Torso" ? SHIRT : name.endsWith("Leg") ? PANTS : SKIN }));
		mesh.matrixAutoUpdate = false;
		if (name !== "Head") mesh.add(new THREE.LineSegments(edges, new THREE.LineBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.35 })));
		scene.add(mesh);
		return [name, mesh];
	}));
	const face = new THREE.Mesh(cube, new THREE.MeshBasicMaterial({ color: 0x1a1a1a }));
	face.matrixAutoUpdate = false;
	const drawn = new THREE.Group();
	const aimLine = new THREE.Line(new THREE.BufferGeometry(), new THREE.LineDashedMaterial({ color: 0xffffff, transparent: true, opacity: 0.5, dashSize: 0.25, gapSize: 0.2 }));
	aimLine.frustumCulled = false;
	scene.add(face, drawn, aimLine);

	async function open(name) {
		const weapon = store.byName(name);
		const loaded = await loadWeapon(weapon);
		if (store.wanted !== name) return;
		drawn.clear();
		drawn.add(...partMeshes(weapon, loaded));
		points = surface(weapon, loaded.data);
		const isNew = store.current !== weapon;
		store.current = weapon;
		store.live = null;
		if (isNew) {
			store.isBefore = false;
			if (!hasLeft(weapon) && chosen === "Left") chosen = "Right";
			frameAll();
		}
		build();
		show();
	}
	function pick(name) {
		store.wanted = name;
		open(name).catch(() => say("This weapon's model could not be read.", true));
	}

	// ---- views ----
	const poseNow = () => stand(store.current, store.now(), pitch, tune);
	function makeView(id) {
		const el = $(id), view = { id, el, camera: new THREE.PerspectiveCamera(40, 1, 0.05, 400), w: 1, h: 1, points: {}, at: VIEWS[0][0] };
		if (id === "body-game") return view;
		for (const place of Object.keys(PLACES)) {
			const dot = document.createElement("div");
			dot.className = `point ${place}`;
			dot.dataset.point = `${id}-${place}`;
			dot.append(document.createElement("span"));
			dot.addEventListener("pointerdown", (event) => grab(view, place, event));
			el.append(dot);
			view.points[place] = dot;
		}
		view.orbit = new OrbitControls(view.camera, el);
		view.orbit.enableDamping = false;
		view.orbit.addEventListener("change", () => draw());
		view.orbit.addEventListener("start", () => mark(view, null));
		return view;
	}
	// The button of where the view looks from: none once it is turned by hand
	function mark(view, at) {
		view.at = at;
		if (view === main) for (const button of $("body-views").children) button.classList.toggle("on", button.dataset.view === at);
	}
	function gameCamera(camera) {
		const turn = new THREE.Euler(pitch, 0, 0), way = (v) => new THREE.Vector3(...v).applyEuler(turn);
		// looking up, the floor stops it nearer (the PlayerModule's wall check, here by its middle alone), and nearer than `near` its shoulder goes in to the head
		const room = CAMERA.over[1] - FLOOR - 0.3, down = Math.sin(pitch) * CAMERA.behind;
		const behind = down > room ? (CAMERA.behind * room) / down : CAMERA.behind, share = Math.min(1, behind / CAMERA.near);
		camera.position.set(...CAMERA.over).add(way([0, 0, behind])).add(way(CAMERA.shoulder.map((v, i) => CAMERA.head[i] + (v - CAMERA.head[i]) * share)));
		camera.rotation.copy(turn);
		camera.fov = CAMERA.fov;
	}
	function lookFrom(view, at) {
		mark(view, at);
		if (!store.current) return;
		const way = VIEWS.find(([name]) => name === at)[1];
		if (!way) {
			gameCamera(view.camera);
			view.orbit.target.copy(view.camera.position).add(new THREE.Vector3(0, 0, -CAMERA.behind).applyEuler(view.camera.rotation));
			return view.orbit.update();
		}
		// near enough to see the body from the hips up, and the weapon whole
		const shown = stand(store.current, store.current.hold, pitch, tune), box = new THREE.Box3();
		store.current.parts.forEach((part, i) => cornersInto(box, shown.parts[i], part.size, point));
		for (const name of ["Torso", "Head", "Right Arm", "Left Arm"]) cornersInto(box, shown.body[name], SIZES[name], point);
		const middle = box.getCenter(new THREE.Vector3()), { min, max } = box;
		const corners = [0, 1, 2, 3, 4, 5, 6, 7].map((i) => [i & 1 ? min.x : max.x, i & 2 ? min.y : max.y, i & 4 ? min.z : max.z]);
		Object.assign(view.camera, { fov: 40, aspect: view.w / view.h });
		view.camera.updateProjectionMatrix();
		view.orbit.target.copy(middle);
		for (let far = 3; far < 40; far *= 1.04) {
			view.camera.position.copy(middle).add(new THREE.Vector3(...way).setLength(far));
			view.orbit.update();
			view.camera.updateMatrixWorld();
			if (corners.every((p) => (({ x, y, isBehind }) => !isBehind && x > view.w * 0.04 && x < view.w * 0.96 && y > 46 && y < view.h - 12)(pixels(view, p)))) break;
		}
	}
	const frameAll = () => (lookFrom(main, main.at ?? VIEWS[0][0]), lookFrom(above, "Above"));

	const placeOf = (shown, place) => (place === "Weapon" ? weaponPoint(shown) : shown[place].hand);
	// The weapon's own point: on its middle line, where it is clear of both hands
	const weaponPoint = (shown) => {
		const box = new THREE.Box3();
		store.current.parts.forEach((part) => cornersInto(box, part.offset, part.size, point));
		const middle = box.getCenter(new THREE.Vector3()), half = (box.max.z - box.min.z) / 2, { Right, Left } = store.current.grips;
		const clear = (p) => Math.min(...[Right, ...(hasLeft(store.current) ? [Left] : [])].map((hand) => length(sub(p, hand))));
		const places = [0, -0.35, 0.35].map((share) => [middle.x, middle.y, middle.z + half * share]);
		return point(shown.handle, clear(places[0]) > 0.6 ? places[0] : places.reduce((a, b) => (clear(b) > clear(a) ? b : a)));
	};
	const canMove = (place) => !store.current.isFixed && (place !== "Left" || hasLeft(store.current));

	function grab(view, place, event) {
		if (event.button !== 0) return;
		event.preventDefault();
		event.stopPropagation();
		document.activeElement?.blur();
		chosen = place;
		const start = store.now(), from = placeOf(stand(store.current, start, pitch, tune), place), s = pixels(view, from), dot = view.points[place];
		dot.setPointerCapture(event.pointerId);
		const move = (e) => {
			const p = under(view, from, s.x + e.clientX - event.clientX, s.y + e.clientY - event.clientY);
			store.live = moved(start, place, [0, 1, 2].map((i) => p[i] - from[i]));
			show();
		};
		const end = () => {
			for (const [name, does] of [["pointermove", move], ["pointerup", end], ["pointercancel", end]]) dot.removeEventListener(name, does);
			if (store.live) store.change(store.live);
			else show();
		};
		for (const [name, does] of [["pointermove", move], ["pointerup", end], ["pointercancel", end]]) dot.addEventListener(name, does);
		show();
	}
	const moved = (hold, place, by) => (place === "Weapon" ? withWeapon(store.current, hold, by, pitch, tune) : withHand(store.current, hold, place, by, pitch, tune));

	function draw() {
		if (isAsked || !store.current) return;
		isAsked = true;
		requestAnimationFrame(() => {
			isAsked = false;
			if (!$("stage").classList.contains("third")) return;
			const shown = poseNow(), weapon = store.current;
			for (const [name, mesh] of Object.entries(body)) matrix(mesh, shown.body[name], SIZES[name]);
			matrix(face, [...point(shown.body.Head, [0, 0.1, -0.61]), ...shown.body.Head.slice(3)], [0.6, 0.15, 0.06]);
			drawn.children.forEach((mesh, i) => {
				matrix(mesh, shown.parts[i], weapon.parts[i].size);
				showClear(mesh, weapon.parts[i].clear);
			});
			aimLine.visible = weapon.isGun;
			if (weapon.isGun) {
				const from = new THREE.Vector3(...shown.middle), to = new THREE.Vector3(0, Math.sin(shown.pitch), -Math.cos(shown.pitch)).multiplyScalar(FAR_AIM).add(new THREE.Vector3(...position(shown.body.Head)));
				aimLine.geometry.setFromPoints([from, to]);
				aimLine.computeLineDistances();
			}
			gameCamera(game.camera);
			for (const view of views) {
				render(renderer, scene, view, view === game ? 0x8fb4e0 : 0x64707f);
				const spots = [];
				for (const [place, dot] of Object.entries(view.points)) {
					const s = canMove(place) && pixels(view, placeOf(shown, place));
					dot.hidden = !s || s.isBehind || s.x < 0 || s.y < 0 || s.x > view.w || s.y > view.h;
					if (dot.hidden) continue;
					dot.style.transform = `translate(${s.x}px, ${s.y}px)`;
					dot.classList.toggle("chosen", chosen === place);
					dot.firstChild.textContent = PLACES[place];
					spots.push({ dot, x: s.x, y: s.y, side: place === "Left" ? "Left" : "Right" });
				}
				if (view.points.Left) label(view, spots, view === main ? [[0, 0, view.w, 42], [0, view.h - 44, 420, view.h]] : []);
			}
		});
	}

	function layout(W, H) {
		const side = Math.round(Math.min(480, Math.max(300, W * 0.27))), tall = H - PANEL - GAP * 3, wide = W - side - GAP * 3, half = Math.floor((tall - GAP) / 2);
		const set = (el, x, y, w, h) => Object.assign(el.style, { left: `${x}px`, top: `${y}px`, width: `${w}px`, height: `${h}px` });
		set(main.el, GAP, GAP, wide, tall);
		set(game.el, wide + GAP * 2, GAP, side, half);
		set(above.el, wide + GAP * 2, half + GAP * 2, side, tall - half - GAP);
		set($("body-panel"), GAP, tall + GAP * 2, W - GAP * 2, PANEL);
		const isFirstTime = main.w === 1;
		for (const view of views) (view.w = view.el.clientWidth), (view.h = view.el.clientHeight);
		if (isFirstTime) frameAll();
		draw();
	}

	// ---- numbers and sliders ----
	const cards = Object.fromEntries([...$("body-panel").querySelectorAll("[data-place]")].map((card) => [card.dataset.place, card]));
	const HELP = {
		Left: "0, 0, 0 is where the game has it now.",
		Right: "Drag the round points, or move the chosen one with the <b>arrows</b>, <b>Page Up</b> and <b>Page Down</b> (<b>Shift</b> bigger, <b>Ctrl</b> finer). Drag beside them to look round, zoom with the wheel.",
		Weapon: "",
	};
	// The three numbers of a place: a hand's are how far it is moved along the weapon, the weapon's where it is from the chest
	const fieldOf = (place) => (place !== "Weapon" ? place : store.current.isGun ? "Grip" : "Move");
	const numbersOf = (hold, place) => (([x, y, z]) => [x, y, -z])(hold[fieldOf(place)] ?? [0, 0, 0]);
	const slideOf = (hold, key, index) => (index === null ? (hold[key] ?? 0) : (hold[key]?.[index] ?? 0));
	const withSlide = (hold, key, index, value) => ({ ...hold, [key]: index === null ? value : (hold[key] ?? [0, 0, 0]).map((v, i) => (i === index ? value : v)) });
	const read = (input) => parseFloat(input.value.replace(",", "."));

	// The cards for this weapon: a gun and a tool that poses itself have other sliders
	function build() {
		const { isGun, isFixed, why } = store.current, slides = isGun ? GUN_SLIDES : TOOL_SLIDES;
		const kind = isFixed ? why : isGun ? "gun" : hasLeft(store.current) ? "two hands" : "one hand";
		if (build.kind === kind) return;
		build.kind = kind;
		for (const [place, card] of Object.entries(cards)) {
			const isOff = !canMove(place);
			card.hidden = isFixed && place !== "Left";
			card.innerHTML = `<h3>${isFixed ? "Only to look at" : PLACES[place]}</h3>${isOff ? `<p class="help">${isFixed ? `Nothing to change here: ${why}.` : "This hand is free. It hangs at the side."}</p>` : `<div class="numbers"><span></span>${AXES.map((a) => `<small>${a}</small>`).join("")}
				<label title="${place === "Weapon" ? "Moves the weapon and the hands on it" : "Moves the hand along the weapon"}">Place</label>${AXES.map((a, i) => `<input type="text" inputmode="decimal" data-axis="${i}" aria-label="${PLACES[place]} ${a}">`).join("")}</div>
				${slides.map(([on, word, , , { min, max, step, unit }, help], i) => (on !== place ? "" : `<div class="slide" title="${help}"><span>${word}</span><input type="range" data-slide="${i}" min="${min}" max="${max}" step="${step}" aria-label="${PLACES[place]} ${word}"><input type="text" data-slide="${i}" aria-label="${PLACES[place]} ${word} in ${unit}"></div>`)).join("")}<p class="help">${HELP[place]}</p>`}`;
			card.querySelector("label")?.addEventListener("click", () => ((chosen = place), show()));
			for (const input of card.querySelectorAll(".numbers input")) {
				const axis = Number(input.dataset.axis);
				const type = (value, what) => {
					if (!isFinite(value)) return show(true);
					const p = numbersOf(store.now(), place);
					p[axis] = value;
					store.change({ ...store.now(), [fieldOf(place)]: [p[0], p[1], -p[2]] }, what);
				};
				input.addEventListener("focus", () => ((chosen = place), draw(), input.select()));
				input.addEventListener("change", () => type(read(input)));
				input.addEventListener("keydown", (event) => {
					if (event.key === "Enter") input.blur();
					if (event.key !== "ArrowUp" && event.key !== "ArrowDown") return;
					event.preventDefault();
					type((parseFloat(input.value) || 0) + stride(event) * (event.key === "ArrowUp" ? 1 : -1), `type ${place}${axis}`);
					input.value = numbersOf(store.now(), place)[axis].toFixed(3);
				});
			}
			for (const input of card.querySelectorAll("[data-slide]")) {
				const [, , key, index, { scale = 1 }] = slides[input.dataset.slide];
				const made = () => (isFinite(read(input)) ? withSlide(store.holdOf(store.current.name), key, index, read(input) / scale) : null);
				if (input.type === "range") input.addEventListener("input", () => ((store.isBefore = false), (store.live = made()), show()));
				input.addEventListener("change", () => ((store.isBefore = false), store.change(made() ?? store.holdOf(store.current.name)), show(true)));
				if (input.type === "text") input.addEventListener("keydown", (event) => event.key === "Enter" && input.blur());
			}
		}
	}
	const stride = (event) => (event.ctrlKey ? 0.002 : event.shiftKey ? 0.05 : 0.01);
	// The arrow keys: the chosen place moved right, up or ahead of the body
	function press(event, axis, way) {
		if (!canMove(chosen)) return;
		const by = [0, 0, 0];
		by[axis] = stride(event) * way * (axis === 2 ? -1 : 1);
		store.change(moved(store.now(), chosen, by), `press ${chosen}${axis}`);
	}

	function show(isTyped = false) {
		if (!store.current || !$("stage").classList.contains("third")) return;
		const weapon = store.current, hold = store.now(), slides = weapon.isGun ? GUN_SLIDES : TOOL_SLIDES;
		head(store);
		$("body-main").querySelector("h2").textContent = `Third person${store.isBefore ? ", before your changes" : ""}`;
		for (const [place, card] of Object.entries(cards)) {
			card.querySelector("label")?.classList.toggle("chosen", chosen === place);
			for (const input of card.querySelectorAll("input")) {
				input.disabled = store.isBefore;
				if (input === document.activeElement && input.type === "text" && !isTyped) continue;
				if (input.dataset.axis) input.value = (numbersOf(hold, place)[input.dataset.axis] + 0).toFixed(3);
				else {
					const [, , key, index, { scale = 1, step }] = slides[input.dataset.slide], value = slideOf(hold, key, index) * scale;
					input.value = step < 1 ? value.toFixed(3) : Math.round(value * 10) / 10;
				}
			}
		}
		for (const [id, at] of [["aim-up", 40], ["aim-level", 0], ["aim-down", -35]]) $(id).classList.toggle("on", Math.round(pitch * DEGREES) === at);
		$("aim-pitch").value = pitch * DEGREES;
		$("aim-degrees").textContent = `${Math.round(pitch * DEGREES)}°`;
		warn(hold);
		draw();
	}
	function warn(hold) {
		const weapon = store.current, theirs = store.saved[weapon.name];
		const lines = weapon.isFixed ? [] : bodyChecks(weapon, hold, tune, points);
		if (!lines.length) lines.push(["fine", "Nothing wrong found."]);
		const isTaken = theirs && Object.entries(theirs.changes).every(([k, v]) => [v].flat().every((x, i) => Math.abs(x - [weapon.hold[k] ?? NaN].flat()[i]) < 1e-4));
		if (theirs && !isTaken && theirs.signature !== weapon.signature) lines.push(["note", "This weapon has changed since you saved it here. Look at it again."]);
		$("body-warnings").replaceChildren(...lines.map(([kind, text]) => Object.assign(document.createElement("li"), { className: kind, textContent: text })));
	}

	function aim(to) {
		pitch = to / DEGREES;
		if (main.at === "Game") lookFrom(main, "Game");
		show();
	}

	// A weapon's third person as saved.json has it: README.md says what each word is
	function entry(name) {
		const weapon = store.byName(name), changes = store.changesOf(name);
		if (!changes) return null;
		const hold = Object.fromEntries(Object.entries({ ...weapon.hold, ...changes }).map(([k, v]) => [k, rounded(v, 6)]));
		const shown = stand(weapon, hold, 0, tune), frames = { weapon: shown.handle, ...shown.body };
		const newFields = weapon.isGun ? ["OWN_HOLDS", ...["Right", "Left"].filter((k) => k in changes).map((k) => `THold.${k}`)] : Object.keys(changes).map((k) => `ownHolds.${k}`);
		return { at: store.edits[name]?.at, file: weapon.file, kind: weapon.kind, isNewModel: weapon.isNew, signature: weapon.signature, changes, newFields, hold,
			handInHandleSpace: Object.fromEntries((hasLeft(weapon) ? ["Right", "Left"] : ["Right"]).map((side) => [side, rounded(unpoint(shown.handle, shown[side].hand), 5)])), framesAimedLevel: Object.fromEntries(Object.entries(frames).map(([k, f]) => [k, rounded(f, 6)])) };
	}

	function load(data, saved, draft) {
		tune = data.tune;
		store.load(data.weapons, saved, draft);
		const only = data.weapons.filter((w) => w.isFixed).map((w) => w.name);
		out.text = `Not here: ${data.leftOut.map((w) => w.name).join(", ")}. This page cannot draw them.${only.length ? ` Only to look at: ${only.join(", ")}.` : ""}`;
		out.title = [...data.leftOut, ...data.weapons.filter((w) => w.isFixed)].map((w) => `${w.name}: ${w.why}`).join("\n");
	}

	// ---- the start ----
	for (const [index, [name]] of VIEWS.entries()) {
		const button = Object.assign(document.createElement("button"), { textContent: name, title: `Key ${index + 1}` });
		button.dataset.view = name;
		button.addEventListener("click", () => (lookFrom(main, name), draw()));
		$("body-views").append(button);
	}
	for (const bar of [$("body-views"), $("body-aim")]) bar.addEventListener("pointerdown", (event) => event.stopPropagation());
	const main = makeView("body-main"), game = makeView("body-game"), above = makeView("body-above"), views = [main, game, above];
	$("body-above").querySelector(".home").addEventListener("click", () => (lookFrom(above, "Above"), draw()));
	$("body-above").querySelector(".home").addEventListener("pointerdown", (event) => event.stopPropagation());
	$("aim-up").onclick = () => aim(40);
	$("aim-level").onclick = () => aim(0);
	$("aim-down").onclick = () => aim(-35);
	$("aim-pitch").oninput = () => aim(Number($("aim-pitch").value));
	mark(main, VIEWS[0][0]);
	const key = (pressed) => VIEWS[pressed - 1] && (lookFrom(main, VIEWS[pressed - 1][0]), draw());
	return { store, pick, show, layout, press, key, entry, load, out };
}
