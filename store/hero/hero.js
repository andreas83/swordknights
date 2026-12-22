// The store's hero picture: the duel, in three dimensions.
//
// It is a poster of the game and not a different game: the figures are the
// duel's stick figures in the colours of its two seats, the tones are City
// Night's ramp read from the theme's own file, and the title is set in the
// game's typeface, one voxel to a pixel (render.mjs hands both in). There is no
// blood, though the game has plenty: a store graphic is shown to everybody.
//
// Everything random comes from one seed, so the picture is the same each time.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';

const { ramp, title } = await (await fetch('./data.json')).json();
const C = Object.fromEntries(Object.entries(ramp).map(([k, v]) => [k, new THREE.Color('#' + v)]));

let seed = 0xa17e5;
function rand() {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const span = (a, b) => a + (b - a) * rand();
const mix = (a, b, t) => a.clone().lerp(b, t);
const V = (x, y, z = 0) => new THREE.Vector3(x, y, z);

const W = innerWidth, H = innerHeight;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setSize(W, H);
renderer.shadowMap.enabled = true;
document.body.append(renderer.domElement);
const scene = new THREE.Scene();
scene.background = C.shadow_pit.clone();
const camera = new THREE.PerspectiveCamera(33, W / H, 0.1, 300);
camera.position.set(0, 1.25, 9.4);
camera.lookAt(0, 1.98, 0);

// --- the sky ---------------------------------------------------------------
const flat = (color, opacity = 1) => new THREE.MeshBasicMaterial({
  color, transparent: opacity < 1, opacity, depthWrite: opacity === 1, fog: false });

function disc(r, x, y, z, mat) {
  const m = new THREE.Mesh(new THREE.CircleGeometry(r, 96), mat);
  m.position.set(x, y, z);
  scene.add(m);
  return m;
}
// Bands, as the game's sky has them, brightening to the horizon.
[[60, C.shadow_deep], [22, C.shadow], [9, C.shadow_warm]].forEach(([top, tone], i) => {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(260, 80), flat(tone, 0.55));
  m.position.set(0, top - 40, -90 + i);
  scene.add(m);
});
const MOON = V(1.2, 9.6, -62);
disc(26, MOON.x, MOON.y, -64.0, flat(C.light, 0.06));
disc(18.5, MOON.x, MOON.y, -63.5, flat(C.light, 0.10));
disc(11.2, MOON.x, MOON.y, -63.0, flat(C.light));
disc(9.6, MOON.x - 0.7, MOON.y + 0.7, -62.5, flat(mix(C.light, C.light_soft, 0.6)));

