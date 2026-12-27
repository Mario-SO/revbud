/** One number that is pulled to a target, and keeps its speed when the target moves. */
export interface Spring { value: number; speed: number }

/** Settles in about half a second and goes a little past, as eyes do. */
const stiffness = 170;
const damping = 18;

/** Moves a spring on by some seconds. A long pause counts as one short frame, so nothing jumps. */
export function pull({ value, speed }: Spring, target: number, seconds: number): Spring {
  const time = Math.min(seconds, 1 / 30);
  const faster = speed + ((target - value) * stiffness - speed * damping) * time;
  return { value: value + faster * time, speed: faster };
}

export const isStill = ({ value, speed }: Spring, target: number) =>
  Math.abs(target - value) < 0.001 && Math.abs(speed) < 0.01;
