/** 極簡 DOM 工具：文字一律走 textContent，不拼接 HTML */
type Child = Node | string | number | null | undefined | false | Child[];
type Props = { class?: string; style?: string; on?: (e: Event) => void; title?: string; type?: string; disabled?: boolean; aria?: string; [k: `data-${string}`]: string | number | undefined; html?: never };
export function h<K extends keyof HTMLElementTagNameMap>(tag: K, p: Props | null, ...c: Child[]): HTMLElementTagNameMap[K] {
  const e = document.createElement(tag); if (p) for (const [k, v] of Object.entries(p)) { if (v === undefined || v === false) continue; if (k === 'on') e.addEventListener('click', v as EventListener); else if (k === 'class') e.className = v as string; else if (k === 'aria') e.setAttribute('aria-label', v as string); else if (k === 'disabled') (e as unknown as HTMLButtonElement).disabled = true; else if (v !== null) e.setAttribute(k, String(v)); }
  const add = (x: Child) => { if (Array.isArray(x)) x.forEach(add); else if (x !== null && x !== undefined && x !== false) e.append(typeof x === 'number' ? String(x) : x); }; c.forEach(add); return e;
}
const NS = 'http://www.w3.org/2000/svg';
/** 實心圖示（24×24，奇偶填色） */
export const ICON: Record<string, string> = {
  skill: 'M14.500 1.500 4.500 13.500h6L8 22.500 19.500 9.800h-6.700zM3 3h5v2.200H5.200V8H3zM21 21h-5v-2.200h2.800V16H21z', ticket: 'M2.500 5h19v4.700a2.400 2.400 0 0 0 0 4.600V19h-19v-4.700a2.400 2.400 0 0 0 0-4.600zM14.500 7.500v2h2v-2zM14.500 11v2h2v-2zM14.500 14.500v2h2v-2z',
  dash: 'M2 4.500h5.500L14 12l-6.500 7.500H2L8.300 12zM11 4.500h4.500L22 12l-6.500 7.500H11l6.300-7.500z', jump: 'M12 2l8.500 9.500H16v4.700H8V11.500H3.500zM8 18h8v3.500H8z', od: 'M12.600 1.500c.6 4.200-6 6.700-6 12.900a5.600 5.600 0 0 0 11.200 0c0-2.600-1.200-4.200-2.300-5.500-.2 1.700-.9 2.700-1.900 3.200.6-4 .3-7.600-1-10.600z',
  aim: 'M11 1h2v4.100a7 7 0 0 1 5.900 5.900H23v2h-4.100a7 7 0 0 1-5.900 5.900V23h-2v-4.100A7 7 0 0 1 5.100 13H1v-2h4.100A7 7 0 0 1 11 5.100zM12 7.300a4.700 4.700 0 1 0 0 9.400a4.700 4.700 0 0 0 0-9.400zM12 10a2 2 0 1 1 0 4a2 2 0 0 1 0-4z', swap: 'M3 5.500h11V2l7 5.500-7 5.500V9.500H3zM21 14.500H10V11l-7 5.500L10 22v-3.500h11z', pause: 'M6 4h4v16H6zM14 4h4v16h-4z',
  wrench: 'M21.700 6.200 17.800 10l-3-.8-.8-3 3.800-3.900a6.200 6.200 0 0 0-8 7.800l-7.200 7.200a2.900 2.900 0 0 0 4.100 4.100l7.200-7.200a6.200 6.200 0 0 0 7.800-8z', shop: 'M3 3h18v5H3zM4.500 9.500h15V21h-15zM9 11.500V14h6v-2.500z', pilot: 'M12 2.500c5.500 0 9 4 9 9V18l-3 3.500h-4l-1-2h-2l-1 2H6L3 18v-6.500c0-5 3.500-9 9-9zM6 11v4l3 1.500h6l3-1.500v-4l-2-1.500H8z', brush: 'M4 3h13v6H4zM18.500 5H21v7h-8v2.500h1V22h-4v-7.500h1V10h8V7h-.5z', medal: 'M6 2h4l2 4 2-4h4l-3.500 6.600a7 7 0 1 1-5 0zM12 11l1.200 2.600 2.800.3-2.100 1.900.6 2.800-2.500-1.400-2.500 1.400.6-2.800L8 13.900l2.800-.3z',
  gear: 'M3 5h8v2H3zM16 5h5v2h-5zM12.300 3H15v6h-2.700zM3 11h3v2H3zM11 11h10v2H11zM7.300 9H10v6H7.300zM3 17h9v2H3zM17 17h4v2h-4zM13.300 15H16v6h-2.700z', full: 'M3 3h7v3H6v4H3zM14 3h7v7h-3V6h-4zM3 14h3v4h4v3H3zM18 14h3v7h-7v-3h4z', back: 'M15.500 3 18 5.600 11 12l7 6.400-2.500 2.600L6 12z', x: 'M5.500 3.500 12 10l6.500-6.500 2 2L14 12l6.500 6.500-2 2L12 14l-6.500 6.500-2-2L10 12 3.500 5.500z',
  lock: 'M7 10V7.500a5 5 0 0 1 10 0V10h2.500v11.500h-15V10zM9.500 10h5V7.500a2.500 2.500 0 0 0-5 0z', check: 'M3 12.500 5.500 10l4.500 4.500L18.500 5 21 7.500 10 19.500z',
};
export function icon(n: string, cls = 'ic') { const s = document.createElementNS(NS, 'svg'); s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('class', cls); s.setAttribute('aria-hidden', 'true'); const p = document.createElementNS(NS, 'path'); p.setAttribute('d', ICON[n] ?? ''); p.setAttribute('fill-rule', 'evenodd'); s.append(p); return s; }
export const clear = (e: Element) => { while (e.firstChild) e.firstChild.remove(); return e; };
export const time = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
