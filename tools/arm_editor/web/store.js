// One view's holds: what saved.json has, what is changed and not saved yet, and each weapon's undo. First and third person each have one of their own.
export const rounded = (v, places = 4) => (Array.isArray(v) ? v.map((x) => rounded(x, places)) : Math.round(v * 10 ** places) / 10 ** places + 0);
export const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// `key`: its place in the page's own memory; `send`: what keeps its unsaved edits beside saved.json; `differences(weapon, hold)`: what of a hold is
// not the weapon's own (null: nothing); `show`: draws it again after a change.
export function makeStore({ key, send, differences, show }) {
	const store = {
		weapons: [],
		current: null,
		saved: {}, // by name: what saved.json has
		edits: {}, // by name: { changes, at }, changes null for "as it was before any edit"; kept in the page and beside saved.json
		past: {}, // by name: { back: [hold], forward: [hold] }
		live: null, // the hold while a point or a slider is being dragged
		isBefore: false,
	};
	const settled = {}; // by name: when the edit that was last saved from here was made
	let lastEdit = { what: "", at: 0 }, timer;
	const kept = () => {
		try {
			return JSON.parse(localStorage.getItem(key)) ?? {};
		} catch {
			return {};
		}
	};
	const byName = (name) => store.weapons.find((w) => w.name === name);
	const changesOf = (name) => (name in store.edits ? store.edits[name].changes : (store.saved[name]?.changes ?? null));
	const holdOf = (name) => ({ ...byName(name).hold, ...changesOf(name) });
	const isUnsaved = (name) => name in store.edits && !same(store.edits[name].changes ?? {}, store.saved[name]?.changes ?? {});

	// Every unsaved edit goes in the page's own store at once and beside saved.json a moment later; another window's are left in.
	function keep() {
		const all = { ...store.edits };
		for (const [name, edit] of Object.entries(kept())) if (!all[name] && edit.at > (settled[name] ?? store.saved[name]?.at ?? 0)) all[name] = edit;
		localStorage.setItem(key, JSON.stringify(all));
		clearTimeout(timer);
		timer = setTimeout(() => send(all).catch(() => {}), 400);
	}

	// The one way a hold is changed. `what`: edits of the same word close together are one step of Undo; `name`: another weapon than the one on show.
	function change(hold, what = "", name = store.current.name) {
		const before = changesOf(name), after = differences(byName(name), hold);
		store.live = null;
		if (!same(before, after)) {
			const steps = (store.past[name] ??= { back: [], forward: [] });
			const isSame = what && lastEdit.what === `${name} ${what}` && Date.now() - lastEdit.at < 700;
			if (!isSame) steps.back.push(before);
			steps.forward = [];
			lastEdit = { what: `${name} ${what}`, at: Date.now() };
			store.edits[name] = { changes: after, at: Date.now() };
			keep();
		}
		show();
	}

	function step(from, to) {
		const name = store.current.name, steps = store.past[name];
		if (!steps?.[from].length) return;
		steps[to].push(changesOf(name));
		store.edits[name] = { changes: steps[from].pop(), at: Date.now() };
		lastEdit.what = "";
		store.isBefore = false;
		keep();
		show();
	}

	// `saved` is what the tool has now that the edits `at` (by name: when each was made) are in it
	function settle(saved, at) {
		store.saved = saved;
		for (const name of Object.keys(at)) {
			settled[name] = at[name];
			if (store.edits[name].at === at[name]) delete store.edits[name];
		}
		keep();
	}

	function load(weapons, saved, draft) {
		for (const weapon of weapons) for (const [name, value] of Object.entries(weapon.hold)) weapon.hold[name] = rounded(value, 6);
		Object.assign(store, { weapons, saved, edits: {} });
		// the newer of what this page kept and what the tool kept for it
		for (const [name, edit] of [...Object.entries(draft), ...Object.entries(kept())]) if (!store.edits[name] || edit.at >= store.edits[name].at) store.edits[name] = edit;
		// not one that was already saved from another window
		for (const [name, edit] of Object.entries(store.edits)) if (saved[name]?.at >= edit.at) delete store.edits[name];
	}

	const now = () => (store.isBefore ? store.current.hold : (store.live ?? holdOf(store.current.name)));
	const unsaved = () => Object.keys(store.edits).filter((n) => byName(n) && isUnsaved(n));
	return Object.assign(store, { byName, changesOf, holdOf, isUnsaved, now, unsaved, change, step, settle, load });
}
