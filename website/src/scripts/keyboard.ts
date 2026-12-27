import { capOf, matching, strokeOf, typedAfter } from '../lib/keyboard';
import { keystrokes, type KeyBinding } from '../lib/swift';

/**
 * A keyboard to press, on the page or for real. After the first key of several it shows what can follow,
 * and `?` shows them all, as in the app.
 */
export function startKeyboard(root: HTMLElement, showAll: () => void) {
  const bindings: KeyBinding[] = JSON.parse(root.querySelector('[data-bindings]')!.textContent!);
  const caps = [...root.querySelectorAll<HTMLButtonElement>('[data-cap]')];
  const answer = root.querySelector<HTMLElement>('[data-answer]')!;
  const held = { control: false, shift: false };
  let typed = [']'];

  function draw() {
    const found = matching(bindings, typed);
    const isWhole = found.length === 1 && keystrokes(found[0].keys).length === typed.length;
    const next = new Set(isWhole ? [] : found.map(({ keys }) => capOf(keystrokes(keys)[typed.length])));
    const pressed = new Set(typed.map(capOf));

    caps.forEach((button) => {
      const name = button.dataset.cap!;
      button.toggleAttribute('data-next', next.has(name));
      button.toggleAttribute('data-pressed', pressed.has(name)
        || (name === 'control' && (held.control || typed.some((stroke) => stroke.startsWith('⌃'))))
        || (name === 'shift' && held.shift));
    });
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
      draw();
    } else press(strokeOf(name, held));
  }));

  // Real keys count while the keyboard is on screen, unless they are meant for something else.
  let isInView = false;
  new IntersectionObserver(([entry]) => { isInView = entry.isIntersecting; }, { threshold: 0.6 })
    .observe(root.querySelector('[data-caps]')!);
  document.addEventListener('keydown', (event) => {
    const isElsewhere = event.target instanceof Element && event.target.closest('input, textarea, dialog, [data-pane]');
    if (!isInView || isElsewhere || event.metaKey || event.altKey || event.key.length > 1 || event.key === ' ') return;
    // Or it would be typed into the field that opens.
    if (event.key === '?') event.preventDefault();
    press(event.ctrlKey ? `⌃${event.key.toUpperCase()}` : event.key);
  });

  draw();
}

const cap = (key: string) => Object.assign(document.createElement('kbd'), { textContent: key });
