import assert from 'node:assert/strict';
import { dotsAndBoxes, ROWS, COLS, TURN_MS, DotsAndBoxesState } from '../src/games/dotsAndBoxes';
import { isOver } from '../src/games/types';

const T0 = 1_000_000;
const both = new Set(['a', 'b']);
const ctx = (active = both, now = T0) => ({ active, now, randomInt: () => 0 });
const ok = (r: { state: DotsAndBoxesState } | { error: string }): DotsAndBoxesState => {
  assert.ok(!('error' in r), 'error' in r ? r.error : '');
  return r.state;
};

// --- setup & bounds
assert.throws(() => dotsAndBoxes.init(['a'], T0));
let s = dotsAndBoxes.init(['a', 'b'], T0);
assert.equal(s.turn, 0);
assert.equal(s.rows, ROWS);
assert.equal(s.cols, COLS);
assert.deepEqual(s.scores, [0, 0]);
assert.equal(s.turnDeadline, T0 + TURN_MS);

// --- turn order & input validation
assert.deepEqual(dotsAndBoxes.move(s, 'b', { horizontal: true, row: 0, col: 0 }, ctx()), {
  error: 'It is not your turn.',
});
for (const bad of [
  null,
  {},
  { horizontal: 'yes', row: 0, col: 0 },
  { horizontal: true, row: -1, col: 0 },
  { horizontal: true, row: 5, col: 0 },
  { horizontal: true, row: 0, col: 4 },
  { horizontal: false, row: 4, col: 0 },
  { horizontal: false, row: 0, col: 5 },
  { horizontal: true, row: 1.5, col: 0 },
]) {
  assert.ok('error' in dotsAndBoxes.move(s, 'a', bad, ctx()), `rejects ${JSON.stringify(bad)}`);
}

// --- normal moves switch turn; duplicate edges are rejected
s = ok(dotsAndBoxes.move(s, 'a', { horizontal: true, row: 0, col: 0 }, ctx()));
assert.equal(s.turn, 1);
assert.ok('error' in dotsAndBoxes.move(s, 'b', { horizontal: true, row: 0, col: 0 }, ctx()));

// --- completing a box awards point + keeps turn
s = ok(dotsAndBoxes.move(s, 'b', { horizontal: true, row: 1, col: 0 }, ctx()));
assert.equal(s.turn, 0);
s = ok(dotsAndBoxes.move(s, 'a', { horizontal: false, row: 0, col: 0 }, ctx()));
assert.equal(s.turn, 1);
s = ok(dotsAndBoxes.move(s, 'b', { horizontal: false, row: 0, col: 1 }, ctx()));
assert.equal(s.scores[1], 1);
assert.equal(s.boxes[0][0], 2);
assert.equal(s.completedBoxes.length, 1);
assert.equal(s.turn, 1, 'completing a box grants another turn');

// --- full game & tie check (play remaining edges in deterministic order)
let g = dotsAndBoxes.init(['a', 'b'], T0);
let step = 0;
while (!isOver(g)) {
  const player = g.players[g.turn].userId;
  let moved = false;
  for (let r = 0; r <= g.rows && !moved; r++) {
    for (let c = 0; c < g.cols && !moved; c++) {
      if (g.hEdges[r][c] === 0) {
        g = ok(dotsAndBoxes.move(g, player, { horizontal: true, row: r, col: c }, ctx(both, T0 + ++step)));
        moved = true;
      }
    }
  }
  for (let r = 0; r < g.rows && !moved; r++) {
    for (let c = 0; c <= g.cols && !moved; c++) {
      if (g.vEdges[r][c] === 0) {
        g = ok(dotsAndBoxes.move(g, player, { horizontal: false, row: r, col: c }, ctx(both, T0 + ++step)));
        moved = true;
      }
    }
  }
  assert.ok(moved);
}
assert.equal(g.scores[0] + g.scores[1], ROWS * COLS);
assert.ok(g.winnerId !== null || g.draw === true);

// --- timeout & leaver handling
const timed = dotsAndBoxes.init(['a', 'b'], T0);
assert.ok('error' in dotsAndBoxes.skip(timed, both, T0 + TURN_MS - 1));
const skipped = ok(dotsAndBoxes.skip(timed, both, T0 + TURN_MS));
assert.equal(skipped.turn, 1);
assert.equal(ok(dotsAndBoxes.skip(timed, new Set(['b']), T0 + TURN_MS)).winnerId, 'b');

console.log('PASS: dots and boxes rules (bounds, box capture + extra turn, win/tie, timeout, leaver)');

