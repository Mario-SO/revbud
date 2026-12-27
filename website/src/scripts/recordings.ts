import { shownSide, onPaletteChange } from './theme';

const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');
const started = new WeakSet<HTMLElement>();

/** Plays each recording while it is in view, until someone pauses it, in the light or the dark take. */
export function startRecordings() {
  document.querySelectorAll<HTMLElement>('[data-recording]').forEach((root) => {
    if (started.has(root)) return;
    started.add(root);
    follow(root);
  });
}

function follow(root: HTMLElement) {
  const [light, dark] = root.querySelectorAll('video');
  const darkPicture = root.querySelector<HTMLSourceElement>('[data-dark-picture]')!;
  const button = root.querySelector<HTMLButtonElement>('[data-play]')!;
  const cues = [...root.querySelectorAll<HTMLElement>('[data-at]')];
  /** The take that fits the page now. The other may still be on screen while this one loads. */
  let video = shownSide() === 'dark' ? dark : light;
  let isWanted = !reducesMotion.matches;
  let isInView = false;

  const update = () => {
    if (isWanted && isInView) void video.play().catch(() => {});
    else video.pause();
  };

  button.addEventListener('click', () => {
    isWanted = video.paused;
    update();
  });

  // These events don't bubble, so they are caught on their way down.
  const on = (names: string[], act: () => void) => names.forEach((name) =>
    root.addEventListener(name, ({ target }) => { if (target === video) act(); }, true));

  on(['play', 'pause'], () => {
    root.toggleAttribute('data-playing', !video.paused);
    button.setAttribute('aria-label', video.paused ? 'Play the recording' : 'Pause the recording');
  });
  on(['timeupdate'], () => {
    const current = cues.findLast((cue) => Number(cue.dataset.at) <= video.currentTime + 0.15) ?? cues[0];
    cues.forEach((cue) => cue.classList.toggle('current', cue === current));
  });
  // Only once there is a picture, or the window would be empty for a moment.
  on(['playing', 'seeked'], () => {
    const other = video === light ? dark : light;
    video.setAttribute('data-shown', '');
    other.removeAttribute('data-shown');
    other.pause();
  });

  onPaletteChange(() => {
    darkPicture.media = shownSide() === 'dark' ? 'all' : 'not all';
    const other = video;
    video = shownSide() === 'dark' ? dark : light;
    if (video === other || !other.hasAttribute('data-shown')) return;
    // Both takes keep the same time, so this one goes on where the other is.
    const catchUp = () => { video.currentTime = other.currentTime; };
    if (video.readyState) catchUp();
    else {
      video.addEventListener('loadedmetadata', catchUp, { once: true });
      video.preload = 'auto';
      video.load();
    }
    if (!isInView) other.removeAttribute('data-shown');
    update();
  });

  new IntersectionObserver(([entry]) => {
    // One that comes back into view, such as a chapter of the tour, starts over.
    if (entry.isIntersecting && !isInView && video.currentTime > 0 && root.closest('[data-chapter]')) video.currentTime = 0;
    isInView = entry.isIntersecting;
    update();
  }, { threshold: 0.35 }).observe(root);
}
