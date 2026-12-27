import { isFromKey } from './clicks';

/** Every key, over the page, with a field to find one. Gives back what opens it. */
export function startKeyList(dialog: HTMLDialogElement) {
  const field = dialog.querySelector<HTMLInputElement>('[data-find-key]')!;
  const list = dialog.querySelector<HTMLElement>('[data-groups]')!;
  const bindings = [...dialog.querySelectorAll<HTMLElement>('[data-words]')];

  function find(words: string) {
    const isShown = ({ dataset }: HTMLElement) => dataset.exact!.startsWith(words) || dataset.words!.includes(words.toLowerCase());
    bindings.forEach((binding) => { binding.hidden = !isShown(binding); });
    list.querySelectorAll('section').forEach((group) => { group.hidden = !group.querySelector('[data-words]:not([hidden])'); });
    list.querySelector<HTMLElement>('[data-no-key]')!.hidden = bindings.some((binding) => !binding.hidden);
    list.scrollTop = 0;
  }

  const close = (isKey: boolean) => {
    dialog.toggleAttribute('data-instant', isKey);
    dialog.close();
  };

  field.addEventListener('input', () => find(field.value.trim()));
  dialog.querySelector('[data-close]')!.addEventListener('click', (event) => close(isFromKey(event as MouseEvent)));
  // Escape, which closes it by itself.
  dialog.addEventListener('cancel', () => dialog.toggleAttribute('data-instant', true));
  // The dialog itself is only hit outside of what it holds.
  dialog.addEventListener('click', (event) => { if (event.target === dialog) close(false); });

  // Nor does the page behind it scroll.
  dialog.addEventListener('wheel', (event) => { if (event.target === dialog) event.preventDefault(); }, { passive: false });

  return (event?: Event) => {
    dialog.toggleAttribute('data-instant', !(event instanceof MouseEvent) || isFromKey(event));
    field.value = '';
    find('');
    dialog.showModal();
    // A finger would get the keyboard over half of the list.
    if (matchMedia('(pointer: fine)').matches) field.focus();
  };
}
