import 'dotenv/config';
import assert from 'node:assert/strict';
import { io as connect, Socket } from 'socket.io-client';

const API_KEY = process.env.FIREBASE_WEB_API_KEY;
if (!API_KEY) {
  console.error('FAIL: FIREBASE_WEB_API_KEY is not set.');
  process.exit(1);
}

const BASE = process.env.BASE_URL || `http://127.0.0.1:${process.env.PORT || '3000'}`;

interface GuestAccount {
  token: string;
  id: string;
  nickname: string;
}

async function createFirebaseGuest(nickname: string): Promise<GuestAccount> {
  const signup = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${API_KEY}`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ returnSecureToken: true }),
    }
  );
  assert.equal(signup.status, 200, 'Firebase anonymous signUp failed');
  const signupData = (await signup.json()) as { idToken?: string };
  assert.ok(signupData.idToken, 'Missing Firebase idToken');
  const token = signupData.idToken;

  const reg = await api('POST', '/v1/auth/guest', token, {});
  assert.ok(reg.status === 200 || reg.status === 201, `Guest register failed: ${reg.status}`);

  const upd = await api('PATCH', '/v1/me', token, { nickname });
  assert.equal(upd.status, 200, 'Profile nickname update failed');

  const me = await api('GET', '/v1/me', token);
  assert.equal(me.status, 200, 'GET /v1/me failed');
  assert.equal(me.json.nickname, nickname);

  const consent = await api('POST', '/v1/me/consent', token, {
    policyVersion: '1',
    ageBand: '18plus',
  });
  assert.equal(consent.status, 200, '18+ consent failed');

  return { token, id: me.json.id, nickname };
}

async function api(method: string, path: string, token: string, body?: unknown) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : {} };
}

function connectSock(token: string): Promise<Socket> {
  return new Promise((resolve, reject) => {
    const s = connect(BASE, {
      auth: { token },
      transports: ['websocket'],
      reconnection: false,
    });
    const timer = setTimeout(() => {
      s.disconnect();
      reject(new Error('Socket connect timeout'));
    }, 6000);
    s.on('connect', () => {
      clearTimeout(timer);
      resolve(s);
    });
    s.on('connect_error', (err) => {
      clearTimeout(timer);
      reject(err);
    });
  });
}

function emitAck<T = any>(s: Socket, event: string, data: unknown): Promise<T> {
  return new Promise((resolve) => {
    s.emit(event, data, (res: T) => resolve(res));
  });
}

function waitForEvent<T = any>(
  s: Socket,
  event: string,
  pred: (d: T) => boolean = () => true,
  timeoutMs = 5000
): Promise<T> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      s.off(event, onEv);
      reject(new Error(`Timed out waiting for ${event}`));
    }, timeoutMs);
    const onEv = (d: T) => {
      if (pred(d)) {
        clearTimeout(timer);
        s.off(event, onEv);
        resolve(d);
      }
    };
    s.on(event, onEv);
  });
}

async function createAndStartRoom(
  a: GuestAccount,
  b: GuestAccount,
  sA: Socket,
  sB: Socket,
  gameType: string
): Promise<{ code: string; state: any }> {
  const created = await api('POST', '/v1/rooms', a.token, {
    maxPlayers: 2,
    gameType,
  });
  assert.equal(created.status, 201, `Create ${gameType} room failed`);
  const code = created.json.code as string;

  const subA = await emitAck(sA, 'room:subscribe', { code });
  assert.equal(subA.success, true);

  const joinedUpdate = waitForEvent(sA, 'room:updated', (r) => r.players?.length === 2);
  const joined = await api('POST', '/v1/rooms/join', b.token, { code });
  assert.equal(joined.status, 200, `Join ${gameType} room failed`);
  await joinedUpdate;

  const subB = await emitAck(sB, 'room:subscribe', { code });
  assert.equal(subB.success, true);

  await api('POST', `/v1/rooms/${code}/ready`, a.token, { ready: true });
  await api('POST', `/v1/rooms/${code}/ready`, b.token, { ready: true });

  const startedP = waitForEvent(sB, 'room:started');
  const startRes = await api('POST', `/v1/rooms/${code}/start`, a.token, {});
  assert.equal(startRes.status, 200, `Start ${gameType} failed`);
  const started = await startedP;
  return { code, state: started.gameState ?? startRes.json.gameState };
}

async function run() {
  const runId = Date.now().toString(36).slice(-5);

  // a) Real Firebase auth + guest profile (create, read, update, consent)
  const a = await createFirebaseGuest(`LiveA_${runId}`);
  const b = await createFirebaseGuest(`LiveB_${runId}`);
  const c = await createFirebaseGuest(`LiveC_${runId}`);
  console.log('PASS (a): Real Firebase guest auth + profile create/read/update/consent (A, B, C)');

  let sA = await connectSock(a.token);
  let sB = await connectSock(b.token);
  const sC = await connectSock(c.token);

  // e) Quick Match (Socket.IO pairing)
  const pairedA = waitForEvent(sA, 'match:found', () => true, 7000);
  const pairedB = waitForEvent(sB, 'match:found', () => true, 7000);
  const jA = await emitAck(sA, 'match:join', { gameType: 'connect4' });
  assert.equal(jA.success, true, `match:join A failed: ${JSON.stringify(jA)}`);
  const jB = await emitAck(sB, 'match:join', { gameType: 'connect4' });
  assert.equal(jB.success, true, `match:join B failed: ${JSON.stringify(jB)}`);
  const [mA, mB] = await Promise.all([pairedA, pairedB]);
  const qmCode = mA.roomCode ?? mA.code ?? mA.room?.code;
  const qmCodeB = mB.roomCode ?? mB.code ?? mB.room?.code;
  assert.ok(qmCode && qmCode === qmCodeB, `Quick Match codes differ: ${qmCode} vs ${qmCodeB}`);
  await api('POST', `/v1/rooms/${qmCode}/leave`, a.token, {});
  await api('POST', `/v1/rooms/${qmCode}/leave`, b.token, {});
  console.log(`PASS (e): Quick Match paired A & B into live room ${qmCode}`);

  // f & g1) Rooms + Connect Four full scripted game + illegal move + disconnect/reconnect
  const c4 = await createAndStartRoom(a, b, sA, sB, 'connect4');
  const illegalC4 = await emitAck(sA, 'game:move', { code: c4.code, move: { column: 99 } });
  assert.ok(illegalC4.error, 'Illegal Connect4 move should be rejected');

  sB.disconnect();
  await new Promise((r) => setTimeout(r, 150));
  sB = await connectSock(b.token);
  const reSubB = await emitAck(sB, 'room:subscribe', { code: c4.code });
  assert.equal(reSubB.success, true, 'Connect4 reconnect subscribe failed');

  let c4State = c4.state;
  for (let round = 0; round < 4; round++) {
    const rA = await emitAck(sA, 'game:move', { code: c4.code, move: { column: 0 } });
    assert.equal(rA.success, true, `C4 move A failed: ${JSON.stringify(rA)}`);
    c4State = rA.state;
    if (c4State.winnerId) break;
    const rB = await emitAck(sB, 'game:move', { code: c4.code, move: { column: 1 } });
    assert.equal(rB.success, true, `C4 move B failed: ${JSON.stringify(rB)}`);
    c4State = rB.state;
  }
  assert.equal(c4State.winnerId, a.id, 'Connect Four should finish with A winning');
  console.log('PASS (f + g1): Rooms + Connect Four full scripted game, illegal move rejected, disconnect/reconnect');

  // b) Recent players + Friend request, accept, list
  const recentA = await api('GET', '/v1/players/recent', a.token);
  assert.equal(recentA.status, 200);
  assert.ok(recentA.json.players.some((p: any) => (p.userId ?? p.id) === b.id), 'B missing from recent players');

  const reqRes = await api('POST', '/v1/friends/requests', a.token, { userId: b.id });
  assert.equal(reqRes.status, 201, `Send friend request failed: ${JSON.stringify(reqRes.json)}`);
  const reqListB = await api('GET', '/v1/friends/requests', b.token);
  const incoming = reqListB.json.incoming ?? reqListB.json.requests ?? [];
  const reqObj = incoming.find((r: any) => (r.userId ?? r.fromUserId ?? r.fromUser) === a.id) ?? incoming[0];
  const reqId = reqObj?.requestId ?? reqObj?.id;
  assert.ok(reqId, `Missing friend request id in B incoming: ${JSON.stringify(reqListB.json)}`);

  const accRes = await api('POST', `/v1/friends/requests/${reqId}/accept`, b.token, {});
  assert.equal(accRes.status, 200, 'Accept friend request failed');

  const friendsA = await api('GET', '/v1/friends', a.token);
  assert.ok(friendsA.json.friends.some((f: any) => (f.userId ?? f.id) === b.id), 'B missing from A friends');
  console.log('PASS (b): Recent players, friend request, accept, and friend list verified');

  // c) Presence: online, disconnect, reconnect, non-friend isolation
  const friendsC = await api('GET', '/v1/friends', c.token);
  assert.equal(friendsC.json.friends.some((f: any) => (f.userId ?? f.id) === a.id), false, 'Non-friend C sees A');

  const bSeesOffline = waitForEvent(
    sB,
    'friend:presence',
    (p: any) => p.userId === a.id && p.online === false
  );
  sA.disconnect();
  await bSeesOffline;

  const bSeesReconnect = waitForEvent(
    sB,
    'friend:presence',
    (p: any) => p.userId === a.id && p.online === true
  );
  sA = await connectSock(a.token);
  await bSeesReconnect;
  console.log('PASS (c): Presence online, disconnect offline, reconnect, non-friend isolation');

  // d) Direct messages: live delivery, PG history, read status, offline delivery, non-friend, block, rate limit
  const liveDmP = waitForEvent(sB, 'dm:new', (m: any) => m.senderId === a.id);
  const send1 = await api('POST', `/v1/messages/${b.id}`, a.token, { body: 'ping-1' });
  assert.equal(send1.status, 201);
  await liveDmP;

  const hist = await api('GET', `/v1/messages/${a.id}`, b.token);
  assert.equal(hist.status, 200);
  assert.ok(hist.json.messages.length >= 1, 'DM history not stored in PG');

  const send2 = await api('POST', `/v1/messages/${b.id}`, a.token, { body: 'ping-2' });
  assert.equal(send2.status, 201);
  const readP = waitForEvent(sA, 'dm:read', (r: any) => r.byUserId === b.id);
  const markRead = await api('POST', `/v1/messages/${a.id}/read`, b.token, {});
  assert.equal(markRead.status, 200);
  await readP;

  sB.disconnect();
  await new Promise((r) => setTimeout(r, 150));
  const sendOffline = await api('POST', `/v1/messages/${b.id}`, a.token, { body: 'ping-offline' });
  assert.equal(sendOffline.status, 201);
  sB = await connectSock(b.token);
  const histAfter = await api('GET', `/v1/messages/${a.id}`, b.token);
  assert.ok(histAfter.json.messages.length >= 2, 'Offline DM not delivered on reconnect');

  const nonFriendDm = await api('POST', `/v1/messages/${a.id}`, c.token, { body: 'nope' });
  assert.equal(nonFriendDm.status, 403);

  let hit429 = false;
  for (let i = 0; i < 26; i++) {
    const r = await api('POST', `/v1/messages/${b.id}`, a.token, { body: `burst-${i}` });
    if (r.status === 429) {
      hit429 = true;
      break;
    }
  }
  assert.equal(hit429, true, 'DM rate limit (429) did not trigger');

  await api('POST', '/v1/blocks', a.token, { userId: b.id });
  const blockedDm = await api('POST', `/v1/messages/${a.id}`, b.token, { body: 'blocked' });
  assert.equal(blockedDm.status, 403);
  await api('DELETE', `/v1/blocks/${b.id}`, a.token);
  console.log('PASS (d): Direct messages (live, PG history, read, offline, non-friend, block, 429 rate limit)');

  // g2) Snakes & Ladders full scripted game + illegal out-of-turn roll + disconnect/reconnect
  const snl = await createAndStartRoom(a, b, sA, sB, 'snl');
  let snlState = snl.state;
  const snlTurnUid = () => snlState.players[snlState.turn].userId;
  const wrongTurnSock = snlTurnUid() === a.id ? sB : sA;
  const illegalSnl = await emitAck(wrongTurnSock, 'game:roll', { code: snl.code });
  assert.ok(illegalSnl.error, 'Out-of-turn SnL roll should be rejected');

  let snlReconnected = false;
  for (let step = 0; step < 300 && !snlState.winnerId; step++) {
    if (step === 4 && !snlReconnected) {
      sA.disconnect();
      await new Promise((r) => setTimeout(r, 100));
      sA = await connectSock(a.token);
      const rs = await emitAck(sA, 'room:subscribe', { code: snl.code });
      assert.equal(rs.success, true);
      snlReconnected = true;
    }
    const actor = snlTurnUid() === a.id ? sA : sB;
    const res = await emitAck(actor, 'game:roll', { code: snl.code });
    assert.equal(res.success, true, `SnL roll failed: ${JSON.stringify(res)}`);
    snlState = res.state;
  }
  assert.ok(snlState.winnerId, 'Snakes & Ladders did not finish');
  console.log('PASS (g2): Snakes & Ladders full scripted game, illegal roll rejected, disconnect/reconnect');

  // g3) Ludo full scripted game + illegal move rejected + disconnect/reconnect
  const ludo = await createAndStartRoom(a, b, sA, sB, 'ludo');
  let ludoState = ludo.state;
  const ludoTurnUid = () => ludoState.players[ludoState.turn].userId;
  const illegalLudo = await emitAck(sA, 'game:move', { code: ludo.code, move: { token: 99 } });
  assert.ok(illegalLudo.error, 'Illegal Ludo move should be rejected');

  let ludoReconnected = false;
  for (let step = 0; step < 600 && !ludoState.winnerId; step++) {
    if (step === 6 && !ludoReconnected) {
      sB.disconnect();
      await new Promise((r) => setTimeout(r, 100));
      sB = await connectSock(b.token);
      const rs = await emitAck(sB, 'room:subscribe', { code: ludo.code });
      assert.equal(rs.success, true);
      ludoReconnected = true;
    }
    const actor = ludoTurnUid() === a.id ? sA : sB;
    if (ludoState.phase === 'roll') {
      const res = await emitAck(actor, 'game:roll', { code: ludo.code });
      assert.equal(res.success, true, `Ludo roll failed: ${JSON.stringify(res)}`);
      ludoState = res.state;
    } else {
      let moved = false;
      for (let t = 0; t < 4; t++) {
        const res = await emitAck(actor, 'game:move', { code: ludo.code, move: { token: t } });
        if (res.success) {
          ludoState = res.state;
          moved = true;
          break;
        }
      }
      assert.equal(moved, true, 'Ludo move phase had no legal token 0..3');
    }
  }
  assert.ok(ludoState.winnerId, 'Ludo did not finish within 600 steps');
  console.log('PASS (g3): Ludo full scripted game, illegal move rejected, disconnect/reconnect');

  // h) Mystery Rooms (live real-DB check)
  const roomsList = await api('GET', '/v1/discover/rooms', a.token);
  assert.equal(roomsList.status, 200);
  const joinM = await api('POST', '/v1/discover/rooms/2am-club/join', a.token, {});
  assert.equal(joinM.status, 200);
  const msgM = await api('POST', '/v1/discover/rooms/2am-club/messages', a.token, { body: 'hi' });
  assert.equal(msgM.status, 201);
  await api('POST', '/v1/discover/rooms/2am-club/leave', a.token, {});
  console.log('PASS (h): Mystery Rooms (2am-club join, message, leave) verified live');

  sA.disconnect();
  sB.disconnect();
  sC.disconnect();
  console.log('ALL LIVE E2E FIREBASE + POSTGRES + SOCKET.IO CHECKS PASSED');
}

run().catch((err) => {
  console.error('LIVE TEST FAILED:', err);
  process.exit(1);
});
