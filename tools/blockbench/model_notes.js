/* Comments on the parts of a model, written in Blockbench and handed to Claude all at once.
   Select a part (or several), press C, write, Enter. Each comment is a numbered pin on the model and a line in the Comments panel. SEND writes them all, with a picture each, to
   Assets/models/notes/ and copies one line to paste in the chat. Comments not sent yet are kept when Blockbench closes, and are in Assets/models/notes/open.json.
   Loaded by File > Plugins > Load Plugin from File; an edit of this file is taken with Reload on the plugin (or a restart). How Claude answers a sent file: tools/blockbench/README.md */
(function () {
	const DIR = '/home/molyi/Projects/KillAllTheMonsters/Assets/models/notes/';
	const KEEP = 'model_notes_open';
	const RED = '#ff4d3d';
	const state = { notes: [], sent: null };
	const trash = [];
	let panel, pins, hit, down;

	const round = (v) => Math.round(v * 100) / 100;
	const list = (v) => v.toArray().map(round);
	const view = () => Preview.selected || Preview.all.find((p) => p.id == 'main');
	const pathOf = (project) => project.save_path || project.export_path || '';
	const isHere = (note) => Project && (note.path ? note.path == pathOf(Project) : note.model == Project.name);
	const write = (name, content, savetype) => Blockbench.writeFile(DIR + name, { content, savetype: savetype || 'text' });
	const pad = (n) => String(n).padStart(2, '0');
	const stamp = () => { const d = new Date(); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}_${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`; };

	function keep() {
		state.notes.forEach((note, i) => { note.n = i + 1; });
		localStorage.setItem(KEEP, JSON.stringify(state));
		try { write('open.json', JSON.stringify(state.notes, null, '\t')); } catch (err) { console.error(err); }
		drawPins();
	}

	// ---------------------------------------------------------------- where on the model
	function onDown(event) { down = event.button == 0 && view() && event.target == view().canvas ? [event.clientX, event.clientY] : null; }
	function onUp(event) {
		if (!down || Math.hypot(event.clientX - down[0], event.clientY - down[1]) > 4) return; // the camera was turned, nothing was picked
		const found = view().raycast(event);
		const spot = found && found.element && found.intersects.find((q) => q.object == found.element.mesh);
		hit = spot ? { uuid: found.element.uuid, point: list(Project.model_3d.worldToLocal(spot.point.clone())) } : null;
	}

	function boundsOf(element) {
		const box = new THREE.Box3(); // its own points: Box3.setFromObject counts Blockbench's outline and handles too
		const at = element.mesh.geometry && element.mesh.geometry.attributes.position;
		element.mesh.updateWorldMatrix(true, false);
		for (let i = 0; at && i < at.count; i++) box.expandByPoint(Project.model_3d.worldToLocal(new THREE.Vector3().fromBufferAttribute(at, i).applyMatrix4(element.mesh.matrixWorld)));
		return { min: list(box.min), max: list(box.max) };
	}
	function middleOf(parts) {
		if (!parts.length) return null;
		const box = new THREE.Box3();
		parts.forEach((p) => { box.expandByPoint(new THREE.Vector3(...p.min)); box.expandByPoint(new THREE.Vector3(...p.max)); });
		return list(box.getCenter(new THREE.Vector3()));
	}

	// ---------------------------------------------------------------- the picture: what they were looking at, the part's outline on, a ring where they clicked
	function picture(point) {
		const preview = view();
		const out = document.createElement('canvas');
		if (pins) pins.visible = false;
		Canvas.withoutGizmos(() => {
			Outliner.selected.forEach((e) => { if (e.mesh && e.mesh.outline) e.mesh.outline.visible = true; });
			preview.render();
			out.width = preview.canvas.width; out.height = preview.canvas.height;
			const ctx = out.getContext('2d');
			ctx.fillStyle = '#8a92a0'; ctx.fillRect(0, 0, out.width, out.height);
			ctx.drawImage(preview.canvas, 0, 0);
			if (point) {
				const p = Project.model_3d.localToWorld(new THREE.Vector3(...point)).project(preview.camera);
				ctx.beginPath(); ctx.arc((p.x + 1) / 2 * out.width, (1 - p.y) / 2 * out.height, out.height * 0.035, 0, Math.PI * 2);
				ctx.lineWidth = Math.max(3, out.height * 0.005); ctx.strokeStyle = RED; ctx.stroke();
			}
		});
		if (pins) pins.visible = true;
		return out.toDataURL('image/png');
	}

	// ---------------------------------------------------------------- pins
	function pinTexture(n) {
		const c = document.createElement('canvas'); c.width = c.height = 64;
		const ctx = c.getContext('2d');
		ctx.beginPath(); ctx.arc(32, 32, 28, 0, Math.PI * 2); ctx.fillStyle = RED; ctx.fill(); ctx.lineWidth = 5; ctx.strokeStyle = 'white'; ctx.stroke();
		ctx.fillStyle = 'white'; ctx.font = 'bold 34px sans-serif'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(n, 32, 35);
		return new THREE.CanvasTexture(c);
	}
	function clearPins() {
		if (!pins) return;
		pins.children.forEach((s) => { s.material.map.dispose(); s.material.dispose(); });
		if (pins.parent) pins.parent.remove(pins);
		pins = null;
	}
	function drawPins() {
		clearPins();
		if (!Project) return;
		pins = new THREE.Object3D(); pins.name = 'model_notes_pins';
		state.notes.filter((note) => isHere(note) && note.pin).forEach((note) => {
			const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: pinTexture(note.n), depthTest: false, transparent: true }));
			s.position.copy(Project.model_3d.localToWorld(new THREE.Vector3(...note.pin))); s.renderOrder = 900;
			s.onBeforeRender = () => { const k = view().calculateControlScale(s.position) * (view().isOrtho ? 3 : 1.6); if (Math.abs(s.scale.x - k) > k * 0.01) s.scale.set(k, k, 1); };
			pins.add(s);
		});
		scene.add(pins);
	}

	// ---------------------------------------------------------------- write, change, go back to one
	function ask(title, about, text, done) {
		const dialog = new Dialog({
			id: 'model_note', title, width: 520, buttons: ['Save (Enter)', 'dialog.cancel'], confirmIndex: 0, cancelIndex: 1,
			form: { about: { type: 'info', text: about }, text: { type: 'textarea', value: text || '', height: 130, full_width: true } },
			onConfirm(result) { const said = (result.text || '').trim(); if (said) done(said); },
		});
		dialog.show();
		const area = dialog.object && dialog.object.querySelector('textarea');
		if (!area) return;
		setTimeout(() => area.focus(), 30);
		area.addEventListener('keydown', (event) => { // Shift+Enter is a new line
			if (event.key == 'Enter' && !event.shiftKey) { event.preventDefault(); event.stopPropagation(); dialog.confirm(); }
		});
	}

	function add() {
		if (!Project) return;
		const chosen = Outliner.selected.filter((e) => e.mesh);
		const parts = chosen.map((e) => ({ name: e.name, uuid: e.uuid, ...boundsOf(e) }));
		const clicked = hit && chosen.some((e) => e.uuid == hit.uuid) ? hit.point : null;
		const preview = view();
		const note = {
			id: stamp(), n: 0, model: Project.name, path: pathOf(Project), parts, clicked, pin: clicked || middleOf(parts), text: '',
			camera: { position: list(preview.camera.position), target: list(preview.controls.target), projection: preview.isOrtho ? 'orthographic' : 'perspective', zoom: round(preview.camera.zoom) },
			image: '',
		};
		const image = picture(clicked);
		const names = [...new Set(parts.map((p) => p.name))];
		ask('Comment', names.length ? names.join(', ') : 'No part selected: a comment on the whole ' + Project.name, '', (text) => {
			note.text = text; note.image = `${note.id}_${note.model.replace(/[^\w-]+/g, '')}.png`;
			try { write(note.image, image, 'image'); } catch (err) { console.error(err); note.image = ''; }
			state.notes.push(note); keep();
			Blockbench.showQuickMessage(`Comment ${note.n} saved`, 900);
		});
	}

	function goTo(note) {
		const tab = ModelProject.all.find((p) => (note.path ? pathOf(p) == note.path : p.name == note.model));
		if (!tab) return Blockbench.showQuickMessage(note.model + ' is not open', 1500);
		if (tab != Project) tab.select();
		unselectAllElements();
		note.parts.forEach((part) => { // the model may have been loaded again since: then by its name
			const e = Outliner.elements.find((q) => q.uuid == part.uuid) || Outliner.elements.find((q) => q.name == part.name);
			if (e) e.markAsSelected();
		});
		updateSelection();
		view().loadAnglePreset({ position: note.camera.position, target: note.camera.target, projection: note.camera.projection, zoom: note.camera.zoom });
	}

	// ---------------------------------------------------------------- send
	function report(notes, name) {
		const lines = ['# Comments on models, written in Blockbench', '',
			`${notes.length} comments, ${name}. The words after "Says" are the user's own. Places are in the .bbmodel's units (what tools/models/*.py print); each picture is what they were looking at, the part outlined, a red ring where they clicked.`, ''];
		[...new Set(notes.map((note) => note.path || note.model))].forEach((key) => {
			const mine = notes.filter((note) => (note.path || note.model) == key);
			const tab = ModelProject.all.find((p) => pathOf(p) == key);
			lines.push(`## ${mine[0].model}`, '', `File: \`${mine[0].path || 'not saved to a file'}\``, '');
			if (tab && !tab.saved) lines.push('**Changed by hand in Blockbench and not saved**: ask before loading over it.', '');
			mine.forEach((note) => {
				const names = note.parts.map((p) => `\`${p.name}\` (${p.min.join(', ')} to ${p.max.join(', ')})`);
				lines.push(`### ${note.n}. ${[...new Set(note.parts.map((p) => p.name))].join(' + ') || 'The whole model'}`, '', 'Says:', '', ...note.text.split('\n').map((l) => '> ' + l), '', `- Parts: ${names.join('; ') || 'none selected'}`);
				if (note.clicked) lines.push(`- Clicked at: ${note.clicked.join(', ')}`);
				if (note.image) lines.push(`- Picture: \`${DIR + note.image}\``);
				lines.push('');
			});
		});
		return lines.join('\n');
	}

	async function copy(text) { // Blockbench's own Clipbench.setText throws on this PC (its clipboard module is not there): never it alone
		try { await navigator.clipboard.writeText(text); return true; } catch (err) { console.error(err); }
		const area = document.createElement('textarea');
		area.value = text; document.body.append(area); area.select();
		const done = document.execCommand('copy');
		area.remove();
		return done;
	}

	function send() {
		if (!state.notes.length) return Blockbench.showQuickMessage('No comments yet', 1200);
		const name = 'sent_' + stamp();
		const notes = JSON.parse(JSON.stringify(state.notes));
		try { write(name + '.md', report(notes, name)); write(name + '.json', JSON.stringify(notes, null, '\t')); } catch (err) {
			return Blockbench.showMessageBox({ title: 'Comments not sent', message: 'The file could not be written: ' + err.message, icon: 'error' });
		}
		state.sent = notes; state.notes.splice(0); keep();
		const line = `Fix my ${notes.length} comments on the models: ${DIR + name}.md`;
		copy(line).then((done) => {
			if (done) Blockbench.showQuickMessage('Copied. Paste it to Claude with Ctrl + V', 3500);
			else new Dialog({ id: 'model_note_line', title: 'Copy this line to Claude', width: 640, singleButton: true, form: { line: { type: 'textarea', value: line, height: 70, full_width: true } } }).show();
		});
	}

	function bringBack() {
		if (!state.sent) return;
		state.notes.unshift(...state.sent); state.sent = null; keep();
	}

	// ---------------------------------------------------------------- Blockbench
	BBPlugin.register('model_notes', {
		title: 'Model Comments', author: 'Kill All The Monsters', icon: 'rate_review', version: '1.0.0', variant: 'desktop',
		description: 'Select a part, press C, write a comment. SEND hands them all to Claude.',
		onload() {
			try { const kept = JSON.parse(localStorage.getItem(KEEP)); if (kept) { state.notes = kept.notes || []; state.sent = kept.sent || null; } } catch (err) { console.error(err); }
			const addAction = new Action('add_model_note', { name: 'Comment on Part', description: 'Write a comment on the selected parts', icon: 'add_comment', category: 'edit', keybind: new Keybind({ key: 67 }), condition: () => !!Project, click: add });
			const sendAction = new Action('send_model_notes', { name: 'Send Comments', description: 'Hand every comment to Claude', icon: 'send', category: 'edit', click: send });
			trash.push(addAction, sendAction);
			MenuBar.addAction(addAction, 'tools'); MenuBar.addAction(sendAction, 'tools');
			Mesh.prototype.menu.addAction(addAction, 0); Cube.prototype.menu.addAction(addAction, 0);
			panel = new Panel('model_notes', {
				name: 'Comments', icon: 'rate_review', growable: true, resizable: true, expand_button: true, default_side: 'right',
				default_position: { slot: 'right_bar', float_position: [0, 0], float_size: [320, 420], height: 340, folded: false },
				component: {
					data: () => state,
					methods: {
						add, send, bringBack, goTo,
						title: (note) => [...new Set(note.parts.map((p) => p.name))].join(' + ') || 'Whole model',
						edit(note) { ask('Change Comment', this.title(note), note.text, (text) => { note.text = text; keep(); }); },
						drop(note) { state.notes.splice(state.notes.indexOf(note), 1); keep(); },
					},
					template: `<div style="display:flex;flex-direction:column;height:100%;padding:6px 8px;gap:6px;box-sizing:border-box">
						<button style="width:100%" @click="add()">Comment on the selected part (C)</button>
						<div style="flex:1;overflow-y:auto;min-height:60px">
							<div v-if="!notes.length" style="opacity:.65;padding:8px 4px">No comments yet. Click a part, press C and write.</div>
							<div v-for="note in notes" :key="note.id + note.n" @click="goTo(note)" title="Click to see it as you did" style="display:flex;gap:7px;padding:6px 4px;cursor:pointer;border-bottom:1px solid var(--color-border)">
								<div style="flex:none;width:21px;height:21px;border-radius:50%;background:${RED};color:white;font-weight:bold;font-size:12px;line-height:21px;text-align:center">{{ note.n }}</div>
								<div style="flex:1;min-width:0"><div style="font-weight:bold;font-size:13px">{{ note.model }}: {{ title(note) }}</div><div style="white-space:pre-wrap;overflow-wrap:anywhere">{{ note.text }}</div></div>
								<i class="material-icons" style="flex:none;font-size:18px" title="Change" @click.stop="edit(note)">edit</i>
								<i class="material-icons" style="flex:none;font-size:18px" title="Delete" @click.stop="drop(note)">delete</i>
							</div>
						</div>
						<a v-if="sent && !notes.length" style="cursor:pointer;text-align:center" @click="bringBack()">Bring back the {{ sent.length }} I sent</a>
						<button v-if="notes.length" style="width:100%;background:var(--color-accent);color:var(--color-accent_text)" @click="send()">SEND {{ notes.length }} TO CLAUDE</button>
					</div>`,
				},
			});
			// Blockbench shares a side bar's height between its panels and leaves this one room for a single comment
			trash.push(panel, Blockbench.addCSS('.sidebar .panel_container:not(.folded):has(#panel_model_notes) { min-height: 340px; }'));
			document.addEventListener('pointerdown', onDown, true); document.addEventListener('pointerup', onUp, true);
			Blockbench.on('select_project', drawPins); Blockbench.on('close_project', drawPins);
			drawPins();
		},
		onunload() {
			clearPins(); trash.splice(0).forEach((q) => q.delete());
			document.removeEventListener('pointerdown', onDown, true); document.removeEventListener('pointerup', onUp, true);
			Blockbench.removeListener('select_project', drawPins); Blockbench.removeListener('close_project', drawPins);
		},
	});
})();
