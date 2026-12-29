// Copy and paste: one weapon's settings put on others. What is copied stays in the page's own memory, so it is there after a reload.
import { drawnHand, pose, sub, add, length, turnOf, unturn, withDrawnHand, withGun, withThickness } from "./pose.js";
import { hasLeft } from "./body.js";
import { rounded } from "./store.js";

// what a field that is not there stands for: both arms are `Arm` thick unless the left has its own
const NONE = (hold, key) => (key === "LeftArm" ? (hold.Arm ?? 1) : key === "Arm" ? 1 : 0);
const told = (hold, key) => {
	const value = rounded(hold[key] ?? NONE(hold, key));
	return [value].flat().every((x) => x === 0) ? 0 : value;
};
const near = (a, b) => [0, 1, 2].every((i) => Math.abs(([a].flat()[i] ?? 0) - ([b].flat()[i] ?? 0)) < 6e-4);
const NUDGES = ["Side", "Drop", "Ahead"];

// What can be ticked, by view: [its name, its words, how many numbers it has]. A thing of one number is ticked by its name, one of three by its name and
// 0, 1 or 2 (right, up, forward). The words are the panel's. The arms' thickness is pasted only by its own tick, never by "all" (the user's word).
const SIDES = ["Left", "Right"], AXES = ["right", "up", "forward"];
const ROWS = {
	first: [["LeftHand", "Left hand", 3], ["LeftShoulder", "Left shoulder", 3], ["LeftRoll", "Left roll", 1], ["RightHand", "Right hand", 3], ["RightShoulder", "Right shoulder", 3], ["RightRoll", "Right roll", 1], ["Weapon", "Weapon place", 3], ["WeaponTilt", "Weapon tilt", 1], ["Thick", "Thickness", 1]],
	gun: [["LeftHand", "Left place", 3], ["LeftUnder", "Left under grip", 1], ["RightHand", "Right place", 3], ["RightUnder", "Right under grip", 1], ["Move", "Weapon place", 3], ["Tip", "Tip up", 1], ["Turn", "Turn body", 1], ["Lean", "Lean head", 1]],
	tool: [["LeftHand", "Left place", 3], ["RightHand", "Right place", 3], ["Move", "Weapon place", 3], ["Tip", "Tip up", 1], ["Turn", "Turn", 1], ["Lean", "Roll", 1]],
};
const boxesIn = ([name, , n]) => (n === 1 ? [name] : AXES.map((_, i) => name + i));
// `theirs` where that number of `name` is ticked, `own` where it is not
const mixed = (is, name, theirs, own) => own.map((value, i) => (is(name + i) ? theirs[i] : value));

