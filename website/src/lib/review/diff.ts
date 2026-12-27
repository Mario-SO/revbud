export type LineKind = 'unchanged' | 'added' | 'removed';

export interface DiffLine {
  kind: LineKind;
  text: string;
  oldNumber?: number;
  newNumber?: number;
}

export interface ChangedFile {
  path: string;
  isNew: boolean;
  lines: DiffLine[];
}

const kinds: Record<string, LineKind> = { '+': 'added', '-': 'removed', ' ': 'unchanged' };

/** Reads a unified diff. Files with several hunks come out as one run of lines. */
export function parseDiff(diff: string): ChangedFile[] {
  const files: ChangedFile[] = [];
  let oldNumber = 0;
  let newNumber = 0;

  for (const row of diff.split('\n')) {
    const file = files.at(-1);
    const start = /^diff --git a\/.+ b\/(.+)$/.exec(row);
    const hunk = /^@@ -(\d+)(?:,\d+)? \+(\d+)/.exec(row);

    if (start) files.push({ path: start[1], isNew: false, lines: [] });
    else if (hunk) [oldNumber, newNumber] = [Number(hunk[1]), Number(hunk[2])];
    else if (file && row.startsWith('new file mode')) file.isNew = true;
    else if (file && !/^(---|\+\+\+|index) /.test(row) && kinds[row[0]]) {
      const kind = kinds[row[0]];
      file.lines.push({
        kind,
        text: row.slice(1),
        oldNumber: kind === 'added' ? undefined : oldNumber++,
        newNumber: kind === 'removed' ? undefined : newNumber++,
      });
    }
  }
  return files;
}

export const countLines = (file: ChangedFile, kind: LineKind) => file.lines.filter((line) => line.kind === kind).length;
