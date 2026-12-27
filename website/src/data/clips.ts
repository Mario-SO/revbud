import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import panes from './clips/panes.json';
import posting from './clips/posting.json';
import reading from './clips/reading.json';
import review from './clips/review.json';
import secondPass from './clips/second-pass.json';

/** Something done in a recording: when, with which keys, and what it is for. */
export interface Cue { at: number; keys: string[]; text: string }

/** What one take is made of. There is one in a light theme and one in a dark, on the same clock. */
export interface Take { video: string; poster: string; smallPoster: string }

export interface Clip { light: Take; dark: Take; length: number; cues: Cue[]; alt: string }

/** The address carries a hash of the file, so a new take needs no new name. */
function address(file: string): string {
  const hash = createHash('sha256').update(readFileSync(resolve('public/clips', file))).digest('hex').slice(0, 8);
  return `/clips/${file}?${hash}`;
}

const take = (name: string): Take => ({
  video: address(`${name}.mp4`), poster: address(`${name}.webp`), smallPoster: address(`${name}-900.webp`),
});

const clip = (name: string, timing: { length: number; cues: Cue[] }, alt: string): Clip => ({
  ...timing, alt, light: take(`${name}-light`), dark: take(`${name}-dark`),
});

/** Every recording is 1760 by 1100, of the app itself, on an invented pull request. */
export const clips = {
  review: clip('review', review, 'A review in revbud from start to finish: a pull request opens, a loop is marked and commented on, then a line in another file, and both comments are copied as one prompt.'),
  reading: clip('reading', reading, 'A diff in revbud goes from one column to two, shows a whole file, and opens the conversation beside it.'),
  panes: clip('panes', panes, 'The revbud window splits into three panes with a different file in each. One is moved to the left and zoomed.'),
  secondPass: clip('second-pass', secondPass, 'After new commits, one comment in revbud says that its code changed and the other that it did not.'),
  posting: clip('posting', posting, 'A review in revbud is posted to GitHub with a request for changes.'),
};
