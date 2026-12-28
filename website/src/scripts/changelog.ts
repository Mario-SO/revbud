import { isFromKey } from './clicks';

/**
 * Every change is a bar in the timeline and a line in the list. Dragging along the bars takes the
 * page to a line, and scrolling the page marks the bar of the line being read.
 */
export function startChangelog(root: HTMLElement) {
  const find = (name: string) => root.querySelector<HTMLElement>(`[data-${name}]`)!;
  const [strip, mark, dock, walking] = ['strip', 'mark', 'dock', 'walking'].map(find);
  const lines = [...root.querySelectorAll<HTMLElement>('[data-change]')];
  // The timeline runs from the oldest to the newest, the page the other way.
  const slots = [...strip.querySelectorAll<HTMLElement>('[data-slot]')].reverse();
  const versions = [...strip.querySelectorAll<HTMLAnchorElement>('[data-version]')];
  /** Reading a version starts at its name, above its first line. */
  const starts = lines.map((line) => (line.previousElementSibling ? line : line.closest<HTMLElement>('[data-release]')!));
  const versionOf = (index: number) => slots[index].closest('a')!;

  let current = -1;
  /** While the page is on its way to a line, the lines it passes are not being read. */
  let isTravelling = false;
  let arrival = 0;
  /** Where the page was left. Until it moves from there, what was chosen stays chosen. */
  let landed: number | undefined;

  // MARK: Places

  const isDocked = () => getComputedStyle(dock).position === 'sticky';

  /** How far down the screen the line being read is: a third of what is left under the strip. */
  function readingLine() {
    const top = isDocked() ? parseFloat(getComputedStyle(dock).top) + dock.offsetHeight : 64;
    return top + Math.min(260, (innerHeight - top) * 0.36);
  }

  function place() {
    const { left, width } = strip.getBoundingClientRect();
    const slot = slots[current].getBoundingClientRect();
    // Clear of the lines between versions, where there is room, and on whole pixels so its edge is sharp.
    const inset = slot.width > 20 ? 3 : 0;
    const start = Math.round(slot.left + inset);
    mark.style.width = `${Math.round(slot.right - inset) - start}px`;
    mark.style.transform = `translateX(${start - left}px)`;
    mark.toggleAttribute('data-placed', true);
    walkTo(slot.left - left + slot.width / 2, width);
  }

  /** The face stands over a place in the timeline, as far as its ends let it. */
  function walkTo(x: number, width = strip.offsetWidth) {
    const half = walking.offsetWidth / 2;
    walking.style.translate = `${Math.min(width - half * 2, Math.max(0, x - half))}px`;
    walking.toggleAttribute('data-placed', true);
  }

  // MARK: Choosing a line

  function choose(index: number) {
    if (index === current) return;
    lines[current]?.removeAttribute('data-current');
    current = index;
    lines[current].setAttribute('data-current', '');
    versions.forEach((version) => {
      const isCurrent = version === versionOf(current);
      version.ariaCurrent = isCurrent ? 'location' : null;
      version.tabIndex = isCurrent ? 0 : -1;
    });
    place();
  }

  function goTo(index: number, isSmooth = false) {
    choose(index);
    // What came in is the line to read, and the one that went is above it.
    const distance = lines[index].getBoundingClientRect().top - readingLine();
    const from = scrollY;
    const to = Math.min(document.documentElement.scrollHeight - innerHeight, Math.max(0, from + distance));
    landed = to;
    clearTimeout(arrival);
    isTravelling = isSmooth && Math.abs(to - from) > 1;
    // Not every browser says when a scroll ends.
    if (isTravelling) arrival = window.setTimeout(arrive, 1200);
    scrollTo({ top: to, behavior: isSmooth ? 'auto' : 'instant' });
    if (!isTravelling) landed = scrollY;
  }

  function arrive() {
    clearTimeout(arrival);
    if (isTravelling) landed = scrollY;
    isTravelling = false;
  }

  /** Safari allows a hundred of these in ten seconds, so a drag writes only where it ends. */
  function writeAddress() {
    const { hash } = versionOf(current);
    if (hash !== location.hash) history.replaceState(history.state, '', hash);
  }

  // MARK: The timeline

  function nearest(x: number) {
    const distances = slots.map((slot) => {
      const { left, width } = slot.getBoundingClientRect();
      return Math.abs(x - left - width / 2);
    });
    return distances.indexOf(Math.min(...distances));
  }

  /** The pointer that is down. A finger may be scrolling the page, until it goes sideways. */
  let drag: { id: number; x: number; slack: number; isMoving: boolean } | null = null;

  strip.addEventListener('pointerdown', (event) => {
    if (drag || event.button !== 0) return;
    event.preventDefault();
    drag = { id: event.pointerId, x: event.clientX, slack: event.pointerType === 'mouse' ? 3 : 10, isMoving: false };
    strip.setPointerCapture(event.pointerId);
  });
  strip.addEventListener('pointermove', (event) => {
    if (drag?.id !== event.pointerId) {
      if (!drag && event.pointerType === 'mouse') walkTo(event.clientX - strip.getBoundingClientRect().left);
      return;
    }
    drag.isMoving ||= Math.abs(event.clientX - drag.x) > drag.slack;
    if (!drag.isMoving) return;
    const index = nearest(event.clientX);
    if (index === current) return;
    if (isDocked()) goTo(index);
    else choose(index);
  });
  strip.addEventListener('pointerup', (event) => {
    if (drag?.id !== event.pointerId) return;
    if (!drag.isMoving) goTo(nearest(event.clientX), true);
    else if (!isDocked()) goTo(current, true);
    drag = null;
    writeAddress();
  });
  strip.addEventListener('pointercancel', () => { drag = null; });
  strip.addEventListener('pointerleave', () => { if (!drag) place(); });

  // The pointer has chosen by now. Return on a version has not.
  strip.addEventListener('click', (event) => {
    event.preventDefault();
    const version = (event.target as HTMLElement).closest('a');
    if (!version || !isFromKey(event)) return;
    goTo(slots.findIndex((slot) => version.contains(slot)));
    writeAddress();
  });

  // MARK: Keys

  document.addEventListener('keydown', (event) => {
    if (event.metaKey || event.ctrlKey || event.altKey) return;
    const isInStrip = strip.contains(event.target as Node);
    const step = { j: 1, k: -1, ...(isInStrip && { ArrowLeft: 1, ArrowRight: -1 }) }[event.key];
    if (!step) return;
    event.preventDefault();
    goTo(Math.min(lines.length - 1, Math.max(0, current + step)));
    if (isInStrip) versionOf(current).focus({ preventScroll: true });
    // Held down, a key would write too often too.
    if (!event.repeat) writeAddress();
  });

  // MARK: Reading

  let frame = 0;
  function noticeReading() {
    frame = 0;
    if (drag || isTravelling || (landed !== undefined && Math.abs(scrollY - landed) < 2)) return;
    landed = undefined;
    // The last lines can't come up to where one reads, so near the end that goes down to meet them.
    const line = readingLine();
    const left = document.documentElement.scrollHeight - innerHeight - scrollY;
    const reach = line + Math.max(0, innerHeight - line - left) + 2;
    choose(Math.max(0, starts.findLastIndex((start) => start.getBoundingClientRect().top <= reach)));
  }
  addEventListener('scroll', () => { frame ||= requestAnimationFrame(noticeReading); }, { passive: true });
  addEventListener('scrollend', arrive);
  // Whoever takes over the scroll goes where they want.
  for (const name of ['wheel', 'touchmove']) addEventListener(name, () => { if (isTravelling) { isTravelling = false; landed = undefined; } }, { passive: true });

  walking.toggleAttribute('data-instant', true);
  choose(0);
  noticeReading();
  requestAnimationFrame(() => walking.removeAttribute('data-instant'));
  new ResizeObserver(() => { landed = undefined; place(); }).observe(strip);
}
