// The page in a headless Chrome with real clicks, for tests: page(folder, port, async ({ pick, click, drag, numbers, put, shot, ... }) => ...). `folder`/arms holds a COPY of saved.json and
// unsaved.json and a link to data; pictures go in `folder`. Never on the user's own files or port.
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";
const HERE = dirname(fileURLToPath(import.meta.url));
export async function page(S, P, work, url = `http://127.0.0.1:${P}/`) {
	mkdirSync(`${S}/chrome`, { recursive: true });
	const C = P + 1000;
	const server = spawn("python3", [`${HERE}/start.py`, "--serve", `${P}`], { env: { ...process.env, ARM_EDITOR_DATA: `${S}/arms`, ARM_EDITOR_PORT: `${P}` }, stdio: "ignore" });
	const chrome = spawn("/usr/sbin/google-chrome-stable", ["--headless=new", `--remote-debugging-port=${C}`, `--user-data-dir=${S}/chrome`, "--no-first-run", "--window-size=1600,900", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "about:blank"], { stdio: "ignore" });
	const wait = (ms) => new Promise((r) => setTimeout(r, ms));
	try {
		let tab;
		for (let i = 0; i < 60 && !tab; i++) { await wait(200); tab = await fetch(`http://127.0.0.1:${C}/json`).then((r) => r.json()).then((l) => l.find((t) => t.type === "page")).catch(() => null); }
		const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise((r) => (ws.onopen = r));
		let id = 0; const open = {}, errors = [];
		ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id) open[d.id](d.result ?? d.error); else if (d.method === "Runtime.exceptionThrown") errors.push(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text); };
		const send = (method, params = {}) => new Promise((r) => { open[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
		const run = async (expression) => { const a = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true }); return a.exceptionDetails ? `ERROR ${a.exceptionDetails.exception?.description}` : a.result?.value; };
		await send("Runtime.enable"); await send("Page.enable"); await send("Page.navigate", { url });
		for (let i = 0; i < 80 && !(await run(`document.querySelectorAll("#weapons button").length`)); i++) await wait(200);
		await wait(700);
		const at = (find) => run(`(() => { const e = ${find}; if (!e) return null; e.scrollIntoView({ block: "center" }); const b = e.getBoundingClientRect(); return b.width ? [b.x + b.width / 2, b.y + b.height / 2, !!e.disabled] : null; })()`);
		const mouse = (type, x, y) => send("Input.dispatchMouseEvent", { type, x, y, button: "left", buttons: type === "mouseReleased" ? 0 : 1, clickCount: 1 });
		const click = async (find) => { const p = await at(find); if (!p) return "not found"; await mouse("mousePressed", p[0], p[1]); await mouse("mouseReleased", p[0], p[1]); await wait(60); return p[2] ? "disabled" : "ok"; };
		const drag = async (find, dx, dy) => { const p = await at(find); if (!p) return "not found"; await mouse("mousePressed", p[0], p[1]); for (let i = 1; i <= 5; i++) await mouse("mouseMoved", p[0] + (dx * i) / 5, p[1] + (dy * i) / 5); await mouse("mouseReleased", p[0] + dx, p[1] + dy); await wait(80); return "ok"; };
		const $ = (i) => `document.getElementById(${JSON.stringify(i)})`, Q = (q) => `document.querySelector(${JSON.stringify(q)})`;
		// waits until the weapon is the one on show: its models load first
		const pick = async (name) => { const done = await click(`[...document.querySelectorAll("#weapons button")].find((b) => b.textContent.trim() === ${JSON.stringify(name)})`); for (let i = 0; i < 60 && (await run(`document.getElementById("name").textContent`)) !== name; i++) await wait(50); await wait(200); return done; };
		const numbers = () => run(`Object.fromEntries([...document.querySelectorAll("input[type=text]")].filter((i) => i.offsetParent).map((i) => [i.getAttribute("aria-label") ?? "", i.value]))`);
		const put = (label, v) => run(`(() => { const e = [...document.querySelectorAll("input[type=text]")].find((i) => i.offsetParent && i.getAttribute("aria-label") === ${JSON.stringify(label)}); e.value = ${v}; e.dispatchEvent(new Event("change", { bubbles: true })); })()`);
		const say = () => run(`document.getElementById("message").textContent + " | " + (document.getElementById("pasted").hidden ? "" : document.getElementById("pasted").textContent)`);
		const shot = async (n) => { await wait(150); const a = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${S}/${n}.png`, Buffer.from(a.data, "base64")); };
		const diff = (was, now) => Object.keys(now).filter((k) => now[k] !== was[k]).map((k) => `${k} ${was[k]}>${now[k]}`).join(", ") || "nothing";
		await work({ click, drag, pick, numbers, put, say, shot, diff, run, wait, $, Q, send });
		if (errors.length) console.log("errors", errors);
	} finally { chrome.kill(); server.kill(); }
}
