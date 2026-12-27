import { startTabs } from './tabs';

/** Plays the chapters one after the other, and shows under each how far it is. */
export function startTour(root: HTMLElement) {
  const select = startTabs(root);
  const tabs = [...root.querySelectorAll<HTMLElement>('[role="tab"]')];
  const showsAll = matchMedia('(max-width: 720px)');
  const tabOf = (video: HTMLVideoElement) =>
    tabs.findIndex((tab) => tab.getAttribute('aria-controls') === video.closest('[data-chapter]')!.id);

  // Neither event bubbles, so both are caught on their way down.
  root.addEventListener('timeupdate', ({ target }) => {
    const video = target as HTMLVideoElement;
    const index = tabOf(video);
    tabs.forEach((tab, other) => tab.style.setProperty('--progress', String(other === index ? video.currentTime / video.duration || 0 : 0)));
  }, true);
  root.addEventListener('ended', ({ target }) => {
    const video = target as HTMLVideoElement;
    if (showsAll.matches) void video.play();
    else select(tabs[(tabOf(video) + 1) % tabs.length]);
  }, true);
}
