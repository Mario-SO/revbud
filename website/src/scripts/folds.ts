const reducesMotion = matchMedia('(prefers-reduced-motion: reduce)');

/** A taller answer gets a softer spring, so it has a little longer to travel. Critically damped: it never overshoots. */
const stiffness = (height: number) => Math.max(20, 30 - height * 0.008);
/** Leaving is quicker than arriving. */
const closeFaster = 1.25;
/** Integration step, in seconds. */
const step = 0.004;

/**
 * Opens and closes each `<details>` in a `[data-folds]` list with the height of what follows its summary.
 * It is a spring because rows are clicked again halfway: it slows, turns and goes back, where a timed curve would jump.
 * Without this script the rows still work, at once.
 */
export function startFolds() {
  document.querySelectorAll<HTMLDetailsElement>('[data-folds] details').forEach(follow);
}

function follow(row: HTMLDetailsElement) {
  const summary = row.querySelector('summary')!;
  const panel = summary.nextElementSibling as HTMLElement;
  /** How open the panel is, from 0 to 1, how fast that changes, and where it is going. */
  let at = 0;
  let speed = 0;
  let target = 0;
  let full = 0;
  let last = 0;
  let frame = 0;

  /** Ends the motion where it was going. */
  const settle = () => {
    cancelAnimationFrame(frame);
    frame = 0;
    speed = 0;
    if (row.classList.contains('closing')) row.open = false;
    row.classList.remove('closing');
    panel.style.height = '';
    panel.style.opacity = '';
  };

  const draw = () => {
    const shown = Math.min(1, Math.max(0, at));
    panel.style.height = `${shown * full}px`;
    panel.style.opacity = String(shown);
  };

  const tick = (now: number) => {
    // A long gap, such as a tab in the background, counts as one ordinary frame.
    let left = Math.min(0.032, Math.max(0, now - last) / 1000);
    last = now;
    const pull = stiffness(full) * (target ? 1 : closeFaster);
    while (left > 0) {
      const time = Math.min(step, left);
      speed += (pull * pull * (target - at) - 2 * pull * speed) * time;
      at += speed * time;
      left -= time;
    }
    if (Math.abs(target - at) < 0.002 && Math.abs(speed) < 0.05) return settle();
    draw();
    frame = requestAnimationFrame(tick);
  };

  summary.addEventListener('click', (event) => {
    // From the keyboard (detail 0) it opens at once. Settled first, so the element's own toggle starts from the right state.
    if (event.detail === 0) return settle();
    event.preventDefault();
    const isOpening = !row.open || row.classList.contains('closing');

    if (reducesMotion.matches) {
      settle();
      row.open = isOpening;
      if (isOpening) panel.animate({ opacity: [0, 1] }, { duration: 150, easing: 'ease' });
      return;
    }

    target = isOpening ? 1 : 0;
    row.classList.toggle('closing', !isOpening);
    // Already moving: only the target changed, and the spring turns around.
    if (frame) return;

    row.open = true;
    full = panel.scrollHeight;
    at = isOpening ? 0 : 1;
    speed = 0;
    draw();
    last = performance.now();
    frame = requestAnimationFrame(tick);
  });
}
