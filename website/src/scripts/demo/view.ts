import { lineLabel, type Passage } from '../../lib/review/passage';
import { fixPrompt, type Comment, type PullRequest } from '../../lib/review/prompt';
import type { Review } from '../../lib/review/review';

/** Draws a review into the rows Astro made for its diff. */
export class ReviewView {
  readonly pane: HTMLElement;
  private readonly rows: HTMLElement[][];

  constructor(readonly root: HTMLElement, private readonly review: Review, private readonly pullRequest: PullRequest) {
    this.pane = this.find('[data-pane]');
    this.rows = [...root.querySelectorAll('[data-file]')].map((file) => [...file.querySelectorAll<HTMLElement>('[data-line]')]);
  }

  find<Kind extends HTMLElement>(selector: string): Kind { return this.root.querySelector<Kind>(selector)!; }

  /** The line under a point or an event's target. */
  placeOf(target: EventTarget | null) {
    const row = target instanceof Element ? target.closest<HTMLElement>('[data-line]') : null;
    return row && { file: Number(row.closest<HTMLElement>('[data-file]')!.dataset.file), line: Number(row.dataset.line) };
  }

  draw() {
    const { review } = this;
    this.drawMarks();
    this.drawNotes();
    this.drawFiles();
    this.drawPrompt();
    this.find('[data-bar]').hidden = review.draft !== null;
    const { file, first, last } = review.passage;
    this.find('[data-place]').textContent = lineLabel(review.files, { file, first, last });
  }

  /** Keeps the cursor in view, with some lines around it and clear of the bar. */
  reveal() {
    const { file, line } = this.review.cursor;
    const row = this.rows[file][line].getBoundingClientRect();
    const pane = this.pane.getBoundingClientRect();
    const above = row.top - pane.top - 88;
    const below = row.bottom - pane.bottom + 104;
    if (above < 0) this.pane.scrollTop += above;
    else if (below > 0) this.pane.scrollTop += below;
  }

  /** Marks alone, which change with every line the pointer passes. */
  drawMarks() {
    const { cursor, passage, draft, isMarking, comments } = this.review;
    this.rows.flat().forEach((row) => row.classList.remove('current', 'marked', 'bracket', 'saved', 'opens', 'closes'));
    comments.filter((comment) => comment.id !== draft?.id).forEach((comment) => this.bracket(comment, 'saved'));
    if (draft) this.bracket(draft, 'marked');
    else if (isMarking) this.bracket(passage, 'marked', 'closes');
    else this.rows[cursor.file][cursor.line].classList.add('current');
  }

  private bracket({ file, first, last }: Passage, stage: string, end?: string) {
    const rows = this.rows[file].slice(first, last + 1);
    rows.forEach((row) => row.classList.add('bracket', stage));
    rows[0].classList.add('opens');
    if (end) rows.at(-1)!.classList.add(end);
  }

  private drawNotes() {
    const { comments, draft } = this.review;
    this.root.querySelectorAll('.note').forEach((note) => note.remove());
    // Backwards, because each goes right under its last line.
    [...comments].reverse().forEach((comment) => {
      if (comment.id !== draft?.id) this.under(comment, this.note(comment, comments.indexOf(comment) + 1));
    });
    if (draft) this.under(draft, this.composer());
  }

  private under({ file, last }: Passage, note: HTMLElement) { this.rows[file][last].after(note); }

  private copyOf(template: string): HTMLElement {
    return this.find<HTMLTemplateElement & HTMLElement>(template).content.firstElementChild!.cloneNode(true) as HTMLElement;
  }

  private note(comment: Comment, number: number): HTMLElement {
    const note = this.copyOf('[data-note]');
    note.dataset.comment = String(comment.id);
    note.querySelector('.comment-number')!.textContent = String(number);
    note.querySelector('p')!.textContent = comment.text;
    return note;
  }

  private composer(): HTMLElement {
    const { files, draft, draftNumber } = this.review;
    const form = this.copyOf('[data-composer]');
    form.querySelector('.comment-number')!.textContent = String(draftNumber);
    form.querySelector('.where')!.textContent = lineLabel(files, draft!);
    form.querySelector('textarea')!.value = draft!.text;
    return form;
  }

  /** A comment's number wherever it is shown. */
  numbersOf(index: number) {
    return [...this.root.querySelectorAll('.note:not(.composer) .comment-number, [data-numbers] .comment-number')]
      .filter((number) => number.textContent === String(index + 1));
  }

  private drawFiles() {
    this.root.querySelectorAll<HTMLElement>('[data-open]').forEach((button, file) => {
      button.toggleAttribute('aria-current', file === this.review.cursor.file);
      const numbers = this.review.comments.flatMap((comment, index) => (comment.file === file ? [index + 1] : []));
      button.querySelector('[data-numbers]')!.replaceChildren(...numbers.map((number) => {
        const badge = document.createElement('span');
        badge.className = 'comment-number';
        badge.textContent = String(number);
        return badge;
      }));
    });
  }

  private drawPrompt() {
    const text = fixPrompt(this.pullRequest, this.review.comments);
    const prompt = this.find('[data-prompt]');
    if (prompt.textContent !== text) this.write(text, prompt);
    prompt.hidden = !text;
    this.find('[data-copy]').hidden = !text;
    this.find('[data-reset]').hidden = !text;
    this.find('[data-empty]').hidden = Boolean(text);
  }

  /** What wasn't in the prompt before is marked for a moment, and scrolled to. */
  private write(text: string, prompt: HTMLElement) {
    const before = new Set(prompt.textContent!.split('\n'));
    prompt.replaceChildren(...text.split(/(?<=\n)/).map((line) => {
      if (!line.trim() || before.has(line.replace('\n', ''))) return line;
      return Object.assign(document.createElement('span'), { className: 'new', textContent: line });
    }));
    prompt.hidden = !text;
    const first = before.size > 1 ? [...prompt.querySelectorAll<HTMLElement>('.new')].find((line) => /^\d+\. /.test(line.textContent!)) : null;
    if (first) prompt.scrollTop = first.offsetTop - prompt.offsetTop - 24;
  }
}
