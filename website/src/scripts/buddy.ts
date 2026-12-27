import { isStill, pull, type Spring } from '../lib/spring';

/** How far the eyes and the smile move, in the units of the drawing. The smile follows less, which gives the face depth. */
const reach = { eyes: { x: 44, y: 36 }, smile: { x: 22, y: 18 } };

interface Face { root: SVGElement; eyes: SVGElement; smile: SVGElement; x: Spring; y: Spring }

let isLooking = false;

/** Every face on the page looks at the pointer, or at the last tap. With less motion they look ahead. */
export function startLooking() {
  if (isLooking || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  isLooking = true;
  const faces: Face[] = [...document.querySelectorAll<SVGElement>('[data-buddy]')].map((root) => ({
    root, eyes: root.querySelector('.eyes')!, smile: root.querySelector('.smile')!,
    x: { value: 0, speed: 0 }, y: { value: 0, speed: 0 },
  }));
  let pointer: { x: number; y: number } | null = null;
  let frame = 0;
  let last = 0;

  function look(now: number) {
    const seconds = (now - last) / 1000;
    last = now;
    // Every place is read before anything moves.
    const targets = faces.map(({ root }) => directionFrom(root.getBoundingClientRect()));
    let isMoving = false;
    faces.forEach((face, index) => {
      const target = targets[index];
      if (!target || (isStill(face.x, target.x) && isStill(face.y, target.y))) return;
      isMoving = true;
      face.x = pull(face.x, target.x, seconds);
      face.y = pull(face.y, target.y, seconds);
      for (const part of ['eyes', 'smile'] as const) {
        face[part].style.transform = `translate(${face.x.value * reach[part].x}px, ${face.y.value * reach[part].y}px)`;
      }
    });
    frame = isMoving ? requestAnimationFrame(look) : 0;
  }

  /** Where to look from here, no further than 1 each way. Nil for a face that is out of sight. */
  function directionFrom(box: DOMRect) {
    if (box.bottom < 0 || box.top > innerHeight) return null;
    if (!pointer) return { x: 0, y: 0 };
    const x = pointer.x - (box.left + box.width / 2);
    const y = pointer.y - (box.top + box.height * 0.4);
    const far = Math.max(Math.hypot(x, y), 240);
    return { x: x / far, y: y / far };
  }

  function wake() {
    if (frame) return;
    last = performance.now();
    frame = requestAnimationFrame(look);
  }
  const follow = ({ clientX, clientY }: PointerEvent) => { pointer = { x: clientX, y: clientY }; wake(); };

  document.addEventListener('pointermove', follow, { passive: true });
  document.addEventListener('pointerdown', follow, { passive: true });
  document.addEventListener('scroll', wake, { passive: true });
  document.documentElement.addEventListener('pointerleave', () => { pointer = null; wake(); });
}
