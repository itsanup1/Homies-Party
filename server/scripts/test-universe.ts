// Real-time + DB integration tests for the Social Gaming Universe backend:
// Presence, 1-on-1 DMs (real-time, persistence, read status, blocks),
// Anonymous Mystery Rooms (alias privacy, mute, report/block, mutual reveal),
// Intent-based Gaming Buddies, Party Invites, Progression/Achievements, Admin Audit.
import assert from 'node:assert/strict';
import { io as connect, Socket } from 'socket.io-client';

process.env.PORT = process.env.TEST_PORT || '3998';
process.env.HOST = '127.0.0.1';
const ADMIN = 'test-admin-token-universe-987654321';
process.env.ADMIN_TOKEN = ADMIN;
process.env.FEATURE_PUBLIC_DISCOVERY = 'true';
process.env.DISABLE_SWEEPER = 'true';

const stubPath = require.resolve('../src/firebase');
require.cache[stubPath] = {
  id: stubPath, filename: stubPath, loaded: true, children: [], paths: [], path: '',
  exports: { firebaseAuth: { verifyIdToken: async (t: string) => ({ uid: t }), deleteUser: async () => {} } },
} as any;

const BASE = `http://127.0.0.1:${process.env.PORT}`;
const run = Date.now().toString(36);
const uidOf = (n: string) => `${n}-${run}`;

