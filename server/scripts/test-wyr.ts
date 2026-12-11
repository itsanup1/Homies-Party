import assert from 'node:assert/strict';
import { wyr, ROUNDS, VOTE_MS, REVEAL_MS, WyrState } from '../src/games/wyr';
import { isOver, stateForViewer } from '../src/games/types';

const T0 = 1_000_000;
const trio = ['a', 'b', 'c'];
const trioSet = new Set(trio);
const ctx = (active = trioSet, now = T0) => ({ active, now, randomInt: () => 0 });
const ok = (r: { state: WyrState } | { error: string }): WyrState => {
  assert.ok(!('error' in r), 'error' in r ? r.error : '');
  return r.state;
};

// --- player count checks (2..8)
assert.throws(() => wyr.init(['a'], T0));
assert.throws(() => wyr.init(['1', '2', '3', '4', '5', '6', '7', '8', '9'], T0));
let s = wyr.init(['1', '2', '3', '4', '5', '6', '7', '8'], T0);
assert.equal(s.players.length, 8);
assert.equal(s.simultaneous, true);
assert.equal(s.rounds, ROUNDS);

// --- secret votes never leak via stateForViewer before reveal
s = wyr.init(trio, T0);
s = ok(wyr.move(s, 'a', { option: 0 }, ctx()));
assert.deepEqual(s.voted, ['a']);
assert.equal(s.phase, 'vote');

const viewA = stateForViewer(wyr, s, 'a') as Record<string, unknown>;
const viewB = stateForViewer(wyr, s, 'b') as Record<string, unknown>;
assert.equal(viewA.myVote, 0);
assert.equal(viewB.myVote, null);
assert.equal(viewA._votes, undefined, 'server _votes secret stripped');
assert.equal(viewB._votes, undefined, 'server _votes secret stripped');
assert.equal(viewB.reveal, null);

// --- input validation
assert.ok('error' in wyr.move(s, 'a', { option: 0 }, ctx()), 'rejects double vote');
assert.ok('error' in wyr.move(s, 'b', { option: 2 }, ctx()), 'rejects invalid option');
assert.ok('error' in wyr.move(s, 'outsider', { option: 0 }, ctx()), 'rejects non-player');

// --- majority scoring on reveal
s = ok(wyr.move(s, 'b', { option: 0 }, ctx()));
s = ok(wyr.move(s, 'c', { option: 1 }, ctx()));
assert.equal(s.phase, 'reveal');
assert.deepEqual(s.reveal?.countA, 2);
assert.deepEqual(s.reveal?.countB, 1);
assert.deepEqual(s.reveal?.majority, 0);
assert.deepEqual(s.scores, { a: 1, b: 1, c: 0 });
assert.equal(s.turnDeadline, T0 + REVEAL_MS);

// --- early advance via all players tapping next
s = ok(wyr.move(s, 'a', { next: true }, ctx()));
assert.ok('error' in wyr.move(s, 'a', { next: true }, ctx()), 'no duplicate ready');
s = ok(wyr.move(s, 'b', { next: true }, ctx()));
assert.equal(s.phase, 'reveal');
s = ok(wyr.move(s, 'c', { next: true }, ctx()));
assert.equal(s.round, 2);
assert.equal(s.phase, 'vote');

// --- play out remaining rounds via tie votes + timeout skips
for (let r = 2; r <= ROUNDS; r++) {
  assert.equal(s.round, r);
  s = ok(wyr.move(s, 'a', { option: 0 }, ctx(trioSet, T0 + r * 1000)));
  s = ok(wyr.move(s, 'b', { option: 1 }, ctx(trioSet, T0 + r * 1000)));
  // c times out -> skip reveals with 1-1 tie (no points added)
  s = ok(wyr.skip(s, trioSet, s.turnDeadline));
  assert.equal(s.phase, 'reveal');
  assert.equal(s.reveal?.majority, -1);
  assert.deepEqual(s.scores, { a: 1, b: 1, c: 0 });
  s = ok(wyr.skip(s, trioSet, s.turnDeadline));
}
assert.ok(isOver(s));
assert.equal(s.draw, true, '1-1 tie between a and b ends in draw');
assert.equal(s.winnerId, null);

// --- leaver handling
const solo = ok(wyr.skip(wyr.init(['a', 'b'], T0), new Set(['a']), T0 + VOTE_MS));
assert.equal(solo.winnerId, 'a');

console.log('PASS: would you rather rules (2-8 players, secret vote projection, majority scoring, tie, timeouts, leavers)');

