// Holds the page's arithmetic (web/pose.js) against where the game's own code drew every part and both arms (prepare.py keeps that in data/drawn):
//   node tools/arm_editor/check.mjs ["<weapon>" ...]
// "still" is the hold itself; "moving" is the same code with its breathing and raise in it, their numbers handed to pose.js.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { pose, point, length, sub } from "./web/pose.js";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const data = `${process.env.ARM_EDITOR_DATA || `${root}/Assets/models/Guns/preview/viewmodel/arms`}/data`;
const { weapons, tune } = JSON.parse(fs.readFileSync(`${data}/weapons.json`));
const wanted = process.argv.slice(2);
const MOST = 0.002;
// How far the farthest corner of a part's box is from where the game has it
const apart = (a, b, size) => Math.max(...[-1, 1].flatMap((x) => [-1, 1].flatMap((y) => [-1, 1].map((z) => {
	const c = [(x * size[0]) / 2, (y * size[1]) / 2, (z * size[2]) / 2];
	return length(sub(point(a, c), point(b, c)));
}))));
const worst = { still: [0], moving: [0] };
let count = 0;
for (const weapon of weapons) {
	if (wanted.length && !wanted.includes(weapon.name)) continue;
	count++;
	const drawn = JSON.parse(fs.readFileSync(`${data}/drawn/${weapon.file}.json`));
	for (const [kind, moments] of Object.entries(drawn))
		for (const [moment, game] of Object.entries(moments)) {
			const posed = Object.keys(game.posed).length ? game.posed : null;
			const ours = pose(weapon, weapon.hold, moment === "aimed" ? 1 : 0, tune, game.motion, posed);
			let index = 0;
			for (const part of game.parts) {
				const side = part.name === "Right_Arm" ? "Right" : part.name === "Left_Arm" ? "Left" : null;
				const mine = side ? ours[side] : { frame: ours.parts[index], size: weapon.parts[index++].size };
				const off = Math.max(apart(mine.frame, part.frame, part.size), ...mine.size.map((s, i) => Math.abs(s - part.size[i])));
				if (off > worst[kind][0]) worst[kind] = [off, `${weapon.name}, ${moment}, ${part.name}`];
				if (!(off <= MOST)) { console.log(`  ${weapon.name} ${moment} (${kind}) ${part.name}: ${off.toFixed(4)} studs off`); process.exitCode = 1; }
			}
		}
}
console.log(`${count} weapons against the game's code, held and aimed. Farthest apart: ${worst.still[0].toFixed(6)} studs at rest (${worst.still[1]}), ${worst.moving[0].toFixed(6)} with its motion in (${worst.moving[1]})`);
