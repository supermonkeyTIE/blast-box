// Synthesizes every sound effect into assets/audio/*.wav (22 kHz, 16-bit mono).
// Run: node tools/audio/build_sfx.js
const fs = require('fs'), path = require('path');
const RATE = 22050, OUT = path.join(__dirname, '..', '..', 'assets', 'audio');
let seed = 1;
const rand = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x3fffffff - 1; };
const TAU = Math.PI * 2, clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const shapes = {
  sine: p => Math.sin(p * TAU), tri: p => 1 - 4 * Math.abs((p % 1) - 0.5),
  square: p => (p % 1 < 0.5 ? 0.7 : -0.7), saw: p => 2 * (p % 1) - 1,
};
const slide = (a, b, t) => a * Math.pow(b / a, clamp(t, 0, 1));

function make(name, seconds, voices, gain = 0.8) {
  seed = 7;
  const n = Math.round(seconds * RATE), buf = new Float64Array(n);
  for (const v of voices) {
    const { at = 0, len = seconds - at, shape = 'sine', from = 440, to = from, attack = 0.004,
      decay = 3, vol = 1, noise = false, cut = [8000, 8000], high = 0, vibrato = [0, 0] } = v;
    let phase = 0, low = 0, lowLow = 0;
    for (let i = 0; i < len * RATE && i + at * RATE < n; i++) {
      const t = i / RATE, k = t / len;
      let s;
      if (noise) {
        const a = 1 - Math.exp(-TAU * slide(cut[0], cut[1], k) / RATE);
        low += a * (rand() - low);
        lowLow += (1 - Math.exp(-TAU * Math.max(high, 1) / RATE)) * (low - lowLow);
        s = (high ? low - lowLow : low) * 1.6;
      } else {
        phase += slide(from, to, k) * (1 + vibrato[1] * Math.sin(TAU * vibrato[0] * t)) / RATE;
        s = shapes[shape](phase);
      }
      buf[Math.floor(at * RATE) + i] += s * vol * Math.min(t / attack, 1) * Math.exp(-decay * k) * Math.min((1 - k) * 12, 1);
    }
  }
  for (let i = 0; i < n; i++) buf[i] = Math.tanh(buf[i] * 1.2);
  writeWav(name, buf, gain);
}

function writeWav(name, buf, gain) {
  const n = buf.length;
  let peak = 0;
  for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(buf[i]));
  const wav = Buffer.alloc(44 + n * 2);
  wav.write('RIFF', 0); wav.writeUInt32LE(36 + n * 2, 4); wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(RATE, 24); wav.writeUInt32LE(RATE * 2, 28); wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34);
  wav.write('data', 36); wav.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) wav.writeInt16LE(Math.round(buf[i] / peak * gain * 32767), 44 + i * 2);
  fs.writeFileSync(path.join(OUT, name + '.wav'), wav);
}

fs.mkdirSync(OUT, { recursive: true });
const boom = (from, vol = 1) => ({ from, to: 38, len: 0.26, decay: 4, vol });
make('blast_foundry', 0.38, [boom(190), { noise: true, cut: [6500, 300], decay: 5, vol: 0.9 }]);
make('blast_confetti', 0.4, [boom(300, 0.6), { noise: true, len: 0.07, cut: [9000, 3000], decay: 3 },
  ...[0, 1, 2, 3].map(i => ({ at: 0.06 + i * 0.055, len: 0.16, shape: 'tri', from: [1047, 1319, 1568, 2093][i], vol: 0.3 }))]);
make('blast_plasma', 0.42, [boom(150, 0.7), { shape: 'saw', from: 1500, to: 110, decay: 3, vol: 0.45, vibrato: [38, 0.12] },
  { shape: 'sine', from: 2400, to: 300, decay: 4, vol: 0.4 }]);
make('blast_popcorn', 0.4, [boom(240, 0.6),
  ...[0, 0.05, 0.085, 0.14, 0.18, 0.25].map((at, i) => ({ at, len: 0.06, from: 900 + (i * 377) % 700, to: 220, decay: 4, vol: 0.8 })),
  ...[0, 0.05, 0.14, 0.25].map(at => ({ at, len: 0.03, noise: true, cut: [9000, 4000], vol: 0.7 }))]);
make('blast_slime', 0.42, [boom(130), { from: 260, to: 700, len: 0.16, decay: 2, vol: 0.6, vibrato: [24, 0.3] },
  { at: 0.13, from: 520, to: 120, decay: 3, vol: 0.55, vibrato: [18, 0.35] }, { noise: true, cut: [1800, 300], decay: 4, vol: 0.7 }]);
