import { expect, test } from 'bun:test';
import { isStill, pull, type Spring } from '../src/lib/spring';

function settle(spring: Spring, target: number, framesASecond: number) {
  const path = [];
  while (!isStill(spring, target) && path.length < 1000) path.push(spring = pull(spring, target, 1 / framesASecond));
  return path;
}

test.each([60, 120])('a spring gets there within a second at %i frames a second, going a little past', (rate) => {
  const path = settle({ value: 0, speed: 0 }, 1, rate);
  expect(path.length / rate).toBeLessThan(1);
  const furthest = Math.max(...path.map(({ value }) => value));
  expect(furthest).toBeGreaterThan(1.005);
  expect(furthest).toBeLessThan(1.1);
});

test('it keeps its speed when the target turns around', () => {
  let spring: Spring = { value: 0, speed: 0 };
  for (let frame = 0; frame < 6; frame += 1) spring = pull(spring, 1, 1 / 60);
  const next = pull(spring, -1, 1 / 60);
  expect(spring.speed).toBeGreaterThan(0);
  expect(next.value).toBeGreaterThan(spring.value - 0.01);
});

test('a tab that was away for a minute doesn’t throw it off', () => {
  expect(Math.abs(pull({ value: 0, speed: 0 }, 1, 60).value)).toBeLessThan(1);
});
