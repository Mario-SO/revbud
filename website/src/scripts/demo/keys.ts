/** Listens for keys, and for two pressed one after the other such as `]c`. `after` runs once one did something. */
export function readKeys(element: HTMLElement, actions: Record<string, () => void>, after: () => void) {
  let first = '';
  let forget = 0;

  element.addEventListener('keydown', (event) => {
    if (event.target !== element || event.metaKey || event.ctrlKey || event.altKey) return;
    if (event.key === 'Shift') return;
    const keys = first + event.key;
    clearTimeout(forget);
    first = '';

    const action = actions[keys] ?? actions[event.key];
    if (action) {
      event.preventDefault();
      action();
      after();
    } else if (Object.keys(actions).some((name) => name.length === 2 && name[0] === event.key)) {
      event.preventDefault();
      first = event.key;
      forget = window.setTimeout(() => { first = ''; }, 1000);
    }
  });
}
