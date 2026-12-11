import assert from 'node:assert/strict';
import {
  battleship,
  GRID_SIZE,
  PLACEMENT_MS,
  TURN_MS,
  PlacedShip,
  BattleshipState,
  randomFleet,
  validateFleet,
} from '../src/games/battleship';
import { stateForViewer } from '../src/games/types';

const T0 = 1_000_000;
const both = new Set(['a', 'b']);
const ctx = (active = both, now = T0) => ({
  active,
  now,
  randomInt: (min: number, max: number) => min,
});
const ok = (r: any): BattleshipState => {
  assert.ok(!('error' in r), r.error);
  return r.state;
};

const fleetA: PlacedShip[] = [
  { type: 'battleship', row: 0, col: 0, orientation: 'horizontal' },
  { type: 'cruiser', row: 2, col: 0, orientation: 'horizontal' },
  { type: 'submarine', row: 4, col: 0, orientation: 'horizontal' },
  { type: 'destroyer', row: 6, col: 0, orientation: 'horizontal' },
];

const fleetB: PlacedShip[] = [
  { type: 'battleship', row: 0, col: 7, orientation: 'vertical' },
  { type: 'cruiser', row: 0, col: 5, orientation: 'vertical' },
  { type: 'submarine', row: 4, col: 4, orientation: 'horizontal' },
  { type: 'destroyer', row: 7, col: 0, orientation: 'horizontal' },
];

// 1. Placement validation
assert.ok('error' in validateFleet([]), 'rejects incomplete fleet');
assert.ok(
  'error' in
    validateFleet([
      { type: 'battleship', row: 0, col: 5, orientation: 'horizontal' },
      { type: 'cruiser', row: 2, col: 0, orientation: 'horizontal' },
      { type: 'submarine', row: 4, col: 0, orientation: 'horizontal' },
      { type: 'destroyer', row: 6, col: 0, orientation: 'horizontal' },
    ]),
  'rejects out-of-bounds ship'
);
assert.ok(
  'error' in
    validateFleet([
      { type: 'battleship', row: 0, col: 0, orientation: 'horizontal' },
      { type: 'cruiser', row: 0, col: 2, orientation: 'vertical' },
      { type: 'submarine', row: 4, col: 0, orientation: 'horizontal' },
      { type: 'destroyer', row: 6, col: 0, orientation: 'horizontal' },
    ]),
  'rejects overlapping ships'
);
assert.equal(validateFleet(randomFleet()).hasOwnProperty('fleet'), true);

// 2. Simultaneous placement + strict per-player secret projection
let s = battleship.init(['a', 'b'], T0);
assert.equal(s.phase, 'placement');
assert.equal(s.simultaneous, true);
assert.equal(s.turnDeadline, T0 + PLACEMENT_MS);

// Player B can lock in first (simultaneous!)
s = ok(battleship.move(s, 'b', { fleet: fleetB }, ctx()));
assert.equal(s.phase, 'placement');
assert.equal(s.placed.b, true);
assert.equal(s.placed.a, false);

// Duplicate placement rejected
assert.ok('error' in battleship.move(s, 'b', { fleet: fleetB }, ctx()));

// Verify A CANNOT see B's fleet over the wire
const aView1 = stateForViewer(battleship, s, 'a') as any;
const bView1 = stateForViewer(battleship, s, 'b') as any;
assert.equal(aView1._fleets, undefined, 'raw _fleets never sent');
assert.deepEqual(aView1.myFleet, [], 'A has not placed yet');
assert.equal(bView1.myFleet.length, 4, 'B sees own fleet');

// Player A places -> transitions to battle
s = ok(battleship.move(s, 'a', { fleet: fleetA }, ctx(both, T0 + 1000)));
assert.equal(s.phase, 'battle');
assert.equal(s.simultaneous, false);
assert.equal(s.turn, 0);
assert.equal(s.turnDeadline, T0 + 1000 + TURN_MS);

