/** The page's theme: one of the app's palettes, or the system's light or dark until one is chosen. */
const root = document.documentElement;
const systemIsDark = matchMedia('(prefers-color-scheme: dark)');
const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');

export const chosenPalette = () => root.dataset.palette ?? (systemIsDark.matches ? 'graphite' : 'github-light');

export const isDark = () => getComputedStyle(root).colorScheme === 'dark';

/** Wears a palette. After a click it spreads from there; after a key it is just on. */
export function choosePalette(id: string, { detail, clientX, clientY }: MouseEvent) {
  if (id === chosenPalette() && root.dataset.palette) return;
  const isKey = detail === 0;
  if (isKey || reducesMotion.matches || !document.startViewTransition) wear(id);
  else spread(() => wear(id), clientX, clientY);
}

export function onPaletteChange(listener: () => void) {
  addEventListener('palettechange', listener);
  systemIsDark.addEventListener('change', listener);
  listener();
}

function wear(id: string) {
  root.dataset.palette = id;
  try { localStorage.setItem('palette', id); } catch {}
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
