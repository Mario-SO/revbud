/** Tabs and their panels, with the arrow keys between them. Answers with how to choose one. */
export function startTabs(root: HTMLElement) {
  const tabs = [...root.querySelectorAll<HTMLElement>('[role="tab"]')];

  function select(tab: HTMLElement) {
    tabs.forEach((other) => {
      const isSelected = other === tab;
      other.setAttribute('aria-selected', String(isSelected));
      other.tabIndex = isSelected ? 0 : -1;
      document.getElementById(other.getAttribute('aria-controls')!)!.hidden = !isSelected;
    });
  }

  tabs.forEach((tab, index) => {
    tab.addEventListener('click', () => select(tab));
    tab.addEventListener('keydown', (event) => {
      const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
      if (!step) return;
      event.preventDefault();
      const next = tabs.at((index + step) % tabs.length)!;
      select(next);
      next.focus();
    });
  });
  return select;
}
