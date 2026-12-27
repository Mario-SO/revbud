import source from '../../../Core/Sources/Reading/Domain/KeyBinding.swift?raw';
import { readKeyBindings } from '../lib/swift';

const bindings = readKeyBindings(source);

export const keyGroups = [...new Set(bindings.map((binding) => binding.group))].map((name) => ({
  name, bindings: bindings.filter((binding) => binding.group === name),
}));

export const keyCount = bindings.length;
