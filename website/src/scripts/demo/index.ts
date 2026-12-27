import type { PullRequest } from '../../lib/review/prompt';
import { Review } from '../../lib/review/review';
import { copyText } from '../copy';
import { readKeys } from './keys';
import { lands, markOnSight, opens } from './moments';
import { ReviewView } from './view';

interface Start { file: number; lines: [first: number, last: number]; comment: string }

/** Makes a demo work: the pointer, the keys and the buttons all act on one `Review`. */
export function startDemo(root: HTMLElement) {
  const { pullRequest, start }: { pullRequest: PullRequest; start: Start } =
    JSON.parse(root.querySelector('[data-pull-request]')!.textContent!);
  const review = new Review(pullRequest.files);
  const view = new ReviewView(root, review, pullRequest);

  /** Starts on the mistake, with its lines already marked. */
  const [first, last] = start.lines.map((number) => review.files[start.file].lines.findIndex((line) => line.newNumber === number));
  function markMistake() {
    review.go({ file: start.file, line: first });
    review.go({ file: start.file, line: last }, true);
  }

  const say = (words: string) => { view.find('[data-status]').textContent = words; };

  function write() {
    review.write();
    view.draw();
    const field = view.find<HTMLTextAreaElement>('textarea');
    field.focus({ preventScroll: true });
    field.setSelectionRange(field.value.length, field.value.length);
    const form = field.closest('.note')!.getBoundingClientRect();
    const hidden = form.bottom - view.pane.getBoundingClientRect().bottom + 16;
    if (hidden > 0) view.pane.scrollTop += hidden;
  }

  function goBackToCode() {
    view.draw();
    view.pane.focus({ preventScroll: true });
  }

  function save(isClick: boolean) {
    const others = new Set(review.comments.map(({ id }) => id));
    if (!review.save()) return view.find('textarea').focus();
    goBackToCode();
    const saved = review.comments.findIndex(({ id }) => !others.has(id));
    if (isClick && saved >= 0) lands(view.numbersOf(saved));
    say(review.comments.length === 1 ? 'Saved. Your prompt has one comment.' : `Saved. Your prompt has ${review.comments.length} comments.`);
  }

  let forget = 0;
  async function copy() {
    if (!review.comments.length) return;
    const button = view.find('[data-copy]');
    if (!(await copyText(view.find('[data-prompt]').textContent!))) return say('The browser didn’t allow copying.');
    button.classList.add('copied');
    say('Prompt copied.');
    clearTimeout(forget);
    forget = window.setTimeout(() => button.classList.remove('copied'), 1800);
  }

  // MARK: Pointer

  /** The mouse drags across lines. A finger scrolls, so it taps the first and then the last line. */
  let isDragging = false;
  view.pane.addEventListener('pointerdown', (event) => {
    const place = view.placeOf(event.target);
    if (!place || review.draft || event.button !== 0 || event.pointerType === 'touch') return;
    isDragging = true;
    review.go(place, event.shiftKey);
    view.draw();
  });
  view.pane.addEventListener('pointermove', (event) => {
    if (!isDragging) return;
    const place = view.placeOf(document.elementFromPoint(event.clientX, event.clientY));
    if (!place || (place.file === review.cursor.file && place.line === review.cursor.line)) return;
    review.go(place, true);
    view.draw();
  });
  addEventListener('pointerup', () => { isDragging = false; });
  addEventListener('pointercancel', () => { isDragging = false; });
  view.pane.addEventListener('click', (event) => {
    const place = view.placeOf(event.target);
    if (!place || (event as PointerEvent).pointerType !== 'touch') return;
    const extends_ = !review.isMarking && place.file === review.cursor.file && place.line !== review.cursor.line && hasTapped;
    hasTapped = !extends_;
    review.go(place, extends_);
    view.draw();
  });
  let hasTapped = false;

  // MARK: Buttons

  root.addEventListener('click', (event) => {
    const target = event.target as Element;
    const commentId = Number(target.closest<HTMLElement>('[data-comment]')?.dataset.comment);
    if (target.closest('button[data-comment]')) { write(); if (event.detail) opens(view.find('.composer')); }
    else if (target.closest('[data-copy]')) void copy();
    else if (target.closest('[data-cancel]')) { review.cancel(); goBackToCode(); }
    else if (target.closest('[data-edit]')) { review.edit(commentId); write(); }
    else if (target.closest('[data-delete]')) { review.remove(commentId); goBackToCode(); }
    else if (target.closest('[data-fill]')) { review.draft!.text = isAboutMistake() ? start.comment : 'Explain why this is needed.'; write(); }
    else if (target.closest('[data-reset]')) { review.comments = []; review.draft = null; markMistake(); view.draw(); view.reveal(); }
    else if (target.closest('[data-open]')) {
      if (review.draft) return;
      const file = Number(target.closest<HTMLElement>('[data-open]')!.dataset.open);
      review.go({ file, line: 0 });
      view.draw();
      view.pane.scrollTop = view.find(`[data-file="${file}"]`).offsetTop - view.pane.offsetTop;
    }
  });

  function isAboutMistake() {
    const { file, first, last } = review.draft!;
    const lines = review.files[file].lines.slice(first, last + 1);
    return file === start.file && lines.some(({ newNumber = 0 }) => newNumber >= start.lines[0] && newNumber <= start.lines[1]);
  }

  root.addEventListener('input', (event) => {
    if (event.target instanceof HTMLTextAreaElement) review.draft!.text = event.target.value;
  });
  root.addEventListener('submit', (event) => { event.preventDefault(); save(true); });

  // MARK: Keys

  view.pane.addEventListener('keydown', (event) => {
    if (!(event.target instanceof HTMLTextAreaElement)) return;
    if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) { event.preventDefault(); save(false); }
    if (event.key === 'Escape') { event.preventDefault(); review.cancel(); goBackToCode(); }
  });

  readKeys(view.pane, {
    'j': () => review.move(1), 'k': () => review.move(-1),
    'ArrowDown': () => review.move(1), 'ArrowUp': () => review.move(-1),
    'J': () => review.move(1, true), 'K': () => review.move(-1, true),
    ']c': () => review.moveToChange(1), '[c': () => review.moveToChange(-1),
    ']f': () => review.moveToFile(1), '[f': () => review.moveToFile(-1),
    'gg': () => review.go({ file: 0, line: 0 }), 'G': () => review.move(Infinity),
    'Escape': () => review.cancel(),
    'c': write,
  }, () => {
    if (review.draft) return;
    view.draw();
    view.reveal();
  });

  markOnSight(view, review, { file: start.file, line: first }, last);
  view.reveal();
}
