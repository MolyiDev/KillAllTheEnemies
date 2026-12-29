// Holds the page's third person (web/body.js) against where the game's own code put the body, both arms and the weapon (body.py; prepare.py keeps
// it in data/body):   node tools/arm_editor/check_body.mjs ["<weapon>" ...]
// "as it is" is the game with nothing changed; "changed" is a made-up hold run through the fields README.md lists, in a copy of the client.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { stand, inverse } from "./web/body.js";
import { length, sub, mul } from "./web/pose.js";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const data = `${process.env.ARM_EDITOR_DATA || `${root}/Assets/models/Guns/preview/viewmodel/arms`}/data`;
const { weapons, tune } = JSON.parse(fs.readFileSync(`${data}/third.json`));
const wanted = process.argv.slice(2);
const STUDS = 0.002, DEGREES = 0.1;
const axis = (f, i) => [f[3 + i], f[6 + i], f[9 + i]];
// The turn between two frames, by how far their axes are apart (exact for small turns, where an arccosine is not)
const turned = (a, b) => (Math.hypot(...[0, 1, 2].map((i) => length(sub(axis(a, i), axis(b, i))))) / Math.SQRT2) * (180 / Math.PI);
const worst = {}, moving = new Set();
let count = 0, bad = 0;
for (const weapon of weapons) {
	if (wanted.length && !wanted.includes(weapon.name)) continue;
	count++;
	const drawn = JSON.parse(fs.readFileSync(`${data}/body/${weapon.file}.json`));
	for (const [word, { hold, poses }] of Object.entries(drawn)) {
		const most = (worst[word] ??= { studs: [0, ""], degrees: [0, ""], weapons: 0 });
		most.weapons++;
		// A piece the weapon's own code turns or slides by the clock (a flame, a page) is held against the game only at the moment its place was read
		const still = drawn["as it is"].poses.map((game) => game.parts.map((p) => mul(inverse(game.handle), p.frame)));
		const isMoving = still[0].map((was, i) => still.some((now) => length(sub(now[i], was)) > 1e-3 || turned(now[i], was) > 0.05));
		weapon.parts.forEach((_, i) => isMoving[i] && moving.add(`${weapon.name}'s ${poses[0].parts[i].name}`));
		for (const game of poses) {
			const ours = stand(weapon, hold, (game.pitch * Math.PI) / 180, tune, weapon.isGun ? undefined : game.own);
			const pairs = [...Object.entries(game.body).map(([name, frame]) => [name, ours.body[name], frame]), ["the weapon", ours.handle, game.handle], ...game.parts.map((p, i) => [p.name, ours.parts[i], p.frame]).filter((_, i) => !isMoving[i] || (word === "as it is" && game === poses[0]))];
			for (const [name, mine, theirs] of pairs) {
				const studs = length(sub(mine, theirs)), degrees = turned(mine, theirs), what = `${weapon.name}, ${game.pitch} degrees, ${name}`;
				if (studs > most.studs[0]) most.studs = [studs, what];
				if (degrees > most.degrees[0]) most.degrees = [degrees, what];
				if (studs <= STUDS && degrees <= DEGREES) continue;
				if (bad++ < 40) console.log(`  ${word}: ${what}: ${studs.toFixed(4)} studs and ${degrees.toFixed(3)} degrees off`);
				process.exitCode = 1;
			}
		}
	}
}
for (const [word, { studs, degrees, weapons: n }] of Object.entries(worst))
	console.log(`Third person, ${word}: ${n} weapons against the game's code, aimed level, up and down. Farthest apart: ${studs[0].toFixed(6)} studs (${studs[1]}), ${degrees[0].toFixed(4)} degrees (${degrees[1]})`);
if (moving.size) console.log(`  (moving by the clock on the weapon, checked only as they were read: ${[...moving].join(", ")})`);
