import type { ChangedFile } from './diff';
import type { Passage } from './passage';
import { inReadingOrder, type Comment } from './prompt';

export interface Place { file: number; line: number }
export interface Draft extends Passage { text: string; /** Set while a saved comment is being rewritten. */ id?: number }

/** One open review: where the cursor is, which lines are marked and what was said about them. */
export class Review {
  readonly places: Place[];
  comments: Comment[] = [];
  draft: Draft | null = null;
  private cursorIndex = 0;
  /** Where marking started. Nil when only the cursor's line counts. */
  private anchorIndex: number | null = null;
  private nextId = 1;

  constructor(readonly files: ChangedFile[]) {
    this.places = files.flatMap((file, index) => file.lines.map((_, line) => ({ file: index, line })));
  }

  get cursor(): Place { return this.places[this.cursorIndex]; }
  get isMarking(): boolean { return this.anchorIndex !== null; }

  /** The marked lines, or the one the cursor is on. They never leave the file they start in. */
  get passage(): Passage {
    const head = this.cursor;
    const anchor = this.places[this.anchorIndex ?? this.cursorIndex];
    return { file: head.file, first: Math.min(anchor.line, head.line), last: Math.max(anchor.line, head.line) };
  }

  /** Puts the cursor on a line. With `marking` the lines on the way are marked. */
  go(place: Place, marking = false) {
    if (this.draft) return;
    if (marking) this.anchorIndex ??= this.cursorIndex;
    else this.anchorIndex = null;

    const file = marking ? this.places[this.anchorIndex!].file : place.file;
    const last = this.files[file].lines.length - 1;
    const line = place.file < file ? 0 : place.file > file ? last : Math.min(Math.max(place.line, 0), last);
    this.cursorIndex = this.places.findIndex((other) => other.file === file && other.line === line);
  }

  move(steps: number, marking = false) {
    const index = Math.min(Math.max(this.cursorIndex + steps, 0), this.places.length - 1);
    this.go(this.places[index], marking);
  }

  /** To the first line of the next or previous run of changed lines. */
  moveToChange(step: 1 | -1) {
    const isChanged = (index: number) => {
      const place = this.places[index];
      return place !== undefined && this.files[place.file].lines[place.line].kind !== 'unchanged';
    };
    const starts = (index: number) =>
      isChanged(index) && (!isChanged(index - 1) || this.places[index - 1].file !== this.places[index].file);
    for (let index = this.cursorIndex + step; index >= 0 && index < this.places.length; index += step) {
      if (starts(index)) return this.go(this.places[index]);
    }
  }

  moveToFile(step: 1 | -1) {
    const file = this.cursor.file + step;
    if (this.files[file]) this.go({ file, line: 0 });
  }

  unmark() { this.anchorIndex = null; }

  write() { this.draft ??= { ...this.passage, text: '' }; }

  edit(id: number) {
    const comment = this.comments.find((other) => other.id === id);
    if (comment && !this.draft) this.draft = { ...comment };
  }

  /** Keeps the draft as a comment. One without words is not worth keeping. */
  save(): boolean {
    const text = this.draft?.text.trim();
    if (!this.draft || !text) return false;
    const { file, first, last, id = this.nextId++ } = this.draft;
    this.comments = inReadingOrder([...this.comments.filter((other) => other.id !== id), { id, file, first, last, text }]);
    this.draft = null;
    this.anchorIndex = null;
    return true;
  }

  cancel() {
    if (this.draft) this.draft = null;
    else this.anchorIndex = null;
  }

  remove(id: number) { this.comments = this.comments.filter((comment) => comment.id !== id); }

  /** What the draft will be numbered once it is saved. */
  get draftNumber(): number {
    if (!this.draft) return 0;
    const id = this.draft.id ?? Infinity;
    const others = this.comments.filter((comment) => comment.id !== id);
    return inReadingOrder([...others, { ...this.draft, id }]).findIndex((comment) => comment.id === id) + 1;
  }
}