// --- the city --------------------------------------------------------------
function facade(w, h, tone, lit) {
  const px = 4, cols = Math.max(2, Math.round(w * 1.5)), rows = Math.max(4, Math.round(h * 1.1));
  const c = document.createElement('canvas');
  c.width = cols * px; c.height = rows * px;
  const g = c.getContext('2d');
  g.fillStyle = '#' + tone.getHexString(); g.fillRect(0, 0, c.width, c.height);
  for (let y = 1; y < rows; y++) for (let x = 0; x < cols; x++) {
    if (rand() > lit) continue;
    g.fillStyle = '#' + (rand() < 0.75 ? C.light_soft : C.light).getHexString();
    g.fillRect(x * px + 1, y * px + 1, 2, 2);
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.magFilter = THREE.NearestFilter;
  t.anisotropy = 8;
  return new THREE.MeshBasicMaterial({ map: t });
}
function tower(x, z, w, top, tone, edge, lit) {
  const base = -30, h = top - base;
  const side = new THREE.MeshBasicMaterial({ color: edge });
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, w),
    [side, side, side, side, facade(w, h, tone, lit), side]);
  m.position.set(x, base + h / 2, z);
  scene.add(m);
  const kind = rand();
  const add = (geo, dx, dy, mat = side) => {
    const o = new THREE.Mesh(geo, mat); o.position.set(x + dx, top + dy, z); scene.add(o);
  };
  if (kind < 0.35) {                        // setbacks and a spire
    add(new THREE.BoxGeometry(w * 0.66, w * 0.5, w * 0.66), 0, w * 0.25);
    add(new THREE.BoxGeometry(w * 0.34, w * 0.5, w * 0.34), 0, w * 0.7);
    add(new THREE.BoxGeometry(w * 0.05, w * 1.2, w * 0.05), 0, w * 1.4);
  } else if (kind < 0.65) {                 // a water tank
    const r = Math.min(1.1, w * 0.2);
    add(new THREE.CylinderGeometry(r, r, r * 1.8, 14), w * 0.2, r * 1.7);
    add(new THREE.ConeGeometry(r * 1.15, r * 0.8, 14), w * 0.2, r * 3.0);
    for (const s of [-1, 1]) add(new THREE.BoxGeometry(r * 0.18, r, r * 0.18), w * 0.2 + s * r * 0.7, r * 0.4);
  } else add(new THREE.BoxGeometry(0.12, w * 0.8, 0.12), -w * 0.25, w * 0.4);
}
[ // z, tone, edge, lowest and highest roof, share of windows lit
  [-54, mix(C.shadow, C.shadow_warm, 0.45), C.shadow_warm, 4, 16, 0.10],
  [-38, mix(C.shadow_deep, C.shadow, 0.6), C.shadow, 2, 11, 0.20],
  [-24, C.shadow_deep, C.shadow, 0, 6.4, 0.30],
].forEach(([z, tone, edge, lo, hi, lit]) => {
  const half = (9.4 - z) * Math.tan(THREE.MathUtils.degToRad(16)) * (W / H) + 4;
  for (let x = -half; x < half;) {
    const w = span(3, 6.5) * (-z / 34);
    // Lower in the middle: the moon and the blades have it to themselves.
    const open = THREE.MathUtils.smoothstep(Math.abs(x + w / 2) / half, 0.05, 0.62);
    tower(x + w / 2, z + span(-2, 2), w, lo + (hi - lo) * open * span(0.55, 1) - (1 - open) * 1.5,
      tone, edge, lit);
    x += w * span(1.0, 1.12);
  }
});

// --- the roof they fight on --------------------------------------------------
const world = new THREE.Group();            // what the wet roof mirrors
scene.add(world);
const roof = new THREE.Mesh(new THREE.PlaneGeometry(40, 9.6), new THREE.MeshStandardMaterial({
  color: C.shadow_deep, roughness: 0.55, transparent: true, opacity: 0.72 }));
