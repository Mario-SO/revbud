/** A line that is new, or one that took the place of what was wrong before. */
export type Change = string | { was: string; now: string };

export interface Release {
  version: string;
  /** The day it came out, as YYYY-MM-DD. */
  date: string;
  summary: string;
  changes: Change[];
}

/** Every public version, the newest first. The app's version is in Config/Shared.xcconfig. */
export const releases: Release[] = [
  {
    version: '0.4.1',
    date: '2026-12-29',
    summary: 'Buttons that take the first click, and a clearer conversation.',
    changes: [
      {
        was: 'Icon buttons only took a click right on the icon, though more of them lit up.',
        now: 'All that lights up can be clicked.',
      },
      {
        was: 'Showing more lines right after scrolling did nothing, and marked a line instead.',
        now: 'The first click shows them.',
      },
      'The conversation starts with the title, the author and the size of the pull request, and then its description.',
      'Descriptions and comments have larger headings and more room between their lines.',
      'Checks are one line that says how they stand, until you open it.',
      'Hide comments from bots, or see the newest first. revbud remembers what you chose.',
    ],
  },
  {
    version: '0.4.0',
    date: '2026-12-29',
    summary: 'A conversation that is easy to read, and a diff that stays clean.',
    changes: [
      'Comments from GitHub are cards, with the picture of who wrote them and whether they approved.',
      'Code in a comment has its colours, its language and a button to copy it.',
      'Notes, tips and warnings stand out as they do on GitHub.',
      'Fold any section of the conversation with a click on its title.',
      {
        was: 'When a pane got wider, leftovers of other lines could stay at its right edge.',
        now: 'All of the diff is painted again, and nothing stays behind.',
      },
      {
        was: 'Long words in a table made its rows lie over each other.',
        now: 'Rows are as tall as they need, and a wide table scrolls sideways.',
      },
      {
        was: 'Moving on to new commits could lose a comment on lines outside the diff.',
        now: 'revbud reads the whole file first, and says so when it can’t.',
      },
      {
        was: 'A comment you edited while it was being posted counted as posted.',
        now: 'Your edit stays, ready to post.',
      },
    ],
  },
  {
    version: '0.3.2',
    date: '2026-12-28',
    summary: 'More of the themes people know, and many more light ones.',
    changes: [
      'Thirteen new themes, nine of them light: VS Code Light, Quiet Light, Alucard, Material Lighter, Noctis Lux, Eva Light, Min Light, Bluloco Light and Kanagawa Lotus.',
      'The new dark ones are VS Code Dark, Material, SynthWave ’84 and Andromeda.',
      {
        was: 'Everforest, Rosé Pine, Ayu Mirage, Palenight and Light Owl were among the themes.',
        now: 'They made room for better-known ones. If you used one of them, you now have Graphite or GitHub Light.',
      },
    ],
  },
  {
    version: '0.3.1',
    date: '2026-12-28',
    summary: 'Tabs that drag without the window, and filters for what to open.',
    changes: [
      {
        was: 'Dragging a tab, a file’s header or the top of a divider moved the whole window along.',
        now: 'Drag any of them, and the window stays where it is.',
      },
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
      {
        was: 'The first letter you typed into a comment to edit it replaced all of it.',
        now: 'Editing a comment goes on at its end.',
      },
    ],
  },
  {
    version: '0.2.1',
    date: '2026-12-28',
    summary: 'A clearer update button.',
    changes: [
      { was: 'The button that offers a new version had three dots.', now: 'It shows an up arrow.' },
    ],
  },
  {
    version: '0.2.0',
    date: '2026-12-28',
    summary: 'Files in tabs, comments on GitHub in one click, and large pull requests that keep up.',
    changes: [
      'Read files in tabs, if you like: choose it in Settings, under Interface. Drag a tab to a side to split the pane.',
      'Post your comments to GitHub in one click and read on. Approving and asking for changes have a menu beside it.',
      {
        was: 'A comment you posted showed twice, once from revbud and once from GitHub.',
        now: 'It shows once.',
      },
      'Open lines in Neovim inside Rex.',
      'Install the revbud command for the terminal with a button in Settings.',
      'The sidebar slides in and out, however you show or hide it.',
      { was: 'The scroll bar jumped in long diffs.', now: 'It moves steadily.' },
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

export function releasedOn({ date }: Pick<Release, 'date'>): string {
  return new Intl.DateTimeFormat('en-US', { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(date));
}
