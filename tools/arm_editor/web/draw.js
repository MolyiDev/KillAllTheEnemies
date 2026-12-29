// What both views draw with: a weapon's meshes, and where a place is on the screen and back.
import * as THREE from "three";

export const matrix = (mesh, f, size) => mesh.matrix.set(f[3] * size[0], f[4] * size[1], f[5] * size[2], f[0], f[6] * size[0], f[7] * size[1], f[8] * size[2], f[1], f[9] * size[0], f[10] * size[1], f[11] * size[2], f[2], 0, 0, 0, 1);

const meshes = {}, textures = {};
const loadMesh = (name) => (meshes[name] ??= fetch(`data/meshes/${name}.bin`).then((r) => r.arrayBuffer()).then((bytes) => new Float32Array(bytes)));
const loadTexture = (name) => (textures[name] ??= new THREE.TextureLoader().loadAsync(`data/textures/${name}.png`).then((t) => {
	t.magFilter = t.minFilter = THREE.NearestFilter;
	t.generateMipmaps = t.flipY = false;
	t.colorSpace = THREE.SRGBColorSpace;
	return t;
}));

// A weapon's meshes' corners and its maps, part by part
export const loadWeapon = async (weapon) => ({
	data: await Promise.all(weapon.parts.map((p) => (p.mesh ? loadMesh(p.mesh) : null))),
	maps: await Promise.all(weapon.parts.map((p) => (p.texture ? loadTexture(p.texture) : null))),
});
// One mesh a part, a box a stud across for `matrix` to size
export const partMeshes = (weapon, { data, maps }) => weapon.parts.map((part, index) => {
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
	return mesh;
});
export const showClear = (mesh, clear) => {
	mesh.visible = clear < 0.9;
	mesh.material.transparent = clear > 0;
	mesh.material.opacity = 1 - clear;
	mesh.material.depthWrite = clear === 0;
};
export const cornersInto = (box, f, size, point) => { for (const x of [-0.5, 0.5]) for (const y of [-0.5, 0.5]) for (const z of [-0.5, 0.5]) box.expandByPoint(new THREE.Vector3(...point(f, [x * size[0], y * size[1], z * size[2]]))); };

// ---- views: { camera, w, h, isFirst } ----
export const pixels = (view, p) => {
	const v = new THREE.Vector3(...p).applyMatrix4(view.camera.matrixWorldInverse);
	const isBehind = v.z > -0.02;
	v.applyMatrix4(view.camera.projectionMatrix);
	return { x: ((v.x + 1) / 2) * view.w, y: ((1 - v.y) / 2) * view.h, isBehind };
};
// The place under the pixel, as deep in the view as `p`
export const under = (view, p, x, y) => {
	const ray = new THREE.Vector3((x / view.w) * 2 - 1, 1 - (y / view.h) * 2, 0.5).unproject(view.camera).sub(view.camera.position);
	const ahead = new THREE.Vector3();
	view.camera.getWorldDirection(ahead);
	const deep = new THREE.Vector3(...p).sub(view.camera.position).dot(ahead);
	return ray.multiplyScalar(deep / ray.dot(ahead)).add(view.camera.position).toArray();
};
export const isInside = (view, s, room) => !s.isBehind && s.x > room && s.y > room && s.x < view.w - room && s.y < view.h - room;

// Each point's name beside it, in the first place where it lies on no other point, name or button and is whole
export function label(view, spots, others) {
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

// Draws `scene` as the view sees it, in the view's place on the one canvas
export function render(renderer, scene, view, sky) {
	view.camera.aspect = view.w / view.h;
	view.camera.updateProjectionMatrix();
	view.camera.updateMatrixWorld();
	const box = renderer.domElement.getBoundingClientRect(), r = view.el.getBoundingClientRect();
	const x = r.left - box.left + 1, y = box.bottom - r.bottom + 1;
	renderer.setViewport(x, y, view.w, view.h);
	renderer.setScissor(x, y, view.w, view.h);
	renderer.setClearColor(sky);
	renderer.render(scene, view.camera);
}
