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
    version: '0.3.1',
    date: '2026-12-28',
    summary: 'Tabs that drag without the window, and filters for what to open.',
    changes: [
      'Dragging a tab, a file’s header or the top of a divider no longer moves the whole window along.',
      'Where you open a pull request, show only those to review, yours or recent ones, also with ⌘1 to ⌘4.',
      'Choose one repository there, or hide drafts. revbud remembers what you chose.',
      'The disk image shows where to drag revbud to install it.',
    ],
  },
  {
    version: '0.3.0',
    date: '2026-12-28',
    summary: 'Smooth scrolling in very large pull requests, and Settings that make sense.',
    changes: [
      'Very large pull requests scroll smoothly, and take about half the memory.',
      'Moving with the keyboard, saving a comment, folding and going side by side are several times faster in them.',
      'Your line stays where it was when you resize a pane, split it or go side by side.',
      'Check for updates in Settings, and turn the daily check on or off.',
      'Settings are sorted by what you look for: Appearance has the themes, the accent and the font, and Reading shows what each choice does.',
      'Editing a comment goes on at its end, where the first letter used to replace all of it.',
    ],
  },
  {
    version: '0.2.1',
    date: '2026-12-28',
    summary: 'A clearer update button.',
    changes: ['The button that offers a new version shows an up arrow where it had three dots.'],
  },
  {
    version: '0.2.0',
    date: '2026-12-28',
    summary: 'Files in tabs, comments on GitHub in one click, and large pull requests that keep up.',
    changes: [
      'Read files in tabs, if you like: choose it in Settings, under Interface. Drag a tab to a side to split the pane.',
      'Post your comments to GitHub in one click and read on. Approving and asking for changes have a menu beside it.',
      'A comment you posted no longer shows twice, once from revbud and once from GitHub.',
      'Open lines in Neovim inside Rex.',
      'Install the revbud command for the terminal with a button in Settings.',
      'The sidebar slides in and out, however you show or hide it.',
      'The scroll bar moves steadily in long diffs, where it used to jump.',
      'Large pull requests open, colour and scroll faster, and saving a comment writes far less.',
      'revbud asks GitHub for less, so without an account you can open more before its hourly limit.',
    ],
  },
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