roof.rotation.x = -Math.PI / 2; roof.position.set(0, 0, -3.2); roof.receiveShadow = true;
scene.add(roof);
const under = new THREE.Mesh(new THREE.PlaneGeometry(40, 9.6), flat(C.ink));
under.rotation.x = -Math.PI / 2; under.position.set(0, -4, -3.2); scene.add(under);
const FRONT = 1.6;
const box = (w, h, d, x, y, z, mat, to = scene) => {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
  m.position.set(x, y, z); to.add(m); return m;
};
box(40, 0.075, 0.12, 0, 0, FRONT, flat(C.light));
box(40, 0.05, 0.12, 0, -0.06, FRONT, flat(C.light_warm));
box(40, 6, 0.1, 0, -3.08, FRONT - 0.02, flat(C.shadow_deep));
for (let row = 0; row < 7; row++) {
  const y = -0.12 - row * 0.2;
  box(40, 0.018, 0.12, 0, y, FRONT, flat(row ? C.shadow : C.mid));
  for (let x = -9 + (row % 2) * 0.3; x < 9; x += 0.6) box(0.018, 0.18, 0.12, x, y - 0.1, FRONT, flat(C.ink));
}
// The far parapet, with the city's glow along its cap, and what stands on it.
box(40, 0.5, 0.3, 0, 0.25, -7.6, flat(C.shadow_pit), world);
box(40, 0.05, 0.34, 0, 0.52, -7.6, flat(C.light_warm), world);
const dark = flat(C.shadow_pit), rimmed = flat(C.shadow);
function tank(x, z, s) {
  const g = new THREE.Group();
  const put = (geo, y, dx, mat) => { const m = new THREE.Mesh(geo, mat); m.position.set(dx, y, 0); g.add(m); };
  put(new THREE.CylinderGeometry(0.75, 0.75, 1.5, 24), 2.1, 0, dark);
  put(new THREE.ConeGeometry(0.88, 0.6, 24), 3.15, 0, rimmed);
  for (const y of [1.6, 2.1, 2.6]) put(new THREE.CylinderGeometry(0.77, 0.77, 0.045, 24), y, 0, rimmed);
  for (const dx of [-0.6, 0.6]) put(new THREE.BoxGeometry(0.09, 1.4, 0.09), 0.7, dx, dark);
  put(new THREE.BoxGeometry(1.5, 0.08, 0.5), 1.33, 0, rimmed);
  g.position.set(x, 0, z); g.scale.setScalar(s); world.add(g);
}
tank(-5.6, -5.4, 1.15);
box(1.5, 1.7, 1.2, 6.2, 0.85, -5.4, dark, world);
box(1.6, 0.08, 1.3, 6.2, 1.74, -5.4, rimmed, world);
box(0.5, 0.75, 0.05, 6.0, 0.95, -4.78, flat(C.light), world);
box(0.05, 2.6, 0.05, 6.7, 2.9, -5.4, rimmed, world);
for (const y of [3.5, 3.8, 4.05]) box(0.9 - (y - 3.5), 0.04, 0.04, 6.7, y, -5.4, rimmed, world);

// --- the duellists -------------------------------------------------------------
const steps = new THREE.DataTexture(new Uint8Array([70, 160, 255]), 3, 1, THREE.RedFormat);
steps.needsUpdate = true;
const toon = (color, glow = 0.12) => new THREE.MeshToonMaterial({
  color, gradientMap: steps, emissive: color, emissiveIntensity: glow });
const LINE = new THREE.MeshBasicMaterial({ color: C.ink, side: THREE.BackSide });
const UP = V(0, 1, 0);

