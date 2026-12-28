import { plural } from '../lib/plural';

const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');

/** Asks the Worker for the total and puts it on every board of the page. */
export async function startDownloadCounts() {
  const boards = document.querySelectorAll<HTMLElement>('[data-downloads]');
  if (!boards.length) return;
  const response = await fetch('/download/count');
  if (!response.ok) return;
  const { total } = await response.json() as { total: number };
  if (!Number.isSafeInteger(total) || total < 1) return;
  boards.forEach((root) => show(root, total));
}

function show(root: HTMLElement, total: number) {
  const board = root.querySelector('button')!;
  const template = root.querySelector('template')!;
  const [number, word] = plural(total, 'download').split(' ');
  root.querySelector('[data-total]')!.textContent = `${number} `;
  root.querySelector('[data-word]')!.textContent = word;
  const digits = [...String(total)].map((value) => {
    const digit = template.content.firstElementChild!.cloneNode(true) as HTMLElement;
    digit.dataset.value = value;
    board.append(digit);
    return digit;
  });

  let isPlaying = false;
  async function play(delay: number) {
    if (isPlaying) return;
    isPlaying = true;
    await Promise.allSettled(digits.map((digit, index) => fall(digit, index, delay)));
    isPlaying = false;
  }
  board.addEventListener('click', () => play(0));
  board.disabled = reducesMotion.matches;
  root.toggleAttribute('data-ready', true);

  if (reducesMotion.matches) return void play(0);
  const arrival = new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting) return;
    arrival.disconnect();
    play(380);
  });
  arrival.observe(board);
}

/** Counts one digit up to its value, slower at the end. The leftmost stops first. */
async function fall(digit: HTMLElement, index: number, delay: number) {
  const [top, bottom, front, back] = digit.children as HTMLCollectionOf<HTMLElement>;
  const value = digit.dataset.value!;
  const turns = 5 + Math.min(index, 5);
  let shown = (Number(value) + 10 - turns) % 10;
  top.dataset.digit = bottom.dataset.digit = String(shown);
  try {
    for (let left = turns; left > 0 && !reducesMotion.matches; left--) {
      front.dataset.digit = String(shown);
      shown = (shown + 1) % 10;
      const wait = left === turns ? delay + index * 40 : 0;
      const duration = left === 1 ? 280 : left === 2 ? 204 : 136 + index * 3;
      const half = Math.round(duration * 0.56);
      const falling = front.animate(
        { transform: ['rotateX(0deg)', 'rotateX(-90deg)'], filter: ['brightness(1)', 'brightness(0.7)'] },
        { duration: half, delay: wait, easing: 'ease-in', fill: 'backwards' },
      );
      top.dataset.digit = back.dataset.digit = String(shown);
      const landing = back.animate(
        { transform: ['rotateX(90deg)', 'rotateX(0deg)'], filter: ['brightness(0.75)', 'brightness(1)'] },
        { duration: duration - half, delay: wait + half, easing: 'ease-out' },
      );
      await Promise.all([falling.finished, landing.finished]);
      bottom.dataset.digit = String(shown);
    }
  } finally {
    // Stopped halfway, it never shows two halves of different digits.
    top.dataset.digit = bottom.dataset.digit = value;
  }
}
