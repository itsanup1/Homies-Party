import { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { pool } from './db';
import { authenticate } from './auth';
import { getDbUser, DbUser } from './rooms';
import { limiter, isUuid } from './ratelimit';
import { requireSocial } from './eligibility';
import { emitToUser } from './socket';

const bad = (reply: FastifyReply, message: string) =>
  reply.status(400).send({ error: 'Bad Request', message });

async function isFriend(a: string, b: string): Promise<boolean> {
  const r = await pool.query(
    'SELECT 1 FROM friendships WHERE user_a = LEAST($1::uuid, $2::uuid) AND user_b = GREATEST($1::uuid, $2::uuid) LIMIT 1',
    [a, b]
  );
  return r.rows.length > 0;
}

async function isBlockedEitherWay(a: string, b: string): Promise<boolean> {
  const r = await pool.query(
    'SELECT 1 FROM blocks WHERE (blocker_id = $1 AND blocked_id = $2) OR (blocker_id = $2 AND blocked_id = $1) LIMIT 1',
    [a, b]
  );
  return r.rows.length > 0;
}

export async function messageRoutes(server: FastifyInstance): Promise<void> {
  const route = (
    handler: (user: DbUser, request: FastifyRequest, reply: FastifyReply) => Promise<unknown>
  ) => async (request: FastifyRequest, reply: FastifyReply) => {
    try {
      const user = await getDbUser(request, reply);
      if (!user) return;
      return await handler(user, request, reply);
    } catch (error: any) {
      server.log.error(error);
      return reply.status(500).send({ error: 'Internal Server Error', message: 'Request failed.' });
    }
  };
  const opts = { preHandler: authenticate };

  // Unread DM counts grouped by friend
  server.get('/v1/messages/unread', opts, route(async (user) => {
    const res = await pool.query(
      `SELECT sender_id AS "friendId", COUNT(*)::int AS count
       FROM direct_messages
       WHERE recipient_id = $1 AND read_at IS NULL
       GROUP BY sender_id`,
      [user.id]
    );
    return { unread: res.rows };
  }));

  // Fetch persistent 1-on-1 message history with a friend and mark incoming as read
  server.get('/v1/messages/:friendId', opts, route(async (user, request, reply) => {
    const { friendId } = request.params as any;
    if (!isUuid(friendId)) return bad(reply, 'Invalid friend id.');
    if (!(await requireSocial(user.id, reply))) return;
    if (await isBlockedEitherWay(user.id, friendId)) {
      return reply.status(403).send({ error: 'Forbidden', message: 'Cannot message this player.' });
    }
    if (!(await isFriend(user.id, friendId))) {
      return reply.status(403).send({ error: 'Forbidden', message: 'You can only message friends.' });
    }

    const res = await pool.query(
      `SELECT id, sender_id AS "senderId", recipient_id AS "recipientId",
              body, read_at AS "readAt", created_at AS "createdAt"
       FROM direct_messages
       WHERE (sender_id = $1 AND recipient_id = $2)
          OR (sender_id = $2 AND recipient_id = $1)
       ORDER BY created_at ASC
       LIMIT 100`,
      [user.id, friendId]
    );

    const marked = await pool.query(
      `UPDATE direct_messages SET read_at = NOW()
       WHERE sender_id = $1 AND recipient_id = $2 AND read_at IS NULL
       RETURNING id`,
      [friendId, user.id]
    );
    if (marked.rows.length > 0) {
      emitToUser(friendId, 'dm:read', { byUserId: user.id, at: new Date().toISOString() });
    }

    return { messages: res.rows };
  }));

  // Send a 1-on-1 private text message to a friend
  server.post('/v1/messages/:friendId', opts, route(async (user, request, reply) => {
    const { friendId } = request.params as any;
    if (!isUuid(friendId)) return bad(reply, 'Invalid friend id.');
    if (friendId === user.id) return bad(reply, 'Cannot message yourself.');
    if (!(await requireSocial(user.id, reply))) return;
    if (!limiter.allow(`dm:${user.id}`, 25, 60_000)) {
      return reply.status(429).send({ error: 'Too Many Requests', message: 'Slow down a little.' });
    }

    const rawBody = (request.body as any)?.body;
    if (typeof rawBody !== 'string') return bad(reply, 'Message body is required.');
    const body = rawBody.trim();
    if (!body || body.length > 500) {
      return bad(reply, 'Message must be 1 to 500 characters.');
    }

    if (await isBlockedEitherWay(user.id, friendId)) {
      return reply.status(403).send({ error: 'Forbidden', message: 'Cannot message this player.' });
    }
    if (!(await isFriend(user.id, friendId))) {
      return reply.status(403).send({ error: 'Forbidden', message: 'You can only message friends.' });
    }

    const ins = await pool.query(
      `INSERT INTO direct_messages (sender_id, recipient_id, body)
       VALUES ($1, $2, $3)
       RETURNING id, sender_id AS "senderId", recipient_id AS "recipientId",
                 body, read_at AS "readAt", created_at AS "createdAt"`,
      [user.id, friendId, body]
    );
    const msg = ins.rows[0];
    emitToUser(friendId, 'dm:new', msg);
    emitToUser(user.id, 'dm:new', msg);
    return reply.status(201).send({ message: msg });
  }));

  // Mark messages from a friend as read
  server.post('/v1/messages/:friendId/read', opts, route(async (user, request, reply) => {
    const { friendId } = request.params as any;
    if (!isUuid(friendId)) return bad(reply, 'Invalid friend id.');
    const marked = await pool.query(
      `UPDATE direct_messages SET read_at = NOW()
       WHERE sender_id = $1 AND recipient_id = $2 AND read_at IS NULL
       RETURNING id`,
      [friendId, user.id]
    );
    if (marked.rows.length > 0) {
      emitToUser(friendId, 'dm:read', { byUserId: user.id, at: new Date().toISOString() });
    }
    return { updated: marked.rows.length };
  }));

  // Invite a friend to a lobby room
  server.post('/v1/rooms/:code/invite', opts, route(async (user, request, reply) => {
    const code = String((request.params as any)?.code ?? '').trim().toUpperCase();
    const friendId = (request.body as any)?.friendId;
    if (!code) return bad(reply, 'Room code is required.');
    if (!isUuid(friendId)) return bad(reply, 'Invalid friend id.');
    if (!(await requireSocial(user.id, reply))) return;
    if (await isBlockedEitherWay(user.id, friendId)) {
      return reply.status(403).send({ error: 'Forbidden', message: 'Cannot invite this player.' });
    }
    if (!(await isFriend(user.id, friendId))) {
      return reply.status(403).send({ error: 'Forbidden', message: 'You can only invite friends.' });
    }

    const roomRes = await pool.query(
      `SELECT r.id, r.code, r.game_type AS "gameType", r.status
       FROM rooms r
       JOIN room_players rp ON rp.room_id = r.id AND rp.user_id = $2
       WHERE UPPER(r.code) = $1 LIMIT 1`,
      [code, user.id]
    );
    if (!roomRes.rows.length) {
      return reply.status(404).send({ error: 'Not Found', message: 'Room not found or you are not in it.' });
    }
    const room = roomRes.rows[0];
    if (room.status !== 'lobby') {
      return bad(reply, 'Room has already started.');
    }

    const ins = await pool.query(
      `INSERT INTO party_invites (room_id, from_user, to_user)
       VALUES ($1, $2, $3)
       ON CONFLICT (room_id, to_user) DO UPDATE SET created_at = NOW()
       RETURNING id, created_at AS "createdAt"`,
      [room.id, user.id, friendId]
    );
    const invite = {
      id: ins.rows[0].id,
      code: room.code,
      gameType: room.gameType,
      fromUserId: user.id,
      fromNickname: user.nickname,
      createdAt: ins.rows[0].createdAt,
    };
    emitToUser(friendId, 'party:invite', invite);
    return reply.status(201).send({ invite });
  }));

  // List active lobby invitations for the caller
  server.get('/v1/invites', opts, route(async (user) => {
    const res = await pool.query(
      `SELECT pi.id, r.code, r.game_type AS "gameType",
              u.id AS "fromUserId", u.nickname AS "fromNickname",
              pi.created_at AS "createdAt"
       FROM party_invites pi
       JOIN rooms r ON r.id = pi.room_id
       JOIN users u ON u.id = pi.from_user
       WHERE pi.to_user = $1 AND r.status = 'lobby'
         AND pi.created_at > NOW() - INTERVAL '2 hours'
         AND NOT EXISTS (SELECT 1 FROM blocks b WHERE (b.blocker_id = $1 AND b.blocked_id = u.id) OR (b.blocker_id = u.id AND b.blocked_id = $1))
       ORDER BY pi.created_at DESC
       LIMIT 20`,
      [user.id]
    );
    return { invites: res.rows };
  }));
}
