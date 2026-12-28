import { expect, test } from 'bun:test';
import { capOf, matching, strokeOf, takesShift, typedAfter } from '../src/lib/keyboard';

const binding = (keys: string) => ({ keys, title: keys, group: 'Any' });
const bindings = ['c', 'C', ']c', ']f', '⌃w v', '?'].map(binding);
const held = { control: false, shift: false };

test('finds the cap of a keystroke', () => {
  expect(['⌃W', 'G', '?', ']'].map(capOf)).toEqual(['w', 'g', '/', ']']);
});

test('types what the held keys make of a cap', () => {
  expect(strokeOf('w', { ...held, control: true })).toBe('⌃W');
  expect(strokeOf('c', { ...held, shift: true })).toBe('C');
  expect(strokeOf('/', { ...held, shift: true })).toBe('?');
});

test('knows which keystrokes take Shift', () => {
  expect(['G', '?', 'g', ']', '⌃W'].map(takesShift)).toEqual([true, true, false, false, false]);
});

test('shows what can follow the first key', () => {
  expect(matching(bindings, typedAfter(bindings, [], ']')).map(({ keys }) => keys)).toEqual([']c', ']f']);
  expect(typedAfter(bindings, ['⌃W'], 'v')).toEqual(['⌃W', 'v']);
});

test('a key that leads nowhere starts over', () => {
  expect(typedAfter(bindings, [']'], '?')).toEqual(['?']);
  expect(typedAfter(bindings, [']'], 'x')).toEqual([]);
});
