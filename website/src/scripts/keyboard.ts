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

  function look() {
    const found = matching(bindings, typed);
    return { found, isWhole: found.length === 1 && keystrokes(found[0].keys).length === typed.length };
  }

  /** Apart from the answer, which would be read aloud again each time Shift goes down. */
  function drawCaps() {
    const { found, isWhole } = look();
    const next = new Set(isWhole ? [] : found.map(({ keys }) => capOf(keystrokes(keys)[typed.length])));
    const pressed = new Set(typed.map(capOf));

    caps.forEach((button) => {
      const name = button.dataset.cap!;
      button.toggleAttribute('data-next', next.has(name));
      button.toggleAttribute('data-pressed', pressed.has(name)
        || (name === 'control' && (held.control || down.control || typed.some((stroke) => stroke.startsWith('⌃'))))
        || (name === 'shift' && (held.shift || down.shift || typed.some(takesShift))));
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

  function press(stroke: string) {
    typed = typedAfter(bindings, typed, stroke);
    held.control = held.shift = false;
    draw();
    if (stroke === '?') showAll();
  }

  caps.forEach((button) => button.addEventListener('click', () => {
    const name = button.dataset.cap!;
    if (name === 'control' || name === 'shift') {
      held[name] = !held[name];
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
    press(event.ctrlKey ? `⌃${event.key.toUpperCase()}` : event.key);
  });

  draw();
}

const cap = (key: string) => Object.assign(document.createElement('kbd'), { textContent: key });
