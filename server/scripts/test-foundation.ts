import assert from 'node:assert/strict';
import { BaseState, GameModule, stateForViewer } from '../src/games/types';
import { listGames } from '../src/games/registry';
import {
  InMemoryPresenceStore,
  setPresenceStore,
  markConnected,
  markDisconnected,
  isOnline,
  socketIdsOf,
  disconnectedLongerThan,
  resetPresence,
} from '../src/presence';
import { createRateLimiter } from '../src/ratelimit';

// 1. Per-viewer state projection (secrets must never leak to opponents or anonymous callers)
interface SecretTestState extends BaseState {
  secrets: Record<string, string[]>;
  revealedHits: string[];
}

const secretMod: GameModule<SecretTestState> = {
  id: 'secret_test',
  minPlayers: 2,
  maxPlayers: 2,
  init: (userIds, now, version = 0) => ({
    players: userIds.map((userId) => ({ userId })),
    turn: 0,
    winnerId: null,
    version,
    turnDeadline: now + 30_000,
    secrets: {
      [userIds[0]]: ['A1', 'A2'],
      [userIds[1]]: ['H8', 'H7'],
    },
    revealedHits: ['B2'],
  }),
  move: (s) => ({ state: s }),
  skip: (s) => ({ state: s }),
  projectState: (s, viewerUserId) => ({
    players: s.players,
    turn: s.turn,
    winnerId: s.winnerId,
    version: s.version,
    turnDeadline: s.turnDeadline,
    mySecrets: s.secrets[viewerUserId] ?? [],
    revealedHits: s.revealedHits,
    _internalNote: 'must_be_stripped',
  }),
};

const st = secretMod.init(['alice', 'bob'], 1000);
const aliceView = stateForViewer(secretMod, st, 'alice') as any;
const bobView = stateForViewer(secretMod, st, 'bob') as any;
const anonView = stateForViewer(secretMod, st) as any;

assert.deepEqual(aliceView.mySecrets, ['A1', 'A2']);
assert.deepEqual(bobView.mySecrets, ['H8', 'H7']);
assert.deepEqual(anonView.mySecrets, []);
assert.equal(aliceView.secrets, undefined, 'raw secrets field must not be exposed');
assert.equal(aliceView._internalNote, undefined, '_-prefixed fields must be stripped');

// 2. Game capability catalog
const catalog = listGames();
assert.ok(catalog.length >= 5);
assert.equal(catalog.find((g) => g.id === 'bluff')?.privateOnly, true);
assert.equal(catalog.find((g) => g.id === 'ludo')?.maxPlayers, 4);

// 3. Swappable PresenceStore
const customStore = new InMemoryPresenceStore();
setPresenceStore(customStore);
markConnected('u1', 's1');
markConnected('u1', 's2');
assert.equal(isOnline('u1'), true);
assert.deepEqual(socketIdsOf('u1').sort(), ['s1', 's2']);
markDisconnected('u1', 's1', 1000);
assert.equal(isOnline('u1'), true, 'still online via s2');
markDisconnected('u1', 's2', 2000);
assert.equal(isOnline('u1'), false);
assert.deepEqual(disconnectedLongerThan(500, 2600), ['u1']);
resetPresence();
assert.deepEqual(disconnectedLongerThan(0, 9999), []);

// 4. Bounded rate limiter pruning
const rl = createRateLimiter(3);
assert.equal(rl.allow('k1', 2, 100, 0), true);
assert.equal(rl.allow('k2', 2, 100, 0), true);
assert.equal(rl.allow('k3', 2, 100, 0), true);
assert.equal(rl.allow('k4', 2, 100, 500), true); // triggers prune of expired k1..k3
assert.equal(rl.size?.(), 1, 'expired buckets pruned cleanly');

console.log('PASS: Step 1 backend foundation (projection, catalog, presence store, bounded rate limiter)');