make('blast_bubble', 0.42, [boom(210, 0.7), ...[0, 0.05, 0.1, 0.16, 0.21, 0.28].map((at, i) => ({ at, len: 0.09, from: 340 + (i * 211) % 420, to: 1150 + (i * 173) % 500, decay: 3, vol: 0.5 })), { noise: true, cut: [1500, 300], decay: 6, vol: 0.5 }]);
make('blast_lightning', 0.46, [boom(120, 0.8), { noise: true, high: 1200, len: 0.09, cut: [10000, 6000], decay: 2, vol: 1.1 },
  ...[0.07, 0.12, 0.2, 0.27].map(at => ({ at, len: 0.045, noise: true, high: 2200, cut: [10000, 7000], decay: 3, vol: 0.8 })), { shape: 'saw', from: 900, to: 70, decay: 4, vol: 0.4, vibrato: [61, 0.4] }]);
make('blast_star', 0.5, [boom(260, 0.6), { noise: true, len: 0.08, cut: [9000, 2500], decay: 4, vol: 0.6 },
  ...[1319, 1760, 2217, 2637, 3520].map((f, i) => ({ at: 0.03 + i * 0.045, len: 0.24, from: f, decay: 4, vol: 0.28 }))]);
make('bubbles', 0.5, [0, 0.07, 0.13, 0.22, 0.29, 0.38].map((at, i) => ({ at, len: 0.1, from: 260 + (i * 149) % 300, to: 760 + (i * 233) % 520, attack: 0.012, decay: 2.5, vol: 0.6 })), 0.45);
make('gust', 1.5, [{ noise: true, high: 260, cut: [500, 2600], attack: 0.7, decay: 1.2 }, { noise: true, high: 900, cut: [3200, 1500], attack: 0.9, decay: 1, vol: 0.4 }], 0.6);
make('thunder', 1.4, [{ noise: true, cut: [1400, 90], attack: 0.01, decay: 3.2, vol: 1.3 }, { at: 0.16, noise: true, cut: [500, 70], attack: 0.08, decay: 2.6, vol: 1.2 }, { from: 70, to: 32, decay: 3, vol: 0.6 }], 0.75);
make('slow_in', 0.4, [{ noise: true, cut: [3500, 250], attack: 0.05, decay: 2.5, vol: 0.8 }, { from: 520, to: 130, attack: 0.03, decay: 2.5, vol: 0.5 }], 0.5);
make('slow_out', 0.26, [{ noise: true, cut: [300, 4000], attack: 0.08, decay: 1.5, vol: 0.8 }, { from: 150, to: 540, attack: 0.05, decay: 2, vol: 0.45 }], 0.45);
make('bumper', 0.38, [{ from: 210, to: 620, len: 0.14, decay: 1.5 }, { at: 0.06, from: 640, to: 560, shape: 'tri', decay: 4, vol: 0.6, vibrato: [22, 0.07] }], 0.75);
make('crate', 0.34, [{ noise: true, cut: [4200, 500], decay: 6 }, { from: 320, to: 80, shape: 'tri', len: 0.12, vol: 0.9 },
  ...[0.05, 0.09, 0.15].map((at, i) => ({ at, len: 0.05, from: 700 - i * 130, to: 260, shape: 'square', decay: 5, vol: 0.35 }))]);
make('fan', 0.36, [{ shape: 'saw', from: 170, to: 60, decay: 3, vol: 0.7 }, { noise: true, high: 900, cut: [9000, 2500], decay: 7, vol: 0.9 },
  { from: 1240, to: 1180, shape: 'square', len: 0.2, decay: 5, vol: 0.22 }]);
make('coin', 0.24, [{ from: 1175, len: 0.07, shape: 'tri', decay: 1, vol: 0.7 }, { at: 0.05, from: 1760, shape: 'tri', decay: 5, vol: 0.8 }], 0.5);
make('reload', 0.13, [{ noise: true, high: 1500, len: 0.03, decay: 4 }, { at: 0.055, noise: true, high: 900, len: 0.05, decay: 5 },
  { at: 0.055, from: 480, to: 300, shape: 'square', len: 0.05, decay: 4, vol: 0.5 }], 0.4);
