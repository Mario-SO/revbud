import { createCssVariablesTheme, createHighlighter } from 'shiki';
import type { ChangedFile } from '../lib/review/diff';

/** Shiki's few token names, in the colours the app's palettes have for them. */
const colors: Record<string, string> = {
  'token-constant': 'constant',
  'token-string': 'string',
  'token-string-expression': 'string',
  'token-comment': 'comment',
  'token-keyword': 'keyword',
  'token-parameter': 'property',
  'token-function': 'function',
  'token-punctuation': 'punctuation',
};

const theme = createCssVariablesTheme({ name: 'palette', variablePrefix: '--' });
const highlighter = await createHighlighter({ themes: [theme], langs: ['typescript'] });

export interface Token { text: string; role?: string }

/**
 * The tokens of every line. The old and the new side are read as two files, or
 * a removed line would change how the lines after it are understood.
 */
export function highlight(file: ChangedFile): Token[][] {
  const read = (lines: number[]) => {
    const code = lines.map((line) => file.lines[line].text).join('\n');
    const { tokens } = highlighter.codeToTokens(code, { lang: 'typescript', theme: 'palette' });
    return new Map(lines.map((line, index) => [line, tokens[index] ?? []]));
  };
  const indices = file.lines.map((_, index) => index);
  const before = read(indices.filter((line) => file.lines[line].kind !== 'added'));
  const after = read(indices.filter((line) => file.lines[line].kind !== 'removed'));

  return indices.map((line) =>
    (after.get(line) ?? before.get(line) ?? []).map(({ content, color }) => ({
      text: content, role: colors[/^var\(--(.+)\)$/.exec(color ?? '')?.[1] ?? ''],
    })));
}
