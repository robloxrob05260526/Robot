export const clamp = (v: number, a: number, b: number) => (v < a ? a : v > b ? b : v);
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
/** 與影格率無關的指數平滑 */
export const damp = (a: number, b: number, k: number, dt: number) => lerp(a, b, 1 - Math.exp(-k * dt));
export const wrapPi = (a: number) => {
  a = (a + Math.PI) % (Math.PI * 2);
  return (a < 0 ? a + Math.PI * 2 : a) - Math.PI;
};
export const dampAngle = (a: number, b: number, k: number, dt: number) => a + wrapPi(b - a) * (1 - Math.exp(-k * dt));
export const turnTo = (a: number, b: number, max: number) => a + clamp(wrapPi(b - a), -max, max);
export const smooth = (a: number, b: number, v: number) => {
  const t = clamp((v - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};
export const rand = (a = 1, b?: number) => (b === undefined ? Math.random() * a : a + Math.random() * (b - a));
export const randInt = (a: number, b: number) => Math.floor(rand(a, b + 1));
export const pick = <T>(a: readonly T[]): T => a[Math.floor(Math.random() * a.length)]!;
export const sgnRand = () => (Math.random() < 0.5 ? -1 : 1);

/** 可重現的亂數（場景生成用） */
export function seeded(seed: number) {
  let s = seed >>> 0 || 1;
  const f = () => {
    s = (s + 0x6d2b79f5) | 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  return Object.assign(f, {
    range: (a: number, b: number) => a + f() * (b - a),
    int: (a: number, b: number) => Math.floor(a + f() * (b - a + 1)),
    pick: <T>(a: readonly T[]): T => a[Math.floor(f() * a.length)]!,
  });
}
export type Rng = ReturnType<typeof seeded>;
export const fmt = (n: number) => Math.round(n).toLocaleString('en-US');
