import { isFromKey } from './clicks';

/** The page's theme: one of the app's palettes, or the system's light or dark until one is chosen. */
const root = document.documentElement;
const systemIsDark = matchMedia('(prefers-color-scheme: dark)');
const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');

export type Side = 'light' | 'dark';

/** The themes last picked for each side, as the app keeps one of each. */
const pair: Record<Side, string> = { light: saved('light-palette') ?? 'github-light', dark: saved('dark-palette') ?? 'graphite' };

export const chosenPalette = () => root.dataset.palette ?? (systemIsDark.matches ? 'graphite' : 'github-light');

export const shownSide = (): Side => (getComputedStyle(root).colorScheme === 'dark' ? 'dark' : 'light');

/** The light and the dark theme, one of which the page wears. */
export const chosenPair = (): Record<Side, string> => ({ ...pair, [shownSide()]: chosenPalette() });

/** Wears a palette. After a click it spreads from there; after a key it is just on. */
export function choosePalette(id: string, event: MouseEvent) {
  if (id === chosenPalette() && root.dataset.palette) return;
  if (isFromKey(event) || reducesMotion.matches || !document.startViewTransition) wear(id);
  else spread(() => wear(id), event.clientX, event.clientY);
}

export function onPaletteChange(listener: () => void) {
  addEventListener('palettechange', listener);
  systemIsDark.addEventListener('change', listener);
  listener();
}

/** Without storage, the page forgets when it closes. */
function saved(key: string) { try { return localStorage.getItem(key); } catch { return null; } }
function save(key: string, value: string) { try { localStorage.setItem(key, value); } catch {} }

function wear(id: string) {
  // The one it takes off stays its side's.
  Object.assign(pair, chosenPair());
  root.dataset.palette = id;
  const side = shownSide();
  pair[side] = id;
  save('palette', id);
  save(`${side}-palette`, id);
  const background = getComputedStyle(root).getPropertyValue('--background');
  document.querySelectorAll('meta[name="theme-color"]').forEach((meta) => meta.setAttribute('content', background));
  dispatchEvent(new Event('palettechange'));
}

/** The circle is drawn in base.css, from this point to the corner furthest away. */
function spread(change: () => void, x: number, y: number) {
  root.style.setProperty('--from-x', `${x}px`);
  root.style.setProperty('--from-y', `${y}px`);
  root.style.setProperty('--reach', `${Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))}px`);
  const transition = document.startViewTransition(change);

  // The browser gives clicks to the whole page while it spreads. This one goes where it was meant to.
  const passOn = (event: MouseEvent) => {
    if (event.target !== root) return;
    transition.skipTransition();
    requestAnimationFrame(() => document.elementFromPoint(event.clientX, event.clientY)
      ?.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, detail: 1, clientX: event.clientX, clientY: event.clientY })));
  };
  document.addEventListener('click', passOn);
  // Skipping one makes `ready` fail, which is fine.
  transition.ready.catch(() => {});
  void transition.finished.finally(() => document.removeEventListener('click', passOn));
}
