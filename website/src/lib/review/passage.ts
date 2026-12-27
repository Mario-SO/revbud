import type { ChangedFile, DiffLine } from './diff';

/** The lines of one file that a comment is about, from the first row to the last. */
export interface Passage {
  file: number;
  first: number;
  last: number;
}

const linesOf = (files: ChangedFile[], passage: Passage) => files[passage.file].lines.slice(passage.first, passage.last + 1);

function range(numbers: (number | undefined)[]): [number, number] | null {
  const known = numbers.filter((number) => number !== undefined);
  return known.length ? [known[0], known.at(-1)!] : null;
}

const newNumbers = (lines: DiffLine[]) => range(lines.map((line) => line.newNumber));
const removedNumbers = (lines: DiffLine[]) => range(lines.filter((line) => line.kind === 'removed').map((line) => line.oldNumber));

/** "Lines 9–13", or "Removed line 7" when the code is only on the old side. */
export function lineLabel(files: ChangedFile[], passage: Passage): string {
  const lines = linesOf(files, passage);
  const added = newNumbers(lines);
  const [first, last] = added ?? removedNumbers(lines) ?? [0, 0];
  const words = first === last ? `line ${first}` : `lines ${first}–${last}`;
  return added ? words[0].toUpperCase() + words.slice(1) : `Removed ${words}`;
}

/** "src/deliver.ts:9-13 and removed lines 7-8", as the app writes it in a prompt. */
export function location(files: ChangedFile[], passage: Passage): string {
  const { path } = files[passage.file];
  const lines = linesOf(files, passage);
  const dashed = ([first, last]: [number, number]) => (first === last ? `${first}` : `${first}-${last}`);
  const added = newNumbers(lines);
  const gone = removedNumbers(lines);
  const removed = gone && `removed line${gone[0] === gone[1] ? '' : 's'} ${dashed(gone)}`;
  if (added) return `${path}:${dashed(added)}${removed ? ` and ${removed}` : ''}`;
  return removed ? `${path}, ${removed}` : path;
}

const markers = { unchanged: ' ', added: '+', removed: '-' };

/** The code in a fence. With removed lines in it, it reads as a diff. */
export function quotation(files: ChangedFile[], passage: Passage): string {
  const lines = linesOf(files, passage);
  const isDiff = lines.some((line) => line.kind === 'removed');
  const code = lines.map((line) => (isDiff ? markers[line.kind] : '') + line.text).join('\n');
  const longest = Math.max(0, ...(code.match(/`+/g) ?? []).map((run) => run.length));
  const fence = '`'.repeat(Math.max(3, longest + 1));
  return `${fence}${isDiff ? 'diff' : ''}\n${code}\n${fence}`;
}