// First person: `from` ({ weapon, hold }) put on `weapon`, whose hold is `hold`; `is(box)`: that box is ticked. The hands keep to the target's own grips, off
// them by as much as the copied ones are off theirs. With `isSamePlace` they go where the copied ones are on the screen, and the weapon comes with them (its
// place ticked), the right hand staying on its grip: guns are lined up by their barrels, so one with its grip far under it has its hands lower with the same numbers. A hand with only some of its numbers
// ticked goes where the whole paste would put it in those, and stays where it was in the others, as the panel tells them.
// The size the weapon is drawn at, how thick and long its arms are, how it kicks and how near its sights come are the target's own.
export function pasteArms(from, weapon, hold, is, isSamePlace, tune) {
	const out = { ...hold }, notes = [], any = (name) => AXES.some((_, i) => is(name + i)), every = (name) => AXES.every((_, i) => is(name + i));
	const hands = SIDES.filter((side) => any(`${side}Hand`)), isPlace = any("Weapon") || is("WeaponTilt");
	const isApart = from.weapon.isPosed !== weapon.isPosed; // a gun and a tool that moves itself: their hands and their place are not told the same way
	const isLost = isApart && ((hands.length && !isSamePlace) || isPlace);
	if (isLost) notes.push(weapon.isPosed ? "its own code moves it, so only the shoulders and the roll can be pasted" : `${from.weapon.name}'s own code moves it, so only its shoulders and roll can be pasted`);
	else if (isPlace && weapon.isPosed) notes.push("its own code moves it, so its place stays as it was");
	for (const side of SIDES) {
		out[side] = mixed(is, `${side}Shoulder`, from.hold[side], hold[side]);
		if (is(`${side}Roll`)) out[`${side}Roll`] = from.hold[`${side}Roll`] ?? 0;
	}
	if (!isApart && !weapon.isPosed) {
		if (isPlace) {
			out.Grip = mixed(is, "Weapon", from.hold.Grip, hold.Grip);
			if (is("WeaponTilt")) for (const key of ["Cant", "Tilt"]) out[key] = from.hold[key] ?? 0;
			if (from.weapon.isSighted !== weapon.isSighted) notes.push("its aim stays as it was");
			else if (!weapon.isSighted) {
				out.FocusGrip = mixed(is, "Weapon", from.hold.FocusGrip, hold.FocusGrip);
				if (is("WeaponTilt")) out.FocusCant = from.hold.FocusCant;
			}
			if (is("Weapon1") && weapon.isScoped && from.hold.ScopeDrop !== undefined) out.ScopeDrop = from.hold.ScopeDrop;
		}
	}
	// both arms as thick, and so as long, as this weapon has them, whatever its new place would make of them; as the copied ones when that is ticked
	const theirs = pose(from.weapon, from.hold, 0, tune), before = pose(weapon, hold, 0, tune), wide = is("Thick") ? theirs : before;
	let made = withThickness(weapon, withThickness(weapon, out, "Right", wide.Right.thick, tune), "Left", wide.Left.thick, tune);
	const now = (side) => pose(weapon, made, 0, tune)[side];
	const isCarried = isSamePlace && any("Weapon") && !weapon.isPosed && hands.includes("Right");
	// the hand where it is drawn, as far off this weapon's own grip as the copied one is off its own
	const onGrip = (side) => {
		const arm = now(side);
		return add(arm.from, turnOf(arm.nudgeFrame, unturn(theirs[side].nudgeFrame, sub(drawnHand(theirs[side]), theirs[side].from))));
	};
	const isBare = (side) => length(theirs[side].offset) + length(now(side).offset) < 1e-6; // nothing pushes either arm: their numbers as they are
	const put = (side, where, isWhole) => {
		if (isWhole && isBare(side)) made = { ...made, ...Object.fromEntries(NUDGES.map((word) => [side + word, from.hold[side + word] ?? 0])) };
		else made = withDrawnHand(weapon, made, side, where, 0, tune);
	};
	if (isCarried) {
		if (!isApart && every("RightHand")) put("Right", onGrip("Right"), true);
		// from where it was before this paste in the numbers that are not ticked
		made = withGun(weapon, { ...made, Grip: hold.Grip }, mixed(is, "RightHand", drawnHand(theirs.Right), drawnHand(before.Right)), (shown) => drawnHand(shown.Right), 0, tune);
	}
	for (const side of hands) {
		if ((isCarried && side === "Right") || (isApart && !isSamePlace)) continue;
		const name = `${side}Hand`;
		put(side, mixed(is, name, isSamePlace ? drawnHand(theirs[side]) : onGrip(side), drawnHand(now(side))), every(name) && !isSamePlace);
	}
	// a hand that is not pasted is drawn where it was, whatever its shoulder does to it, unless the weapon takes it along
	if (!isPlace || weapon.isPosed) for (const side of SIDES) if (!hands.includes(side) && length(sub(drawnHand(now(side)), drawnHand(before[side]))) > 1e-4) put(side, drawnHand(before[side]), false);
	return { hold: made, note: notes.join("; ") };
}

