import { capOf, matching, strokeOf, takesShift, typedAfter } from '../lib/keyboard';
import { keystrokes, type KeyBinding } from '../lib/swift';

/**
 * A keyboard to press, on the page or for real. After the first key of several it shows what can follow,
 * and `?` shows them all, as in the app.
 */
export function startKeyboard(root: HTMLElement, showAll: () => void) {
  const bindings: KeyBinding[] = JSON.parse(root.querySelector('[data-bindings]')!.textContent!);
  const caps = [...root.querySelectorAll<HTMLButtonElement>('[data-cap]')];
  const answer = root.querySelector<HTMLElement>('[data-answer]')!;
  /** Held by a click on the page until the next key, and held down on the real keyboard. */
  const held = { control: false, shift: false };
  const down = { control: false, shift: false };
  let typed = [']'];
  /** The last keystroke, until Shift or Control goes down for another. */
  let last: string | undefined = typed[0];
  /** Whether half a command was left for so long that the app would have forgotten it. */
  let isForgotten = false;
  let forget = 0;

  function look() {
    const found = matching(bindings, typed);
    return { found, isWhole: found.length === 1 && keystrokes(found[0].keys).length === typed.length };
  }

  /** Apart from the answer, which would be read aloud again each time Shift goes down. */
  function drawCaps() {
    const { found, isWhole } = look();
    const next = new Set(isWhole || isForgotten ? [] : found.map(({ keys }) => capOf(keystrokes(keys)[typed.length])));
    const pressed = {
      control: held.control || down.control || !!last?.startsWith('⌃'),
      shift: held.shift || down.shift || (!!last && takesShift(last)),
    };

    caps.forEach((button) => {
      const name = button.dataset.cap!;
      button.toggleAttribute('data-next', next.has(name));
      button.toggleAttribute('data-pressed', name === 'control' || name === 'shift' ? pressed[name] : !!last && name === capOf(last));
    });
  }

  function draw() {
    drawCaps();
    const { found, isWhole } = look();
    const names = document.createElement('p');
    names.className = 'typed';
    names.append(...typed.map(cap));
    const list = document.createElement('ul');
    list.append(...found.map(({ keys, title }) => {
      const row = document.createElement('li');
      row.append(...keystrokes(keys).slice(typed.length).map(cap), title);
      return row;
    }));
    answer.replaceChildren(...(found.length ? [names, list] : []));
    answer.toggleAttribute('data-whole', isWhole);
  }

  function press(stroke: string, isReal = false) {
    // Once forgotten, a key means what it does by itself. One that means nothing still picks from the list.
    const afresh = isForgotten ? typedAfter(bindings, [], stroke) : [];
    typed = afresh.length ? afresh : typedAfter(bindings, typed, stroke);
    last = typed.at(-1);
    held.control = held.shift = false;
    isForgotten = false;
    clearTimeout(forget);
    // Real keys do as in the app. Someone clicking has to read the list first, and may take their time.
    if (isReal) forget = window.setTimeout(() => {
      if (look().isWhole) return;
      isForgotten = true;
      last = undefined;
      drawCaps();
    }, 2000);
    draw();
    if (stroke === '?') showAll();
  }

  caps.forEach((button) => button.addEventListener('click', () => {
    const name = button.dataset.cap!;
    if (name === 'control' || name === 'shift') {
      held[name] = !held[name];
      if (held[name]) last = undefined;
      drawCaps();
    } else press(strokeOf(name, { control: held.control || down.control, shift: held.shift || down.shift }));
  }));

  // Real keys count while the keyboard is on screen, unless they are meant for something else.
  let isInView = false;
  new IntersectionObserver(([entry]) => { isInView = entry.isIntersecting; }, { threshold: 0.6 })
    .observe(root.querySelector('[data-caps]')!);
  const isForUs = ({ target }: Event) => isInView && !(target instanceof Element && target.closest('input, textarea, dialog, [data-pane]'));
  function hold(control: boolean, shift: boolean) {
    if (down.control === control && down.shift === shift) return;
    // A real one takes the place of what was clicked or pressed before.
    if ((control && !down.control) || (shift && !down.shift)) {
      last = undefined;
      held.control = held.shift = false;
    }
    Object.assign(down, { control, shift });
    drawCaps();
  }
  // Letting go counts wherever it happens, or a key would stay down.
  document.addEventListener('keyup', ({ ctrlKey, shiftKey }) => hold(down.control && ctrlKey, down.shift && shiftKey));
  addEventListener('blur', () => hold(false, false));
  document.addEventListener('keydown', (event) => {
    if (!isForUs(event)) return;
    hold(event.ctrlKey, event.shiftKey);
    if (event.metaKey || event.altKey || event.key.length > 1 || event.key === ' ') return;
    // Or it would be typed into the field that opens.
    if (event.key === '?') event.preventDefault();
    press(event.ctrlKey ? `⌃${event.key.toUpperCase()}` : event.key, true);
  });

  draw();
}

const cap = (key: string) => Object.assign(document.createElement('kbd'), { textContent: key });
