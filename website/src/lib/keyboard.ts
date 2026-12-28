import { keystrokes, type KeyBinding } from './swift';

/** Two characters on one cap: with Shift, and without. */
const shifted: Record<string, string> = { '?': '/' };

/** The cap to press for a keystroke: `⌃W` is on `w`, `G` on `g` and `?` on `/`. */
export function capOf(stroke: string): string {
  const key = stroke.replace('⌃', '');
  return shifted[key] ?? key.toLowerCase();
}

/** Whether a keystroke takes Shift, as `G` and `?` do. */
export const takesShift = (stroke: string) => !stroke.startsWith('⌃') && stroke !== capOf(stroke);

/** What a cap types with the modifiers held. */
export function strokeOf(cap: string, held: { control: boolean; shift: boolean }): string {
  if (held.control) return `⌃${cap.toUpperCase()}`;
  if (!held.shift) return cap;
  return Object.keys(shifted).find((key) => shifted[key] === cap) ?? cap.toUpperCase();
}

const startsWith = (strokes: string[], typed: string[]) => typed.every((stroke, index) => strokes[index] === stroke);

/** The bindings that begin with what was typed. */
export function matching(bindings: KeyBinding[], typed: string[]): KeyBinding[] {
  return typed.length ? bindings.filter(({ keys }) => startsWith(keystrokes(keys), typed)) : [];
}

/** What is typed after one more keystroke. One that leads nowhere starts over. */
export function typedAfter(bindings: KeyBinding[], typed: string[], stroke: string): string[] {
  return [[...typed, stroke], [stroke]].find((next) => matching(bindings, next).length > 0) ?? [];
}
