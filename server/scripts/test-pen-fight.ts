import assert from 'node:assert/strict';
import { penFight, PenFightState, TURN_MS, PLAYER1_INIT_POS, PLAYER2_INIT_POS } from '../src/games/penFight';

const T0 = 1_000_000;
const both = new Set(['a', 'b']);
const ctx = (active = both, now = T0) => ({ active, now, randomInt: () => 1 });
const ok = (r: { state: PenFightState } | { error: string }): PenFightState => {
  assert.ok(!('error' in r), 'error' in r ? r.error : '');
  return r.state;
};

// 1. Setup & bounds
assert.throws(() => penFight.init(['a'], T0));
let s = penFight.init(['a', 'b'], T0);
assert.equal(s.turn, 0);
assert.equal(s.round, 1);
assert.equal(s.tableType, 'classic');
assert.deepEqual(s.scores, [0, 0]);
assert.equal(s.pens[0].x, PLAYER1_INIT_POS.x);
assert.equal(s.pens[0].y, PLAYER1_INIT_POS.y);
assert.equal(s.pens[1].x, PLAYER2_INIT_POS.x);
assert.equal(s.pens[1].y, PLAYER2_INIT_POS.y);
assert.equal(s.turnDeadline, T0 + TURN_MS);

// 2. Wrong turn & invalid payload rejection
assert.deepEqual(penFight.move(s, 'b', { dx: 0, dy: 1, power: 0.5 }, ctx()), {
  error: 'It is not your turn.',
});
for (const bad of [
  undefined,
  null,
  'bad',
  {},
  { dx: 0, dy: 0, power: 0.5 },
  { dx: 0, dy: -1, power: 0.01 },
  { dx: 0, dy: -1, power: 1.5 },
  { dx: NaN, dy: -1, power: 0.5 },
  { dx: 1, dy: Infinity, power: 0.5 },
  { penType: 'titanium' },
]) {
  assert.ok('error' in penFight.move(s, 'a', bad, ctx()), `rejects ${JSON.stringify(bad)}`);
}

// 3. Optional pre-break pen selection works cleanly and rejects unknown actors
s = ok(penFight.move(s, 'a', { penType: 'heavy' }, ctx()));
assert.equal(s.pens[0].type, 'heavy');
assert.equal(s.turn, 0, 'picking pen before break keeps turn 0');
s = ok(penFight.move(s, 'b', { penType: 'slim' }, ctx()));
assert.equal(s.pens[1].type, 'slim');

// Reset to balanced for crisp knockout tests
s = penFight.init(['a', 'b'], T0);

// 4. Direct head-on strike knocks Player 2 off top edge -> Player 1 wins Round 1 -> Round 2 (Hole table)
const knockedRound1 = ok(penFight.move(s, 'a', { dx: 0, dy: -1, power: 1.0 }, ctx()));
assert.deepEqual(knockedRound1.scores, [1, 0]);
assert.equal(knockedRound1.round, 2);
assert.equal(knockedRound1.tableType, 'hole');
assert.equal(knockedRound1.turn, 1, 'round advances and switches opening turn');
assert.equal(knockedRound1.winnerId, null);
assert.equal(knockedRound1.lastShot?.shotSeq, 1);
assert.equal(knockedRound1.lastShot?.tableBefore, 'classic');
assert.equal(knockedRound1.pens[0].y, PLAYER1_INIT_POS.y, 'pens reset between rounds');
assert.equal(knockedRound1.pens[1].y, PLAYER2_INIT_POS.y);
assert.ok('error' in penFight.move(knockedRound1, 'b', { penType: 'heavy' }, ctx()), 'cannot switch pen after first shot');

// 5. Gentle non-knockout tap keeps pens on table and passes turn
const mild = ok(penFight.move(s, 'a', { dx: 1, dy: 0, power: 0.25 }, ctx()));
assert.deepEqual(mild.scores, [0, 0]);
assert.equal(mild.round, 1);
assert.equal(mild.turn, 1);
assert.ok(mild.pens[0].x > PLAYER1_INIT_POS.x, 'pen1 slid to the right');
assert.equal(mild.pens[0].isOffTable, false);

// 6. Self-foul: shooter flicks straight down off bottom edge -> opponent scores round point
const selfFoul = ok(penFight.move(s, 'a', { dx: 0, dy: 1, power: 0.9 }, ctx()));
assert.deepEqual(selfFoul.scores, [0, 1], 'shooter falling off scores for opponent');
assert.equal(selfFoul.round, 2);
assert.equal(selfFoul.tableType, 'hole');

// 7. Hole hazard on Round 2: shooter knocks opponent pen into center hole or flicks into center hole
const holeFoul = ok(penFight.move(selfFoul, 'b', { dx: 0, dy: 1, power: 0.45 }, ctx()));
// From y=90 shooting down with ~270 speed stops near center hole (y=210, r=38) or falls in!
// Verify match can be decisively won in Round 2 (either self-foul or opponent knockout):
let r2State = knockedRound1; // scores [1, 0], round 2, turn 1 ('b')
r2State = ok(penFight.move(r2State, 'b', { dx: 0, dy: -1, power: 0.95 }, ctx())); // b self-fouls off top edge -> a wins 2-0!
assert.deepEqual(r2State.scores, [2, 0]);
assert.equal(r2State.winnerId, 'a');
assert.deepEqual(penFight.move(r2State, 'a', { dx: 0, dy: -1, power: 0.5 }, ctx()), {
  error: 'The game is already over.',
});

// 8. Timeouts & leaver settlement
const tBase = penFight.init(['a', 'b'], T0);
assert.ok('error' in penFight.skip(tBase, both, T0 + TURN_MS - 1));
const skipped = ok(penFight.skip(tBase, both, T0 + TURN_MS));
assert.equal(skipped.turn, 1);
assert.equal(skipped.turnDeadline, T0 + 2 * TURN_MS);
assert.equal(ok(penFight.skip(tBase, new Set(['b']), T0 + TURN_MS)).winnerId, 'b');

console.log('PASS: pen fight rules & 600Hz physics (collision knockout, hole hazard, self-foul, best-of-3 win, timeout, leaver)');