// Third person: the same between two guns, or between two tools that move themselves. The hands' places are along the weapon from its own grips already.
export function pasteBody(from, weapon, hold, is) {
	if (weapon.isFixed) return { hold: null, note: "nothing can be changed on it" };
	if (from.weapon.isGun !== weapon.isGun) return { hold: null, note: `it is held in another way than ${from.weapon.name}, so nothing is pasted` };
	const out = { ...hold }, isLeft = hasLeft(weapon) && hasLeft(from.weapon), can = (box) => is(box) && (isLeft || !box.startsWith("Left")), nought = [0, 0, 0];
	for (const side of SIDES) out[side] = mixed(can, `${side}Hand`, from.hold[side] ?? nought, hold[side] ?? nought);
	if (weapon.isGun) {
		out.Drop = ["Right", "Left"].map((side, i) => (can(`${side}Under`) ? from.hold : hold).Drop[i]);
		out.Grip = mixed(is, "Move", from.hold.Grip, hold.Grip);
		for (const [box, key] of [["Tip", "Tilt"], ["Turn", "Blade"], ["Lean", "HeadRoll"]]) if (is(box)) out[key] = from.hold[key] ?? 0;
	} else {
		out.Move = mixed(is, "Move", from.hold.Move ?? nought, hold.Move ?? nought);
		out.Turn = ["Tip", "Turn", "Lean"].map((box, i) => ((is(box) ? from.hold : hold).Turn ?? nought)[i]);
	}
	const isAsked = AXES.some((_, i) => is(`LeftHand${i}`)) || (weapon.isGun && is("LeftUnder"));
	return { hold: out, note: isAsked && !isLeft ? (hasLeft(weapon) ? "its left hand stays as it was" : hasLeft(from.weapon) ? "its left hand is free, so nothing goes on it" : "") : "" };
}