function capsule(a, b, r, mat, to) {
  const d = b.clone().sub(a), len = d.length();
  for (const [grow, m] of [[0, mat], [0.045, LINE]]) {
    const o = new THREE.Mesh(new THREE.CapsuleGeometry(r + grow, len, 10, 20), m);
    o.position.copy(a).add(b).multiplyScalar(0.5);
    o.quaternion.setFromUnitVectors(UP, d.clone().normalize());
    o.castShadow = grow === 0;
    to.add(o);
  }
}
function ball(at, r, mat, to) {
  for (const [grow, m] of [[0, mat], [0.045, LINE]]) {
    const o = new THREE.Mesh(new THREE.SphereGeometry(r + grow, 32, 24), m);
    o.position.copy(at); o.castShadow = grow === 0; to.add(o);
  }
}
function sword(hand, tip, to) {
  const g = new THREE.Group(), d = tip.clone().sub(hand), len = d.length();
  const shape = (w) => new THREE.Shape([[-w, 0], [w, 0], [w, len - 0.22], [0, len], [-w, len - 0.22]]
    .map(([x, y]) => new THREE.Vector2(x, y)));
  const cut = (w, depth, mat, z) => {
    const m = new THREE.Mesh(new THREE.ExtrudeGeometry(shape(w), { depth, bevelEnabled: false }), mat);
    m.position.z = z; g.add(m);
  };
  cut(0.105, 0.02, flat(C.ink), -0.05);
  cut(0.06, 0.05, flat(mix(C.steel, C.steel_dark, 0.15)), -0.02);
  cut(0.02, 0.02, flat(C.paper), 0.025);
  box(0.36, 0.085, 0.12, 0, 0.02, 0, flat(C.light_warm), g);
  box(0.08, 0.24, 0.08, 0, -0.12, 0, flat(C.light_warm), g);
  g.position.copy(hand);
  g.quaternion.setFromUnitVectors(UP, d.normalize());
  to.add(g);
}
// A strip of cloth that narrows and flutters: speed, in a still picture.
function scarf(points, width, mat, to) {
  const curve = new THREE.CatmullRomCurve3(points), n = 48, pos = [], idx = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n, p = curve.getPoint(t), tan = curve.getTangent(t);
    const side = V(-tan.y, tan.x, 0.5 * Math.sin(t * 9)).normalize().multiplyScalar(width * (1 - t * 0.55) / 2);
    pos.push(...p.clone().add(side).toArray(), ...p.clone().sub(side).toArray());
    if (i < n) idx.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setIndex(idx); g.computeVertexNormals();
  mat.side = THREE.DoubleSide;
  to.add(new THREE.Mesh(g, mat));
}
function duellist(p, tones, way) {
  const g = new THREE.Group(), near = toon(tones[0]), far = toon(tones[1], 0.08), z = 0.17;
  const at = ([x, y], dz) => V(x, y, dz);
  const limb = (pts, r, mat, dz) => {
    for (let i = 0; i + 1 < pts.length; i++) capsule(at(pts[i], dz), at(pts[i + 1], dz), r, mat, g);
  };
  limb(p.farLeg, 0.095, far, -z); limb(p.farArm, 0.075, far, -z);
  scarf(p.scarf.map((q, i) => V(q[0], q[1], -0.05 - i * 0.04)), 0.26, toon(tones[2], 0.25), g);
  limb([p.hip, p.chest], 0.13, near, 0);
  capsule(at(p.chest, 0), at(p.head, 0), 0.07, near, g);
  ball(at(p.head, 0), 0.25, near, g);
  const eye = new THREE.Mesh(new THREE.SphereGeometry(0.06, 16, 12), flat(C.ink));
  eye.position.set(p.head[0] + way * 0.13, p.head[1] + 0.02, 0.215); g.add(eye);
  limb(p.nearLeg, 0.1, near, z); limb(p.nearArm, 0.08, near, z);
  sword(at(p.nearArm.at(-1), z), at(p.tip, 0.05), g);
  world.add(g);
}
// Crimson has the ground: a deep lunge, the blade coming up from below.
duellist({
  hip: [-1.62, 0.98], chest: [-1.24, 1.55], head: [-1.0, 2.02],
  nearLeg: [[-1.62, 0.98], [-0.94, 0.80], [-0.86, 0.10], [-0.62, 0.09]],
  farLeg: [[-1.62, 0.98], [-2.16, 0.62], [-2.78, 0.12], [-2.62, 0.09]],
  nearArm: [[-1.24, 1.55], [-0.92, 1.38], [-0.56, 1.66]],
  farArm: [[-1.24, 1.55], [-1.72, 1.66], [-2.08, 1.98]],
  tip: [0.46, 2.86],
  scarf: [[-1.16, 1.76], [-1.6, 1.98], [-2.15, 1.72], [-2.7, 2.06], [-3.3, 1.86]],
}, [C.cloth, C.cloth_dark, C.light], 1);
// Sea-green has the air: off a leap, the blade coming down.
duellist({
  hip: [1.86, 1.52], chest: [1.42, 2.08], head: [1.18, 2.56],
  nearLeg: [[1.86, 1.52], [1.30, 1.20], [1.52, 0.62], [1.32, 0.54]],
  farLeg: [[1.86, 1.52], [2.44, 1.36], [3.02, 1.60], [3.10, 1.42]],
  nearArm: [[1.42, 2.08], [0.96, 1.92], [0.60, 2.28]],
  farArm: [[1.42, 2.08], [1.86, 2.34], [2.20, 2.18]],
  tip: [-0.72, 1.98],
  scarf: [[1.34, 2.3], [1.8, 2.66], [2.3, 2.52], [2.85, 2.92], [3.5, 2.78]],
}, [C.water_deep, C.water_shade, C.paper], -1);

