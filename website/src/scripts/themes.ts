import { isFromKey } from './clicks';
import { choosePalette, chosenPair, onPaletteChange, type Side } from './theme';

const sides: Side[] = ['light', 'dark'];
/** How much of the window is light, in percent: with as much code on both sides, or more room for the one being looked at. */
const even = 44;
const room = { light: 66, dark: 30 };
const reach = { least: 4, most: 96 };

/** One review in a light and a dark theme, and the names to pick them by. */
export function startThemes(root: HTMLElement) {
  const find = (selector: string) => root.querySelector<HTMLElement>(selector)!;
  const stage = find('[data-stage]');
  const divider = find('[data-divider]');
  const handle = find('[role="slider"]');
  const halves = { light: find('[data-half="light"]'), dark: find('[data-half="dark"]') };
  const names = [...root.querySelectorAll<HTMLInputElement>('input[type="radio"]')];
  const sideOf = (name: HTMLInputElement) => name.name as Side;

  // MARK: The divider

  let split = even;
  /** Both edges are set directly, so a drag doesn't restyle every line of the review. */
  function divide(to: number, isSmooth = false) {
    split = Math.min(reach.most, Math.max(reach.least, to));
    stage.toggleAttribute('data-smooth', isSmooth);
    halves.dark.style.clipPath = `inset(0 0 0 ${split}%)`;
    divider.style.transform = `translateX(${split}%)`;
    handle.setAttribute('aria-valuenow', String(Math.round(split)));
  }

  const makeRoomFor = (side: Side, isSmooth: boolean) => {
    const hasRoom = side === 'light' ? split >= room.light : split <= room.dark;
    if (!hasRoom) divide(room[side], isSmooth);
  };

  stage.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || !event.isPrimary) return;
    event.preventDefault();
    stage.setPointerCapture(event.pointerId);
    const { left, width } = stage.getBoundingClientRect();
    const at = ({ clientX }: PointerEvent) => ((clientX - left) / width) * 100;
    // Held by the handle it keeps its distance to the pointer, from where it is now if it was still moving.
    // Anywhere else it comes over.
    const { x, width: size } = handle.getBoundingClientRect();
    const offset = handle.contains(event.target as Node) ? ((x + size / 2 - event.clientX) / width) * 100 : 0;
    divide(at(event) + offset);
    const follow = (move: PointerEvent) => divide(at(move) + offset);
    stage.addEventListener('pointermove', follow);
    stage.addEventListener('lostpointercapture', () => stage.removeEventListener('pointermove', follow), { once: true });
  });

  handle.addEventListener('keydown', (event) => {
    const step = event.shiftKey ? 10 : 2;
    const to = { ArrowLeft: split - step, ArrowRight: split + step, Home: reach.least, End: reach.most }[event.key];
    if (to === undefined) return;
    event.preventDefault();
    divide(to);
  });

  // MARK: The names

  const show = (side: Side, id: string) => {
    halves[side].dataset.swatch = id;
    find(`[data-shown="${side}"]`).textContent = names.find((name) => name.value === id)?.dataset.name ?? '';
  };

  function showChosen() {
    const pair = chosenPair();
    sides.forEach((side) => show(side, pair[side]));
    names.forEach((name) => { name.checked = pair[sideOf(name)] === name.value; });
  }

  names.forEach((name) => {
    name.addEventListener('click', (event) => {
      makeRoomFor(sideOf(name), !isFromKey(event));
      choosePalette(name.value, event);
    });
    // Only a mouse can look without picking.
    name.addEventListener('pointerenter', ({ pointerType }) => {
      if (pointerType !== 'mouse') return;
      show(sideOf(name), name.value);
      makeRoomFor(sideOf(name), true);
    });
  });
  root.querySelectorAll('[data-names]').forEach((list) => list.addEventListener('pointerleave', showChosen));
  onPaletteChange(showChosen);

  // It is all light until someone gets here, and then the dark half comes in: that is how to tell it moves.
  divide(reach.most);
  const arrival = new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting) return;
    arrival.disconnect();
    if (split === reach.most) divide(even, true);
  }, { threshold: 0.45 });
  arrival.observe(stage);
}