// The buttons over the list and the list to paste to. `editor()` is the view on show: { store, word, order(), paste(from, weapon, hold, is, isSamePlace) }.
export function makeCopy({ $, editor, say }) {
	const keyOf = () => `arm-editor-copied-${editor().word}`;
	const inFirst = () => editor().word === "first";
	// What is not ticked, by view, and whether the hands go to the same place on the screen; kept over a reload
	const KEPT = "arm-editor-paste-numbers";
	const off = { first: [], gun: [], tool: [], isSamePlace: false, isOpen: true, ...JSON.parse(localStorage.getItem(KEPT) ?? "{}") };
	if (!off.isThickKnown) (off.first = [...off.first, "Thick"]), (off.isThickKnown = true);
	const isAll = (view) => boxesOf(view).every((box) => box === "Thick" || isOn(view)(box));
	const keepOff = () => localStorage.setItem(KEPT, JSON.stringify(off));
	const viewOf = (weapon) => (inFirst() ? "first" : weapon.isGun ? "gun" : "tool");
	const boxesOf = (view) => ROWS[view].flatMap(boxesIn);
	const isOn = (view) => (box) => boxesOf(view).includes(box) && !off[view].includes(box);
	const onIn = (view) => boxesOf(view).filter(isOn(view));
	const wordsOf = (view) => ROWS[view].flatMap((row) => {
		const all = boxesIn(row), on = all.filter(isOn(view));
		return !on.length ? [] : [row[1].toLowerCase() + (on.length < all.length ? ` (only ${on.map((box) => AXES[box.at(-1)]).join(" and ")})` : "")];
	});
	// The numbers on show, and those of them that a paste changed lit for a moment
	const numbers = () => new Map([...document.querySelectorAll("input[type=text]")].filter((box) => box.offsetParent).map((box) => [box, box.value]));
	let timer;
	function light(was) {
		for (const box of document.querySelectorAll("input.pasted")) box.classList.remove("pasted");
		const changed = [...was].filter(([box, value]) => box.value !== value).map(([box]) => box);
		for (const box of changed) box.classList.add("pasted");
		clearTimeout(timer);
		timer = setTimeout(() => changed.forEach((box) => box.classList.remove("pasted")), 6000);
		return changed.length;
	}
	const copied = () => {
		try {
			const kept = JSON.parse(localStorage.getItem(keyOf())), weapon = kept && editor().store.byName(kept.name);
			return weapon ? { weapon, hold: kept.hold } : null;
		} catch {
			return null;
		}
	};
	function copy() {
		const { store } = editor();
		if (store.current.isFixed) return say(`${store.current.name}: nothing can be changed on it.`);
		localStorage.setItem(keyOf(), JSON.stringify({ name: store.current.name, hold: store.now() }));
		show();
		say(`Copied: ${store.current.name}`);
	}
	// On each of `names`: one step of Undo there, and changed but not saved, as any edit
	function paste(names, isSamePlace = false) {
		const { store } = editor(), from = copied(), notes = [];
		if (!from) return say("Copy a weapon's arms first.");
		const alike = [], isOne = names.length === 1 && names[0] === store.current.name;
		let count = 0, isTold = false;
		// as it is, not as it was before its changes: that is what the paste is held against
		store.isBefore = false;
		editor().show(true);
		const was = numbers();
		for (const name of names) {
			// on itself: back to what was copied, number for number
			const weapon = store.byName(name), view = viewOf(weapon), isWhole = isAll(view);
			const { hold, note } = name === from.weapon.name && isWhole ? { hold: from.hold, note: "" } : editor().paste(from, weapon, store.holdOf(name), isOn(view), isSamePlace);
			if (note) notes.push(`${name}: ${note}.`), (isTold = isOne);
			if (!hold) continue;
			const old = store.holdOf(name);
			if ([...new Set([...Object.keys(old), ...Object.keys(hold)])].every((k) => near(told(hold, k), told(old, k)))) alike.push(name);
			else store.change(hold, "", name), count++;
		}
		editor().show(true);
		const lit = light(was), isPart = !isAll(viewOf(from.weapon));
		if (alike.length && !isTold) notes.push(`${alike.join(", ")}: ${alike.length === 1 && alike[0] === from.weapon.name ? "this is the weapon you copied" : `${isPart ? "what you ticked is " : ""}already the same as ${from.weapon.name}`}, so nothing changed.`);
		if (isOne && count && !lit) notes.push(`${names[0]}: its numbers were already the same as ${from.weapon.name}'s. Only how it is aimed changed.`);
		$("pasted").textContent = notes.join("\n");
		$("pasted").hidden = !notes.length;
		$("pasted").dataset.name = store.current.name;
		if (!count) return say("Nothing changed.");
		say(`Pasted from ${from.weapon.name} on ${names.length === 1 ? names[0] : `${count} weapons`}${isOne && lit ? `: ${lit} number${lit === 1 ? "" : "s"} changed` : ""}. Not saved yet.`);
	}
	function show() {
		const from = copied(), { current } = editor().store, view = current ? viewOf(current) : "first", on = onIn(view), all = boxesOf(view);
		if (current?.name !== $("pasted").dataset.name) $("pasted").hidden = true; // told of another weapon
		if ($("what-rows").dataset.view !== view) {
			$("what-rows").dataset.view = view;
const tick = (box, words) => `<label title="${words}"><input type="checkbox" data-box="${box}" aria-label="${words}"></label>`;
			$("what-rows").innerHTML = `<span></span>${AXES.map((axis, i) => `<button data-axis="${i}" title="Ticks or clears every ${axis}">${axis}</button>`).join("")}${ROWS[view].map(([name, words, n]) => `<button class="row" data-row="${name}" title="Ticks or clears this row">${words}</button>${n === 1 ? tick(name, words).replace("<label", '<label class="one"') : AXES.map((axis, i) => tick(name + i, `${words}, ${axis}`)).join("")}`).join("")}`;
		}
		for (const box of $("what-rows").querySelectorAll("input")) box.checked = on.includes(box.dataset.box);
		$("what-count").textContent = isAll(view) ? "all" : on.length ? `${on.length} of ${all.length}` : "nothing";
		// on a body the hands' places are the weapon's own already
		$("same-place").hidden = !inFirst();
		$("same").checked = off.isSamePlace;
		$("same").disabled = !on.some((box) => /Hand\d$/.test(box));
		$("copied").textContent = from ? `Copied: ${from.weapon.name}` : "Nothing copied yet";
		$("paste").disabled = $("paste-to").disabled = !from || !on.length;
	}
	const tickAll = (isTicked) => {
		const view = $("what-rows").dataset.view;
		off[view] = isTicked ? off[view].filter((box) => box === "Thick") : boxesOf(view);
		keepOff();
		show();
	};
	$("what-all").onclick = () => tickAll(true);
	$("what-none").onclick = () => tickAll(false);
	$("what-rows").onchange = ({ target }) => {
		const view = $("what-rows").dataset.view, box = target.dataset.box;
		off[view] = target.checked ? off[view].filter((b) => b !== box) : [...off[view], box];
		keepOff();
		show();
	};
	// a column's or a row's own word: all of it, or none when all of it is ticked
	$("what-rows").onclick = ({ target }) => {
		const { axis, row } = target.dataset, view = $("what-rows").dataset.view;
		if (axis === undefined && row === undefined) return;
		const group = ROWS[view].filter(([name, , n]) => (row ? name === row : n === 3)).flatMap((one) => (row ? boxesIn(one) : [one[0] + axis]));
		off[view] = group.every(isOn(view)) ? [...off[view], ...group] : off[view].filter((box) => !group.includes(box));
		keepOff();
		show();
	};
	$("same").onchange = () => ((off.isSamePlace = $("same").checked), keepOff());
	$("what").open = off.isOpen;
	$("what").ontoggle = () => ((off.isOpen = $("what").open), keepOff());
	const ticked = () => [...$("targets").querySelectorAll("input[data-name]:checked")].map((box) => box.dataset.name);
	const count = () => {
		const n = ticked().length;
		$("paste-go").disabled = !n;
		$("paste-go").textContent = n ? `Paste on ${n} weapon${n === 1 ? "" : "s"}` : "Paste";
		for (const all of $("targets").querySelectorAll("input:not([data-name])")) {
			const boxes = [...all.closest("section").querySelectorAll("input[data-name]")];
			all.checked = boxes.length > 0 && boxes.every((box) => box.checked);
		}
	};
	function choose() {
		const from = copied();
		if (!from) return;
		const { store } = editor();
		$("paste-title").textContent = `Paste ${from.weapon.name} on...`;
		const words = wordsOf(viewOf(from.weapon)), isWhole = isAll(viewOf(from.weapon));
		$("paste-words").textContent = `Pasted: ${isWhole ? `everything${words.includes("thickness") ? "" : " but the arms' thickness"}` : words.join(", ")}${inFirst() && off.isSamePlace && !$("same").disabled ? ", at the same place on the screen" : ""}.`;
		const tick = (text, name) => {
			const label = document.createElement("label"), box = Object.assign(document.createElement("input"), { type: "checkbox" });
			if (name) box.dataset.name = name;
			label.append(box, text);
			return label;
		};
		$("targets").replaceChildren(...editor().order().map(([title, group]) => {
			const part = document.createElement("section"), rest = group.filter((w) => w !== from.weapon && !w.isFixed), all = tick(title);
			all.className = "all";
			all.firstChild.addEventListener("change", (event) => (part.querySelectorAll("input[data-name]").forEach((box) => (box.checked = event.target.checked)), count()));
			part.append(all, ...rest.map((w) => {
				const label = tick(w.name, w.name);
				if (store.saved[w.name] || store.isUnsaved(w.name)) label.append(Object.assign(document.createElement("i"), { className: store.isUnsaved(w.name) ? "changed" : "saved", title: "You have already changed this one" }));
				return label;
			}));
			return part;
		}));
		count();
		$("paste-dialog").showModal();
	}
	$("targets").addEventListener("change", count);
	$("copy-arms").onclick = copy;
	const here = () => ($("paste").disabled ? say(copied() ? "Tick what to paste first." : "Copy a weapon's arms first.") : paste([editor().store.current.name], inFirst() && off.isSamePlace));
	$("paste").onclick = here;
	$("paste-to").onclick = choose;
	$("paste-cancel").onclick = () => $("paste-dialog").close();
	$("paste-go").onclick = () => {
		const names = ticked();
		$("paste-dialog").close();
		paste(names, inFirst() && off.isSamePlace);
	};
	return { copy, paste: here, show };
}