// --- where the blades meet ------------------------------------------------------
const HIT = V(-0.10, 2.13, 0.24);
const glow = (color, o) => new THREE.MeshBasicMaterial({ color, transparent: true, opacity: o,
  blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });
const burst = new THREE.Shape();
for (let i = 0; i < 24; i++) {
  const a = (i / 24) * Math.PI * 2, r = i % 2 ? 0.045 : [0.44, 0.15, 0.25][(i / 2) % 3];
  burst[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r, Math.sin(a) * r);
}
const star = new THREE.Mesh(new THREE.ShapeGeometry(burst), glow(C.paper.clone().multiplyScalar(2.2), 1));
star.position.copy(HIT); star.rotation.z = 0.2; scene.add(star);
for (let i = 0; i < 90; i++) {              // sparks: square, as the game's are
  const a = span(0, Math.PI * 2), r = 0.25 + Math.pow(rand(), 1.7) * 1.5, s = span(0.016, 0.05);
  const m = new THREE.Mesh(new THREE.BoxGeometry(s * span(1, 4), s, s),
    glow([C.light, C.light_soft, C.paper][i % 3].clone().multiplyScalar(1.8), span(0.6, 1)));
  m.position.set(HIT.x + Math.cos(a) * r, HIT.y + Math.sin(a) * r * 0.8 - r * r * 0.12, HIT.z + span(-0.4, 0.5));
  m.rotation.z = a; world.add(m);
}

// --- the title, a voxel to a pixel -------------------------------------------------
const PX = 0.0555, tx = -title.width * PX / 2, ty = 4.33;
const face = new THREE.InstancedMesh(new THREE.BoxGeometry(PX, PX, 0.06), flat(C.paper), title.pixels.length);
const depth = new THREE.InstancedMesh(new THREE.BoxGeometry(PX * 1.5, PX * 1.5, 0.3), flat(C.cloth_dark), title.pixels.length);
const M = new THREE.Matrix4();
title.pixels.forEach(([x, y], i) => {
  const px = tx + (x + 0.5) * PX, py = ty - (y + 0.5) * PX;
  face.setMatrixAt(i, M.makeTranslation(px, py, 0.7));
  depth.setMatrixAt(i, M.makeTranslation(px + PX * 0.6, py - PX * 0.7, 0.5));
});
scene.add(depth, face);

// --- rain, and light -----------------------------------------------------------------
for (let i = 0; i < 260; i++) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(0.008, span(0.2, 0.55)), glow(C.steel, span(0.08, 0.28)));
  m.position.set(span(-7, 7), span(-0.6, 5), span(-6, 3)); m.rotation.z = -0.16; scene.add(m);
}
scene.add(new THREE.HemisphereLight(C.steel, C.shadow, 0.9));
const key = new THREE.DirectionalLight(C.paper, 1.7);
key.position.set(-4, 6, 6); key.castShadow = true;
key.shadow.mapSize.set(2048, 2048); key.shadow.radius = 2;
Object.assign(key.shadow.camera, { left: -6, right: 6, top: 6, bottom: -3 });
scene.add(key);
const back = new THREE.DirectionalLight(C.light, 1.6); back.position.set(2, 5, -9); scene.add(back);
const clash = new THREE.PointLight(C.light, 5, 6); clash.position.set(HIT.x, HIT.y, 0.9); scene.add(clash);

const mirror = world.clone();
mirror.scale.y = -1;
scene.add(mirror);

const composer = new EffectComposer(renderer,
  new THREE.WebGLRenderTarget(W, H, { type: THREE.HalfFloatType, samples: 4 }));
composer.addPass(new RenderPass(scene, camera));
composer.addPass(new UnrealBloomPass(new THREE.Vector2(W, H), 0.42, 0.45, 1.0));
composer.addPass(new OutputPass());
composer.render();
window.ready = true;
