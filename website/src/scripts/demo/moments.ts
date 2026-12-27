import type { Review } from '../../lib/review/review';
import type { ReviewView } from './view';

/** What moves in the demo, all of it after a click. What is done with a key is just there. */
const easeOut = 'cubic-bezier(0.23, 1, 0.32, 1)';
const easeLand = 'cubic-bezier(0.34, 1.56, 0.64, 1)';
const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');

const move = (elements: Iterable<Element>, frames: Keyframe[], options: KeyframeAnimationOptions) => {
  if (!reducesMotion.matches) for (const element of elements) element.animate(frames, options);
};

/** The form comes out from under its lines. */
export function opens(note: Element) {
  move([note], [{ opacity: 0, translate: '0 -6px' }, {}], { duration: 180, easing: easeOut });
}

/** A saved comment gets its number, beside the code and in the list of files at once. */
export function lands(numbers: Iterable<Element>) {
  move(numbers, [{ scale: 0.6 }, {}], { duration: 280, easing: easeLand });
}

/**
 * The first time the demo is seen, its lines are marked one by one, as a hand would do it.
 * Anyone who gets there first has it at once.
 */
export function markOnSight(view: ReviewView, review: Review, first: { file: number; line: number }, last: number) {
  const finish = () => { stop(); review.go(first); review.go({ ...first, line: last }, true); view.draw(); };
  const stop = () => {
    clearInterval(timer);
    seen.disconnect();
    for (const name of ['pointerdown', 'keydown', 'focusin']) view.root.removeEventListener(name, finish, true);
  };
  let line = first.line;
  let timer = 0;
  const seen = new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting || timer) return;
    timer = window.setInterval(() => {
      if (line >= last) return stop();
      line += 1;
      review.go({ ...first, line }, true);
      view.draw();
    }, 110);
  }, { threshold: 0.55 });

  if (reducesMotion.matches) return finish();
  review.go(first);
  view.draw();
  for (const name of ['pointerdown', 'keydown', 'focusin']) view.root.addEventListener(name, finish, true);
  seen.observe(view.pane);
}
