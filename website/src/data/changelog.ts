export interface Release {
  version: string;
  /** The day it came out, as YYYY-MM-DD. */
  date: string;
  summary: string;
  changes: string[];
}

/** Every public version, the newest first. The app's version is in Config/Shared.xcconfig. */
export const releases: Release[] = [
  {
    version: '0.1.0',
    date: '2026-12-27',
    summary: 'The first version anyone can download.',
    changes: [
      'Read a pull request side by side or in one column, with as many files open in panes as you like.',
      'Mark lines, write a comment, and copy every comment as one prompt for your coding agent.',
      'Post the review to GitHub with a verdict, if you’d rather.',
      'Look again after new commits, and see what happened to the code under each comment.',
      'Open pull requests from the terminal, and lines in your editor.',
      '28 themes, keys that follow Vim, and a short tour to learn them.',
    ],
  },
];

export const newest = releases[0];

export function releasedOn(release: Release): string {
  return new Intl.DateTimeFormat('en-US', { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(release.date));
}