make('dry', 0.1, [{ from: 240, to: 170, shape: 'square', len: 0.08, decay: 4 }], 0.3);
make('land', 0.14, [{ from: 150, to: 55, decay: 4 }, { noise: true, cut: [1200, 200], len: 0.07, vol: 0.6 }], 0.5);
make('click', 0.07, [{ from: 720, to: 520, shape: 'tri', decay: 4 }], 0.4);
make('denied', 0.22, [{ from: 196, shape: 'square', len: 0.09 }, { at: 0.1, from: 147, shape: 'square', len: 0.11 }], 0.35);
make('purchase', 0.62, [523, 659, 784, 1047].map((f, i) => ({ at: i * 0.075, from: f, shape: 'tri', len: 0.62 - i * 0.075, decay: 5, vol: 0.6 })), 0.65);
make('record', 0.8, [659, 784, 1047, 1319, 1568].map((f, i) => ({ at: i * 0.09, from: f, shape: 'tri', len: 0.8 - i * 0.09, decay: 4, vol: 0.5 })), 0.6);
make('sizzle', 0.95, [{ noise: true, high: 1800, cut: [9000, 3500], attack: 0.03, decay: 3 }, { from: 330, to: 45, shape: 'saw', len: 0.6, decay: 3, vol: 0.5 }], 0.7);
make('thruster', 0.95, [{ noise: true, cut: [900, 5000], attack: 0.05, decay: 1.4 }, { from: 90, to: 420, shape: 'saw', attack: 0.05, decay: 1.2, vol: 0.45 }], 0.75);
make('pw_rocket', 0.7, [boom(160), { noise: true, cut: [700, 7000], attack: 0.03, decay: 2.2 }, { from: 180, to: 1400, shape: 'saw', len: 0.5, decay: 1.5, vol: 0.5 }], 0.8);
make('pw_shield', 0.55, [392, 587, 784].map((f, i) => ({ at: i * 0.05, from: f, to: f * 1.5, shape: 'sine', len: 0.4, decay: 3, vol: 0.55, vibrato: [14, 0.03] })), 0.7);
make('pw_frenzy', 0.5, [0, 0.06, 0.12, 0.18, 0.24].map((at, i) => ({ at, len: 0.09, from: 440 * Math.pow(1.19, i), shape: 'square', decay: 3, vol: 0.45 })).concat([{ noise: true, high: 1500, len: 0.3, decay: 4, vol: 0.5 }]), 0.65);
make('pw_surge', 0.6, [988, 1319, 1568, 1976, 2637].map((f, i) => ({ at: i * 0.05, from: f, shape: 'tri', len: 0.3, decay: 4, vol: 0.5 })), 0.65);
make('pw_end', 0.25, [{ from: 620, to: 260, shape: 'tri', decay: 3 }], 0.4);
make('shield_pop', 0.42, [boom(240), { noise: true, high: 1800, len: 0.12, cut: [10000, 5000], decay: 4 }, { from: 1300, to: 240, len: 0.3, decay: 3, vol: 0.6, vibrato: [30, 0.1] }], 0.75);
make('ice_smash', 0.5, [{ noise: true, high: 2600, len: 0.1, cut: [10000, 8000], decay: 3 },
  ...[0, 0.04, 0.07, 0.12, 0.17, 0.25].map((at, i) => ({ at, len: 0.18, from: 2100 + (i * 619) % 1900, decay: 6, vol: 0.4 }))], 0.65);
make('updraft', 0.9, [{ noise: true, high: 500, cut: [900, 5200], attack: 0.25, decay: 1.6 }, { from: 220, to: 520, attack: 0.3, decay: 2, vol: 0.2 }], 0.45);
// Seamless ambience: render past the end, then crossfade the overhang into the start.
function makeLoop(name, seconds, sample) {
  seed = 3;
  const n = Math.round(seconds * RATE), fade = Math.round(0.5 * RATE), raw = new Float64Array(n + fade);
  for (let i = 0; i < raw.length; i++) raw[i] = sample(i / RATE);
  for (let i = 0; i < fade; i++) { const k = i / fade; raw[i] = raw[i] * Math.sqrt(k) + raw[n + i] * Math.sqrt(1 - k); }
  writeWav(name, raw.subarray(0, n), 0.7);
}
const lowpass = () => { let v = 0; return (x, hz) => (v += (1 - Math.exp(-TAU * hz / RATE)) * (x - v)); };
{ const a = lowpass(), b = lowpass(), c = lowpass();
  makeLoop('amb_sky', 4, t => { const s = a(rand(), 620 + 320 * Math.sin(TAU * t / 4)); return (s - b(s, 140)) * (0.75 + 0.25 * Math.sin(TAU * t / 2)) + c(rand(), 200) * 0.5; }); }
{ const a = lowpass(), b = lowpass();
  makeLoop('amb_deep', 4, t => b(a(rand(), 150), 220) * 3 + 0.1 * Math.sin(TAU * 55 * t) * (0.7 + 0.3 * Math.sin(TAU * t / 2))
    + [0.4, 1.3, 1.42, 2.6, 3.1].reduce((s, at, i) => { const k = (t - at) / 0.14; return k < 0 || k > 1 ? s : s + 0.09 * Math.sin(TAU * (300 + 60 * i + 500 * k) * (t - at)) * Math.sin(Math.PI * k); }, 0)); }
const files = fs.readdirSync(OUT).filter(f => f.endsWith('.wav'));
console.log(files.length, 'clips', files.reduce((a, f) => a + fs.statSync(path.join(OUT, f)).size, 0), 'bytes');