async function api(method: string, path: string, who: string, body?: unknown) {
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${uidOf(who)}` },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : {} };
}

async function admin(method: string, path: string, body?: unknown) {
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', 'x-admin-token': ADMIN },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : {} };
}

function sock(who: string): Promise<Socket> {
  return new Promise((resolve, reject) => {
    const s = connect(BASE, { auth: { token: uidOf(who) }, transports: ['websocket'] });
    s.on('connect', () => resolve(s));
    s.on('connect_error', reject);
  });
}

const pass = (m: string) => console.log('PASS:', m);

async function main() {
  await import('../src/server');
  await new Promise((r) => setTimeout(r, 400));

  // 1. Register & consent 3 users (Alice, Bob, Eve)
  for (const who of ['alice', 'bob', 'eve']) {
    const r = await api('POST', '/v1/auth/guest', who, {});
    assert.ok(r.status === 200 || r.status === 201);
    const c = await api('POST', '/v1/me/consent', who, { policyVersion: '1', ageBand: '18plus' });
    assert.equal(c.status, 200);
  }
  const aliceMe = (await api('GET', '/v1/me', 'alice')).json;
  const bobMe = (await api('GET', '/v1/me', 'bob')).json;
  const eveMe = (await api('GET', '/v1/me', 'eve')).json;

  // 2. Profile bio, interests, favorite_games, show_presence
  const patch = await api('PATCH', '/v1/me', 'alice', {
    nickname: 'AliceU',
    bio: 'Retro & board game fan',
    interests: ['Retro', 'Strategy'],
    favorite_games: ['ludo', 'bounce'],
    show_presence: true,
  });
  assert.equal(patch.status, 200);
  assert.equal(patch.json.bio, 'Retro & board game fan');
  assert.deepEqual(patch.json.interests, ['Retro', 'Strategy']);
  pass('profile bio, interests, favorite_games persist');

  // 3. Make Alice & Bob friends via a shared started room -> recent_players -> friend request
  const roomRes = await api('POST', '/v1/rooms', 'alice', { gameType: 'ludo' });
  assert.equal(roomRes.status, 201);
  const roomCode = roomRes.json.code as string;
  assert.equal((await api('POST', '/v1/rooms/join', 'bob', { code: roomCode })).status, 200);
  assert.equal((await api('POST', `/v1/rooms/${roomCode}/ready`, 'alice', { ready: true })).status, 200);
  assert.equal((await api('POST', `/v1/rooms/${roomCode}/ready`, 'bob', { ready: true })).status, 200);
  assert.equal((await api('POST', `/v1/rooms/${roomCode}/start`, 'alice')).status, 200);

  // Party invite to a second lobby room (test party_invites + real-time socket delivery)
  const lobby2 = await api('POST', '/v1/rooms', 'alice', { party: true, rounds: 3 });
  assert.equal(lobby2.status, 201);
  // Not friends yet -> invite must fail 403
  assert.equal((await api('POST', `/v1/rooms/${lobby2.json.code}/invite`, 'alice', { friendId: bobMe.id })).status, 403);

  const reqRes = await api('POST', '/v1/friends/requests', 'alice', { userId: bobMe.id });
  assert.equal(reqRes.status, 201);
  const bobsReqs = await api('GET', '/v1/friends/requests', 'bob');
  const reqId = bobsReqs.json.incoming[0].requestId;
  assert.equal((await api('POST', `/v1/friends/requests/${reqId}/accept`, 'bob')).status, 200);
  pass('Alice and Bob are friends');

  // 4. Real-time Presence & 1-on-1 Direct Messaging with 2 authenticated sockets
  const sAlice = await sock('alice');
  const sBob = await sock('bob');
  await new Promise((r) => setTimeout(r, 150));

  const friendsForAlice = await api('GET', '/v1/friends', 'alice');
  const bobFriend = friendsForAlice.json.friends.find((f: any) => f.userId === bobMe.id);
  assert.equal(bobFriend.online, true, 'Bob should appear online to friend Alice');
  pass('global online presence visible to friend');

  // Non-friend Eve cannot DM Alice
  assert.equal((await api('POST', `/v1/messages/${aliceMe.id}`, 'eve', { body: 'hi stranger' })).status, 403);

  // Alice sends DM to Bob -> Bob receives dm:new in real time
  const dmPromise = new Promise<any>((resolve) => sBob.once('dm:new', resolve));
  const sendDm = await api('POST', `/v1/messages/${bobMe.id}`, 'alice', { body: 'Hey Bob, ready for Ludo?' });
  assert.equal(sendDm.status, 201);
  const dmEvent = await dmPromise;
  assert.equal(dmEvent.body, 'Hey Bob, ready for Ludo?');
  pass('real-time DM delivered via Socket.IO');

  // Unread count for Bob
  const unread = await api('GET', '/v1/messages/unread', 'bob');
  assert.equal(unread.json.unread[0].count, 1);

  // Bob fetches history -> persists and marks read (emits dm:read to Alice)
  const readPromise = new Promise<any>((resolve) => sAlice.once('dm:read', resolve));
  const hist = await api('GET', `/v1/messages/${aliceMe.id}`, 'bob');
  assert.equal(hist.status, 200);
  assert.equal(hist.json.messages.length, 1);
  await readPromise;
  pass('DM persistence and read receipts verified');

  // Party invite arrives in real time & persists in GET /v1/invites
  const invPromise = new Promise<any>((resolve) => sBob.once('party:invite', resolve));
  const invRes = await api('POST', `/v1/rooms/${lobby2.json.code}/invite`, 'alice', { friendId: bobMe.id });
  assert.equal(invRes.status, 201);
  const invEv = await invPromise;
  assert.equal(invEv.code, lobby2.json.code);
  const invList = await api('GET', '/v1/invites', 'bob');
  assert.equal(invList.json.invites.length, 1);
  pass('real-time party invite and persistence verified');

  // Privacy: Bob disables show_presence -> Alice sees online: null
  await api('PATCH', '/v1/me', 'bob', { show_presence: false });
  const friendsPrivacy = await api('GET', '/v1/friends', 'alice');
  assert.equal(friendsPrivacy.json.friends.find((f: any) => f.userId === bobMe.id).online, null);
  pass('presence privacy toggle respected');

  // 5. Anonymous Mystery Rooms (2am-club): alias isolation, mute, report/block, mutual reveal
  const roomsList = await api('GET', '/v1/discover/rooms', 'alice');
  assert.ok(roomsList.json.rooms.some((r: any) => r.slug === '2am-club'));

  const joinA = await api('POST', '/v1/discover/rooms/2am-club/join', 'alice');
  const joinE = await api('POST', '/v1/discover/rooms/2am-club/join', 'eve');
  assert.equal(joinA.status, 200);
  assert.equal(joinE.status, 200);
  const aliasA = joinA.json.alias as string;
  const aliasE = joinE.json.alias as string;
  assert.notEqual(aliasA, 'AliceU', 'Mystery room must hide real nickname');
  assert.ok(!JSON.stringify(joinE.json.members).includes(aliceMe.id), 'Mystery room must not expose real userIds');

  // Subscribe sockets to social:2am-club
  const sEve = await sock('eve');
  await new Promise<void>((res) => sAlice.emit('social:join', { slug: '2am-club' }, () => res()));
  await new Promise<void>((res) => sEve.emit('social:join', { slug: '2am-club' }, () => res()));

  const roomMsgPromise = new Promise<any>((resolve) => sEve.once('social:message', resolve));
  const postMsg = await api('POST', '/v1/discover/rooms/2am-club/messages', 'alice', { body: 'Late night crew!' });
  assert.equal(postMsg.status, 201);
  const recvRoomMsg = await roomMsgPromise;
  assert.equal(recvRoomMsg.alias, aliasA);
  assert.equal(recvRoomMsg.body, 'Late night crew!');
  pass('Mystery Room real-time anonymous messaging works');

  // Mute & consent-based reveal
  assert.equal((await api('POST', '/v1/discover/rooms/2am-club/mute', 'eve', { alias: aliasA })).status, 200);
  const msgAfterMute = await api('POST', '/v1/discover/rooms/2am-club/messages', 'alice', { body: 'Should be hidden from Eve' });
  assert.equal(msgAfterMute.status, 201);
  const eveRejoin = await api('POST', '/v1/discover/rooms/2am-club/join', 'eve');
  assert.ok(!eveRejoin.json.messages.some((m: any) => m.body === 'Should be hidden from Eve'), 'Muted user messages hidden');
  pass('Mystery Room mute hides messages');

  // Consent-based reveal: Alice reveals to Eve (not mutual yet), then Eve reveals to Alice (mutual!)
  const rev1 = await api('POST', '/v1/discover/rooms/2am-club/reveal', 'alice', { alias: aliasE });
  assert.equal(rev1.json.mutual, false);
  const revPromise = new Promise<any>((resolve) => sAlice.once('social:revealed', resolve));
  const rev2 = await api('POST', '/v1/discover/rooms/2am-club/reveal', 'eve', { alias: aliasA });
  assert.equal(rev2.json.mutual, true);
  assert.equal(rev2.json.user.nickname, 'AliceU');
  await revPromise;
  pass('Consent-based Mystery Room identity reveal works');

  // 6. Intent-based Gaming Buddies
  await api('POST', '/v1/discover/intent', 'bob', { intent: 'play', note: 'Looking for Ludo' });
  const intentRes = await api('POST', '/v1/discover/intent', 'alice', { intent: 'play', note: 'Same!' });
  assert.ok(intentRes.json.buddies.some((b: any) => b.userId === bobMe.id));
  pass('Intent-based Gaming Buddies returns real matching players');

  // 7. Blocking prevents DMs
  await api('POST', '/v1/blocks', 'bob', { userId: aliceMe.id });
  assert.equal((await api('POST', `/v1/messages/${bobMe.id}`, 'alice', { body: 'blocked?' })).status, 403);
  pass('Blocking prevents DMs');

  // 8. Progression, Daily Challenge, Achievements & Admin Audit
  const prog = await api('GET', '/v1/me/progress', 'alice');
  assert.equal(prog.status, 200);
  assert.ok(prog.json.dailyChallenge?.gameType);
  assert.ok(Array.isArray(prog.json.achievements));
  pass('Progression, Daily Challenge, and Achievements verified');

  await admin('POST', '/admin/flags/publicDiscovery', { enabled: true });
  const auditRes = await admin('GET', '/admin/audit');
  assert.equal(auditRes.status, 200);
  assert.ok(auditRes.json.audit.some((a: any) => a.action === 'flag_update'));
  pass('Admin audit history verified');

  sAlice.disconnect();
  sBob.disconnect();
  sEve.disconnect();
  console.log('\nALL UNIVERSE BACKEND & REAL-TIME CHECKS PASSED');
  process.exit(0);
}

main().catch((err) => {
  console.error('FAIL:', err);
  process.exit(1);
});
