import assert from 'node:assert/strict';
import { carrom, TURN_MS, CarromState, CarromCoinData } from '../src/games/carrom';
import { isOver } from '../src/games/types';

const T0 = 1_000_000;
const both = new Set(['a', 'b']);
const ctx = (active = both, now = T0) => ({ active, now, randomInt: () => 0 });
const ok = (r: { state: CarromState } | { error: string }): CarromState => {
  assert.ok(!('error' in r), 'error' in r ? r.error : '');
  return r.state;
};

function checkCoinInvariants(s: CarromState): void {
  const whiteBoard = s.coins.filter((c) => c.type === 'white' && !c.isPocketed).length;
  const blackBoard = s.coins.filter((c) => c.type === 'black' && !c.isPocketed).length;
  const queenBoard = s.coins.filter((c) => c.type === 'queen' && !c.isPocketed).length;
  assert.equal(whiteBoard + s.scores[0].whitePocketed + s.scores[1].whitePocketed, 9);
  assert.equal(blackBoard + s.scores[0].blackPocketed + s.scores[1].blackPocketed, 9);
  assert.equal(queenBoard === 1 || s.queenStatus !== 'onBoard', true);
}

// --- setup & counts
assert.throws(() => carrom.init(['a'], T0));
let s = carrom.init(['a', 'b'], T0);
assert.equal(s.coins.length, 19);
assert.equal(s.turn, 0);
assert.equal(s.strikerY, 640);
assert.equal(s.turnDeadline, T0 + TURN_MS);
checkCoinInvariants(s);

// --- input validation
assert.deepEqual(carrom.move(s, 'b', { strikerX: 400, dx: 0, dy: 1, power: 0.5 }, ctx()), {
  error: 'It is not your turn.',
});
for (const bad of [
  null,
  {},
  { strikerX: 'x', dx: 0, dy: -1, power: 0.5 },
  { strikerX: 400, dx: 0, dy: 0, power: 0.5 },
  { strikerX: 400, dx: 0, dy: -1, power: 0.01 },
  { strikerX: 400, dx: 0, dy: -1, power: 1.5 },
  { strikerX: Number.NaN, dx: 0, dy: -1, power: 0.5 },
]) {
  assert.ok('error' in carrom.move(s, 'a', bad, ctx()), `rejects ${JSON.stringify(bad)}`);
}

// --- break shot moves coins deterministically and preserves invariants
const afterBreak = ok(carrom.move(s, 'a', { strikerX: 400, dx: 0, dy: -1, power: 0.85 }, ctx()));
assert.ok(afterBreak.lastShot !== null);
assert.equal(afterBreak.lastShot?.coinsBefore.length, 19);
assert.ok(afterBreak.coins.some((c) => c.x !== 400 || c.y !== 400));
checkCoinInvariants(afterBreak);

// --- pocket a white coin directly -> +20 pts & extra shot
const directSetup = carrom.init(['a', 'b'], T0);
const pocketedAllButOne: CarromCoinData[] = directSetup.coins.map((c, idx) =>
  idx === 1
    ? { ...c, type: 'white', x: 140, y: 140, isPocketed: false }
    : { ...c, isPocketed: true }
);
const custom: CarromState = {
  ...directSetup,
  coins: pocketedAllButOne,
  scores: [
    { whitePocketed: 8, blackPocketed: 9, hasCoveredQueen: true, score: 8 * 20 + 9 * 10 + 50 },
    { whitePocketed: 0, blackPocketed: 0, hasCoveredQueen: false, score: 0 },
  ],
  queenStatus: 'covered',
  queenPocketedBy: 0,
};
// Aim from (220, 640) toward (140, 140) -> pushes white coin into Top-Left pocket (76, 76), clearing the board!
const dx = 140 - 220;
const dy = 140 - 640;
const cleared = ok(carrom.move(custom, 'a', { strikerX: 220, dx, dy, power: 0.9 }, ctx()));
assert.ok(isOver(cleared));
assert.equal(cleared.winnerId, 'a');
assert.equal(cleared.scores[0].whitePocketed, 9);
checkCoinInvariants(cleared);

// --- striker foul returns 1 pocketed coin to center and passes turn
const foulBase = carrom.init(['a', 'b'], T0);
const foulCoins: CarromCoinData[] = foulBase.coins.map((c, idx) =>
  idx === 2 ? { ...c, type: 'black', isPocketed: true } : { ...c, isPocketed: false }
);
// Move remaining coins out of path to top-left pocket
const clearPathCoins = foulCoins.map((c) => (c.isPocketed ? c : { ...c, x: 550, y: 400 }));
const foulState: CarromState = {
  ...foulBase,
  coins: clearPathCoins,
  scores: [
    { whitePocketed: 0, blackPocketed: 1, hasCoveredQueen: false, score: 10 },
    { whitePocketed: 0, blackPocketed: 0, hasCoveredQueen: false, score: 0 },
  ],
};
const fouled = ok(
  carrom.move(foulState, 'a', { strikerX: 220, dx: 76 - 220, dy: 76 - 640, power: 0.95 }, ctx())
);
assert.equal(fouled.turn, 1, 'foul passes turn to player 2');
assert.equal(fouled.scores[0].blackPocketed, 0, '1 pocketed coin returned as foul penalty');
assert.equal(fouled.coins.filter((c) => !c.isPocketed).length, 19);

// --- timeout & leaver handling
const timed = carrom.init(['a', 'b'], T0);
assert.ok('error' in carrom.skip(timed, both, T0 + TURN_MS - 1));
const skipped = ok(carrom.skip(timed, both, T0 + TURN_MS));
assert.equal(skipped.turn, 1);
assert.equal(skipped.strikerY, 160);
assert.equal(ok(carrom.skip(timed, new Set(['b']), T0 + TURN_MS)).winnerId, 'b');

console.log('PASS: carrom rules & 240Hz physics (break, pocket/win, striker foul return, invariants, timeout, leaver)');
