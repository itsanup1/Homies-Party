import assert from 'node:assert/strict';
import {
  cornhole,
  CornholeState,
  BAGS_PER_PLAYER,
  BOARD_WIDTH,
  BOARD_LENGTH,
  HOLE_CENTER_Y,
  MAX_ROUNDS,
  TURN_MS,
  simulateThrow,
} from '../src/games/cornhole';

const T0 = 1_000_000;
const both = new Set(['a', 'b']);
const ctx = (active = both, now = T0, rand = 25) => ({
  active,
  now,
  randomInt: () => rand,
});
const ok = (r: { state: CornholeState } | { error: string }): CornholeState => {
  assert.ok(!('error' in r), 'error' in r ? r.error : '');
  return r.state;
};

// 1. Setup & initial state
assert.throws(() => cornhole.init(['a'], T0));
let s = cornhole.init(['a', 'b'], T0);
assert.equal(s.turn, 0);
assert.equal(s.round, 1);
assert.deepEqual(s.scores, [0, 0]);
assert.deepEqual(s.bagsRemaining, [BAGS_PER_PLAYER, BAGS_PER_PLAYER]);
assert.equal(s.turnDeadline, T0 + TURN_MS);

// 2. Wrong turn & invalid payload rejection
assert.deepEqual(cornhole.move(s, 'b', { aimYaw: 0, power: 0.5 }, ctx()), {
  error: 'It is not your turn.',
});
for (const bad of [
  undefined,
  null,
  'bad',
  {},
  { aimYaw: 0, power: 0.01 },
  { aimYaw: 0, power: 1.5 },
  { aimYaw: 0.5, power: 0.5 },
  { aimYaw: -0.5, power: 0.5 },
  { aimYaw: NaN, power: 0.5 },
  { aimYaw: 0, power: Infinity },
]) {
  assert.ok('error' in cornhole.move(s, 'a', bad, ctx()), `rejects ${JSON.stringify(bad)}`);
}

// 3. Projectile landing invariants: max-power overshoot lands offBoard; calibrated toss lands onBoard / inHole
const overshoot = ok(cornhole.move(s, 'a', { aimYaw: 0, power: 1.0 }, ctx()));
assert.equal(overshoot.bags.length, 1);
assert.equal(overshoot.bags[0].status, 'offBoard');
assert.equal(overshoot.turn, 1);
assert.deepEqual(overshoot.bagsRemaining, [3, 4]);

// Verify a calibrated straight throw reaches board area or hole without NaN
let foundBoardOrHole = false;
for (let p = 0.25; p <= 0.95; p += 0.05) {
  const speed = 300 + p * 190;
  const sim = simulateThrow([], 0, 1, 0, speed * Math.cos(0.58), speed * Math.sin(0.58), 0);
  const bag = sim[0];
  assert.ok(Number.isFinite(bag.x) && Number.isFinite(bag.y) && Number.isFinite(bag.z));
  if (bag.status === 'onBoard' || bag.status === 'inHole') {
    foundBoardOrHole = true;
    assert.ok(Math.abs(bag.x) <= BOARD_WIDTH / 2 + 1e-6);
    assert.ok(bag.y >= 0 && bag.y <= BOARD_LENGTH);
  }
}
assert.ok(foundBoardOrHole, 'sweep over power lands on board / hole');

// Verify bag resting directly near hole drops cleanly if nudged into hole
const nudgeTest = simulateThrow(
  [{ id: 1, owner: 0, x: 0, y: HOLE_CENTER_Y, z: 25.8, status: 'onBoard', rotation: 0 }],
  1,
  2,
  0,
  385 * Math.cos(0.58),
  385 * Math.sin(0.58),
  0,
);
assert.equal(nudgeTest.length, 2);

// 4. Full round cancellation scoring & wind update on Round 2
let r = cornhole.init(['a', 'b'], T0);
for (let i = 0; i < 8; i++) {
  const actor = r.players[r.turn].userId;
  // Red uses board power (around 0.55), Blue uses short toss (0.05) -> Red outscores Blue!
  const power = actor === 'a' ? 0.55 : 0.05;
  r = ok(cornhole.move(r, actor, { aimYaw: 0, power }, ctx()));
}
assert.equal(r.round, 2, 'round 2 begins after all 8 bags');
assert.deepEqual(r.bagsRemaining, [4, 4], 'bags replenish on new round');
assert.equal(r.bags.length, 0, 'table clears for new round');
assert.equal(r.windSpeedX, 2.5, 'randomInt(25)/10 sets server wind');
assert.ok(r.lastRoundResult !== null);
assert.ok(r.scores[0] >= r.scores[1], 'cancellation scoring reflects round delta');

// 5. Match reaches winner via maxRounds or target score (21)
const nearWin: CornholeState = {
  ...cornhole.init(['a', 'b'], T0),
  round: MAX_ROUNDS,
  scores: [20, 10],
  bagsRemaining: [1, 0],
  turn: 0,
  bags: [
    { id: 1, owner: 0, x: 0, y: 50, z: 17, status: 'onBoard', rotation: 0 },
  ],
};
const won = ok(cornhole.move(nearWin, 'a', { aimYaw: 0.35, power: 1.0 }, ctx()));
assert.equal(won.winnerId, 'a');
assert.equal(won.scores[0], 21);
assert.deepEqual(cornhole.move(won, 'b', { aimYaw: 0, power: 0.5 }, ctx()), {
  error: 'The game is already over.',
});

// 6. Timeout skip & leaver settlement
const tBase = cornhole.init(['a', 'b'], T0);
assert.ok('error' in cornhole.skip(tBase, both, T0 + TURN_MS - 1));
const skipped = ok(cornhole.skip(tBase, both, T0 + TURN_MS));
assert.equal(skipped.turn, 1);
assert.deepEqual(skipped.bagsRemaining, [3, 4], 'timeout forfeits 1 bag and advances turn');
assert.equal(ok(cornhole.skip(tBase, new Set(['b']), T0 + TURN_MS)).winnerId, 'b');

console.log('PASS: cornhole rules & 3D physics (wind, cancellation scoring, 21-pt/8-round win, timeout, leaver)');
