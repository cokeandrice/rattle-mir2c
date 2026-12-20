import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';

const wasmPath = process.argv[2]
  ? path.resolve(process.argv[2])
  : path.resolve('build/wasm32/track_core.wasm');

const bytes = await fs.readFile(wasmPath);
const { instance } = await WebAssembly.instantiate(bytes, {});
const ex = instance.exports;

const trackPtr = ex.wasm_get_track_buf();
const outPtr = ex.wasm_get_out_buf();
const trackView = new BigInt64Array(ex.memory.buffer, trackPtr, 4);
// Straight eastbound segment at 10.000000 N
trackView[0] = 10000000n;
trackView[1] = 20000000n;
trackView[2] = 10000000n;
trackView[3] = 20010000n;

// 1. Kalman jitter damping
ex.wasm_kalman_step(10000000n, 20000000n, 0n, 0n, 9000n, 0, 0, 10000100n, 20000100n, 1000n, 350n, 120n);
const out = new BigInt64Array(ex.memory.buffer, outPtr, 7);
assert.equal(out[0], 10000035n);
assert.equal(out[1], 20000035n);
assert.equal(out[2], 12n);

const snapIn = 250n * 250n;
const snapOut = 420n * 420n;

// 2. Snap-in at 20 m north
ex.wasm_track_step(10000000n, 20005000n, 0n, 0n, 9000n, 0, 0, 10000200n, 20005000n, 9000n, 600n, 1000n, 1000n, 0n, 2, snapIn, snapOut, 135n, 9000n);
assert.equal(out[5], 1n, 'Expected snap-in at 20m');
assert.equal(out[0], 10000000n);

// 3. Hysteresis hold at 32 m north
ex.wasm_track_step(out[0], out[1], out[2], out[3], out[4], 1, Number(out[6]), 10000320n, 20005000n, 9000n, 600n, 1000n, 1000n, 0n, 2, snapIn, snapOut, 135n, 9000n);
assert.equal(out[5], 1n, 'Expected hysteresis hold at 32m');

// 4. Release at 48 m north
ex.wasm_track_step(out[0], out[1], out[2], out[3], out[4], 1, Number(out[6]), 10000480n, 20005000n, 9000n, 600n, 1000n, 1000n, 0n, 2, snapIn, snapOut, 135n, 9000n);
assert.equal(out[5], 0n, 'Expected release at 48m');

// 5. Low-speed heading lock (< 135 cm/s freezes heading at 90.00 deg even on 270 deg jump)
ex.wasm_track_step(10000000n, 20005000n, 0n, 0n, 9000n, 1, 0, 10000050n, 20005000n, 27000n, 40n, 1000n, 1000n, 0n, 2, snapIn, snapOut, 135n, 9000n);
assert.equal(out[4], 9000n, 'Expected low-speed heading lock');

// 6. Antipodal clamp safety
ex.wasm_kalman_step(90000000n, 180000000n, 10000n, 10000n, 35999n, 0, 0, -90000000n, -180000000n, 5000n, 1000n, 500n);
assert.ok(out[0] >= -90000000n && out[0] <= 90000000n);
assert.ok(out[1] >= -180000000n && out[1] <= 180000000n);

console.log(`track_core WASM tests passed (${bytes.length} bytes)`);
