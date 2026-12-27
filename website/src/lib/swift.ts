/**
 * Reads what the site shows from the app's own Swift source, so that neither the
 * keys nor the sample pull request can say something here that the app doesn't.
 */

export interface KeyBinding {
  /** As the app writes them: `gg`, `]c` or `⌃w v`. */
  keys: string;
  title: string;
  group: string;
}

/** The entries of `KeyBinding.all`, in its order. */
export function readKeyBindings(source: string): KeyBinding[] {
  const names = new Map([...source.matchAll(/case (\w+) = "([^"]+)"/g)].map(([, name, title]) => [name, title]));
  return [...source.matchAll(/KeyBinding\("([^"]+)", "([^"]+)", \.(\w+),/g)].map(([, keys, title, group]) => ({
    keys, title, group: names.get(group) ?? group,
  }));
}

/** One pressed key after another, with Control as part of the key: `⌃w v` is `⌃W` and `v`. */
export function keystrokes(keys: string): string[] {
  return keys.match(/⌃\S|\S/g)?.map((key) => (key.startsWith('⌃') ? key.toUpperCase() : key)) ?? [];
}

export interface Sample {
  owner: string;
  repository: string;
  number: number;
  title: string;
  branch: string;
  revision: string;
  comment: string;
  /** The file with the mistake, and the lines it is on. */
  path: string;
  lines: [first: number, last: number];
  diff: string;
}

/** The pull request that comes with the app's welcome tour. */
export function readSample(source: string): Sample {
  const find = (pattern: RegExp): string[] => {
    const match = pattern.exec(source);
    if (!match) throw new Error(`SamplePullRequest.swift no longer matches ${pattern}`);
    return match.slice(1);
  };
  const [owner, repository, number] = find(/owner: "([^"]+)", repository: "([^"]+)", number: (\d+)/);
  const [branch, revision] = find(/head: Branch\(name: "([^"]+)", revision: Revision\("([^"]+)"\)/);
  const [first, last] = find(/static let loop = (\d+)\.\.\.(\d+)/);
  const [indented] = find(/diff = """\n([\s\S]*?)\n +"""/);
  return {
    owner, repository, branch, revision,
    number: Number(number),
    title: find(/title: "([^"]+)"/)[0],
    comment: find(/static let comment = "([^"]+)"/)[0],
    path: find(/static let loopPath = "([^"]+)"/)[0],
    lines: [Number(first), Number(last)],
    diff: indented.replace(/^ {8}/gm, '').replaceAll('\\u{20}', ' '),
  };
}
