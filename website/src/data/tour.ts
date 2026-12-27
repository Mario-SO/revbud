import { clips } from './clips';

export const chapters = [
  {
    id: 'reading', title: 'Read more than the changes', clip: clips.reading,
    text: 'Side by side or in one column. Open the lines around a change, or the whole file, and hide changes that are only whitespace. The description, the checks and what others said are one key away.',
  },
  {
    id: 'panes', title: 'Keep the test beside the code', clip: clips.panes,
    text: 'Split the window as often as you like, with a file in each pane. Drag panes around, or arrange them with the keys Vim has for it.',
  },
  {
    id: 'second-pass', title: 'Look again after new commits', clip: clips.secondPass,
    text: 'Each comment says what happened to the code it is about: changed, not changed, or worth checking by hand. revbud never claims that something is fixed.',
  },
  {
    id: 'posting', title: 'Or post it to GitHub', clip: clips.posting,
    text: 'One click puts your comments under the lines they are about, and you read on. Approve or ask for changes when you are done. Nothing is sent before you press the button, and you can turn posting off so that revbud only reads.',
  },
];