// 3. Battle: turn order, duplicate/bounds rejection, hit/miss/sink/win, secret isolation
assert.deepEqual(battleship.move(s, 'b', { row: 0, col: 0 }, ctx()), { error: 'It is not your turn.' });
assert.ok('error' in battleship.move(s, 'a', { row: -1, col: 0 }, ctx()));
assert.ok('error' in battleship.move(s, 'a', { row: 0, col: 8 }, ctx()));

// A hits B's destroyer at (7,0)
s = ok(battleship.move(s, 'a', { row: 7, col: 0 }, ctx()));
assert.equal(s.lastShot?.hit, true);
assert.equal(s.lastShot?.sunk, false);
assert.equal(s.sunkShips.b.length, 0);
assert.equal(s.turn, 1);

// Repeat shot fails
s = ok(battleship.move(s, 'b', { row: 1, col: 1 }, ctx())); // B misses
assert.equal(s.lastShot?.hit, false);
assert.ok('error' in battleship.move(s, 'a', { row: 7, col: 0 }, ctx()), 'rejects repeat cell');

// A sinks B's destroyer at (7,1)
s = ok(battleship.move(s, 'a', { row: 7, col: 1 }, ctx()));
assert.equal(s.lastShot?.hit, true);
assert.equal(s.lastShot?.sunk, true);
assert.equal(s.lastShot?.sunkShipName, 'Destroyer');
assert.equal(s.sunkShips.b.length, 1);

// A still only sees B's SUNK destroyer (1 ship), not the 3 afloat ships!
const aViewBattle = stateForViewer(battleship, s, 'a') as any;
assert.equal(aViewBattle.sunkShips.b.length, 1);
assert.equal(aViewBattle.myFleet.length, 4);
assert.equal(aViewBattle._fleets, undefined);

// Sink remaining B ships (interleaved with B misses)
const bTargets = [
  [0, 7], [1, 7], [2, 7], [3, 7], // battleship
  [0, 5], [1, 5], [2, 5],         // cruiser
  [4, 4], [4, 5], [4, 6],         // submarine
];
let bMissCol = 2;
let bMissRow = 1;
for (let i = 0; i < bTargets.length; i++) {
  if (s.turn === 1) {
    s = ok(battleship.move(s, 'b', { row: bMissRow, col: bMissCol }, ctx()));
    bMissCol++;
    if (bMissCol >= GRID_SIZE) {
      bMissCol = 0;
      bMissRow += 2; // odd rows (1, 3, 5, 7) have zero A ships
    }
  }
  const [r, c] = bTargets[i];
  s = ok(battleship.move(s, 'a', { row: r, col: c }, ctx()));
}
assert.equal(s.winnerId, 'a');
assert.equal(s.sunkShips.b.length, 4);
assert.deepEqual(battleship.move(s, 'b', { row: 5, col: 5 }, ctx()), { error: 'The game is already over.' });

// 4. Timeout during placement auto-places missing fleet; timeout during battle passes turn
let t = battleship.init(['a', 'b'], T0);
t = ok(battleship.move(t, 'a', { fleet: fleetA }, ctx()));
assert.ok('error' in battleship.skip(t, both, T0 + PLACEMENT_MS - 1));
t = ok(battleship.skip(t, both, T0 + PLACEMENT_MS));
assert.equal(t.phase, 'battle');
assert.equal(t.placed.b, true);
assert.equal(t._fleets.b.length, 4);

const beforeTurn = t.turn;
t = ok(battleship.skip(t, both, T0 + PLACEMENT_MS + TURN_MS));
assert.equal(t.turn, 1 - beforeTurn);

// 5. Leaver forfeits
const solo = ok(battleship.skip(t, new Set(['a']), T0 + PLACEMENT_MS + TURN_MS * 2));
assert.equal(solo.winnerId, 'a');

console.log('PASS: battleship rules (placement validation, secret projection, hit/sink/win, timeouts, leavers)');
