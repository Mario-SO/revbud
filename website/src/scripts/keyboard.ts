import { capOf, matching, strokeOf, typedAfter } from '../lib/keyboard';
import { keystrokes, type KeyBinding } from '../lib/swift';

/** A keyboard to press, on the page or for real. After the first key of several it shows what can follow. */
export function startKeyboard(root: HTMLElement) {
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

    caps.forEach((cap) => {
      const name = cap.dataset.cap!;
      cap.toggleAttribute('data-next', next.has(name));
      cap.toggleAttribute('data-pressed', pressed.has(name)
        || (name === 'control' && (held.control || typed.some((stroke) => stroke.startsWith('⌃'))))
        || (name === 'shift' && held.shift));
    });
    answer.replaceChildren(...found.map(({ keys, title }) => {
      const row = document.createElement('p');
      const names = document.createElement('span');
      names.className = 'keys';
      names.append(...keystrokes(keys).map((key) => Object.assign(document.createElement('kbd'), { textContent: key })));
      row.append(names, title);
      return row;
    }));
    answer.toggleAttribute('data-whole', isWhole);
  }

  function press(stroke: string) {
    typed = typedAfter(bindings, typed, stroke);
    held.control = held.shift = false;
    draw();
  }

  caps.forEach((cap) => cap.addEventListener('click', () => {
    const name = cap.dataset.cap!;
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
    const isElsewhere = event.target instanceof Element && event.target.closest('input, textarea, [data-pane]');
    if (!isInView || isElsewhere || event.metaKey || event.altKey || event.key.length > 1 || event.key === ' ') return;
    press(event.ctrlKey ? `⌃${event.key.toUpperCase()}` : event.key);
  });

  draw();
}
