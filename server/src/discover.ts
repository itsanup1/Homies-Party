import { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { randomInt } from 'crypto';
import { pool } from './db';
import { authenticate } from './auth';
import { getDbUser, DbUser } from './rooms';
import { limiter } from './ratelimit';
import { requireSocial } from './eligibility';
import { REPORT_REASONS } from './social';
import { emitToUser, io } from './socket';

const ADJECTIVES = ['Neon', 'Midnight', 'Pixel', 'Velvet', 'Cosmic', 'Retro', 'Cobalt', 'Solar', 'Lunar', 'Chill'];
const NOUNS = ['Fox', 'Panda', 'Owl', 'Cat', 'Lynx', 'Wolf', 'Hawk', 'Bear', 'Otter', 'Raven'];
const INTENTS = ['play', 'chat', 'chill', 'surprise'];

const bad = (reply: FastifyReply, message: string) =>
  reply.status(400).send({ error: 'Bad Request', message });

function generateAlias(): string {
  const adj = ADJECTIVES[randomInt(ADJECTIVES.length)];
  const noun = NOUNS[randomInt(NOUNS.length)];
  const num = randomInt(10, 99);
  return `${adj}${noun}#${num}`;
}

export async function discoverRoutes(server: FastifyInstance): Promise<void> {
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

  // List themed Mystery Rooms & Conversation Rooms with live member counts
  server.get('/v1/discover/rooms', opts, route(async (user, request, reply) => {
    if (!(await requireSocial(user.id, reply))) return;
    const res = await pool.query(
      `SELECT sr.id, sr.slug, sr.title, sr.description, sr.category,
              sr.is_anonymous AS "isAnonymous",
              (SELECT COUNT(*)::int FROM social_room_members m
               WHERE m.room_id = sr.id AND m.last_seen_at > NOW() - INTERVAL '30 minutes') AS "memberCount"
       FROM social_rooms sr
       WHERE sr.is_active = true
       ORDER BY sr.created_at ASC`
    );
    return { rooms: res.rows };
  }));

  // Join a Mystery or Conversation Room (assigns temporary alias; never leaks real IDs in anonymous rooms)
  server.post('/v1/discover/rooms/:slug/join', opts, route(async (user, request, reply) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    if (!(await requireSocial(user.id, reply))) return;

    const roomRes = await pool.query(
      'SELECT id, slug, title, description, category, is_anonymous AS "isAnonymous" FROM social_rooms WHERE slug = $1 AND is_active = true LIMIT 1',
      [slug]
    );
    if (!roomRes.rows.length) {
      return reply.status(404).send({ error: 'Not Found', message: 'Room not found.' });
    }
    const room = roomRes.rows[0];

    let memberRes = await pool.query(
      'SELECT alias FROM social_room_members WHERE room_id = $1 AND user_id = $2',
      [room.id, user.id]
    );
    let alias: string;
    if (memberRes.rows.length) {
      alias = memberRes.rows[0].alias;
      await pool.query(
        'UPDATE social_room_members SET last_seen_at = NOW() WHERE room_id = $1 AND user_id = $2',
        [room.id, user.id]
      );
    } else {
      alias = room.isAnonymous ? generateAlias() : user.nickname;
      for (let attempt = 0; attempt < 5; attempt++) {
        try {
          await pool.query(
            'INSERT INTO social_room_members (room_id, user_id, alias) VALUES ($1, $2, $3)',
            [room.id, user.id, attempt === 0 ? alias : `${alias}_${randomInt(10, 99)}`]
          );
          if (attempt > 0) alias = `${alias}_${randomInt(10, 99)}`;
          break;
        } catch {
          alias = generateAlias();
        }
      }
      memberRes = await pool.query(
        'SELECT alias FROM social_room_members WHERE room_id = $1 AND user_id = $2',
        [room.id, user.id]
      );
      alias = memberRes.rows[0].alias;
    }

    const membersRes = await pool.query(
      `SELECT m.alias, (m.user_id = $2) AS "isMe"
       FROM social_room_members m
       WHERE m.room_id = $1 AND m.last_seen_at > NOW() - INTERVAL '30 minutes'
         AND NOT EXISTS (SELECT 1 FROM blocks b WHERE (b.blocker_id = $2 AND b.blocked_id = m.user_id) OR (b.blocker_id = m.user_id AND b.blocked_id = $2))
         AND NOT EXISTS (SELECT 1 FROM social_room_mutes mu WHERE mu.muter_id = $2 AND mu.muted_id = m.user_id)
       ORDER BY m.joined_at ASC`,
      [room.id, user.id]
    );

    const msgsRes = await pool.query(
      `SELECT msg.id, msg.alias, msg.body, msg.created_at AS "createdAt",
              (msg.sender_id = $2) AS "isMe"
       FROM social_room_messages msg
       WHERE msg.room_id = $1
         AND NOT EXISTS (SELECT 1 FROM blocks b WHERE (b.blocker_id = $2 AND b.blocked_id = msg.sender_id) OR (b.blocker_id = msg.sender_id AND b.blocked_id = $2))
         AND NOT EXISTS (SELECT 1 FROM social_room_mutes mu WHERE mu.muter_id = $2 AND mu.muted_id = msg.sender_id)
       ORDER BY msg.created_at DESC
       LIMIT 40`,
      [room.id, user.id]
    );

    return {
      room,
      alias,
      members: membersRes.rows,
      messages: msgsRes.rows.reverse(),
    };
  }));

  // Leave a Mystery or Conversation Room
  server.post('/v1/discover/rooms/:slug/leave', opts, route(async (user, request) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    await pool.query(
      `DELETE FROM social_room_members
       WHERE user_id = $1 AND room_id = (SELECT id FROM social_rooms WHERE slug = $2 LIMIT 1)`,
      [user.id, slug]
    );
    return { left: true };
  }));

  // Post a validated, rate-limited message to a Mystery or Conversation Room
  server.post('/v1/discover/rooms/:slug/messages', opts, route(async (user, request, reply) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    if (!(await requireSocial(user.id, reply))) return;
    if (!limiter.allow(`sroom:${user.id}`, 10, 20_000)) {
      return reply.status(429).send({ error: 'Too Many Requests', message: 'Slow down a little.' });
    }

    const rawBody = (request.body as any)?.body;
    if (typeof rawBody !== 'string') return bad(reply, 'Message body is required.');
    const body = rawBody.trim().replace(/[\x00-\x1F\x7F]/g, '');
    if (!body || body.length > 300) {
      return bad(reply, 'Message must be 1 to 300 characters.');
    }

    const memberRes = await pool.query(
      `SELECT sr.id AS room_id, m.alias
       FROM social_rooms sr
       JOIN social_room_members m ON m.room_id = sr.id AND m.user_id = $2
       WHERE sr.slug = $1 AND sr.is_active = true LIMIT 1`,
      [slug, user.id]
    );
    if (!memberRes.rows.length) {
      return reply.status(403).send({ error: 'Forbidden', message: 'Join the room before sending messages.' });
    }
    const { room_id, alias } = memberRes.rows[0];
    await pool.query(
      'UPDATE social_room_members SET last_seen_at = NOW() WHERE room_id = $1 AND user_id = $2',
      [room_id, user.id]
    );

    const ins = await pool.query(
      `INSERT INTO social_room_messages (room_id, sender_id, alias, body)
       VALUES ($1, $2, $3, $4)
       RETURNING id, alias, body, created_at AS "createdAt"`,
      [room_id, user.id, alias, body]
    );
    const msg = ins.rows[0];

    // Deliver over Socket.IO excluding users who muted or blocked the sender
    if (io) {
      const hiddenFrom = new Set<string>([
        ...(await pool.query('SELECT muter_id FROM social_room_mutes WHERE muted_id = $1', [user.id])).rows.map((r: any) => r.muter_id),
        ...(await pool.query('SELECT blocker_id FROM blocks WHERE blocked_id = $1', [user.id])).rows.map((r: any) => r.blocker_id),
        ...(await pool.query('SELECT blocked_id FROM blocks WHERE blocker_id = $1', [user.id])).rows.map((r: any) => r.blocked_id),
      ]);
      for (const s of await io.in(`social:${slug}`).fetchSockets()) {
        const targetId = (s.data as any).user?.id;
        if (!targetId || hiddenFrom.has(targetId)) continue;
        s.emit('social:message', { slug, ...msg, isMe: targetId === user.id });
      }
    }

    return reply.status(201).send({ message: { ...msg, isMe: true } });
  }));

  // Mute another member by temporary alias inside a room
  server.post('/v1/discover/rooms/:slug/mute', opts, route(async (user, request, reply) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    const alias = String((request.body as any)?.alias ?? '').trim();
    if (!alias) return bad(reply, 'Alias is required.');

    const target = await pool.query(
      `SELECT m.user_id FROM social_room_members m
       JOIN social_rooms sr ON sr.id = m.room_id
       WHERE sr.slug = $1 AND m.alias = $2 LIMIT 1`,
      [slug, alias]
    );
    if (!target.rows.length) return reply.status(404).send({ error: 'Not Found', message: 'Member not found.' });
    const targetId = target.rows[0].user_id;
    if (targetId === user.id) return bad(reply, 'Cannot mute yourself.');

    await pool.query(
      'INSERT INTO social_room_mutes (muter_id, muted_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [user.id, targetId]
    );
    return { muted: true, alias };
  }));

  // Block or report another member by temporary alias (never exposes their real identity)
  server.post('/v1/discover/rooms/:slug/report', opts, route(async (user, request, reply) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    const alias = String((request.body as any)?.alias ?? '').trim();
    const reason = String((request.body as any)?.reason ?? 'other');
    const details = typeof (request.body as any)?.details === 'string' ? (request.body as any).details.trim().slice(0, 300) : null;
    const alsoBlock = Boolean((request.body as any)?.block);

    if (!alias) return bad(reply, 'Alias is required.');
    if (!REPORT_REASONS.includes(reason)) return bad(reply, 'Invalid report reason.');
    if (!limiter.allow(`sreport:${user.id}`, 5, 3_600_000)) {
      return reply.status(429).send({ error: 'Too Many Requests', message: 'Too many reports.' });
    }

    const target = await pool.query(
      `SELECT m.user_id FROM social_room_members m
       JOIN social_rooms sr ON sr.id = m.room_id
       WHERE sr.slug = $1 AND m.alias = $2 LIMIT 1`,
      [slug, alias]
    );
    if (!target.rows.length) return reply.status(404).send({ error: 'Not Found', message: 'Member not found.' });
    const targetId = target.rows[0].user_id;
    if (targetId === user.id) return bad(reply, 'Cannot report yourself.');

    await pool.query(
      `INSERT INTO reports (reporter_id, reported_id, reason, details)
       VALUES ($1, $2, $3, $4)`,
      [user.id, targetId, reason, details ? `[room:${slug}] ${details}` : `[room:${slug}]`]
    );
    if (alsoBlock) {
      await pool.query(
        'INSERT INTO blocks (blocker_id, blocked_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [user.id, targetId]
      );
      await pool.query(
        'DELETE FROM friendships WHERE user_a = LEAST($1::uuid, $2::uuid) AND user_b = GREATEST($1::uuid, $2::uuid)',
        [user.id, targetId]
      );
    }
    return reply.status(201).send({ reported: true, blocked: alsoBlock });
  }));

  // Consent-based identity reveal ("Meet Again") inside an anonymous Mystery Room
  server.post('/v1/discover/rooms/:slug/reveal', opts, route(async (user, request, reply) => {
    const slug = String((request.params as any)?.slug ?? '').trim().toLowerCase();
    const alias = String((request.body as any)?.alias ?? '').trim();
    if (!alias) return bad(reply, 'Alias is required.');
    if (!(await requireSocial(user.id, reply))) return;

    const target = await pool.query(
      `SELECT sr.id AS room_id, m.user_id, u.nickname, u.avatar
       FROM social_room_members m
       JOIN social_rooms sr ON sr.id = m.room_id
       JOIN users u ON u.id = m.user_id
       WHERE sr.slug = $1 AND m.alias = $2 LIMIT 1`,
      [slug, alias]
    );
    if (!target.rows.length) return reply.status(404).send({ error: 'Not Found', message: 'Member not found.' });
    const { room_id, user_id: targetId, nickname, avatar } = target.rows[0];
    if (targetId === user.id) return bad(reply, 'Cannot reveal to yourself.');

    const blocked = await pool.query(
      'SELECT 1 FROM blocks WHERE (blocker_id = $1 AND blocked_id = $2) OR (blocker_id = $2 AND blocked_id = $1) LIMIT 1',
      [user.id, targetId]
    );
    if (blocked.rows.length) {
      return reply.status(403).send({ error: 'Forbidden', message: 'Cannot connect with this user.' });
    }

    await pool.query(
      'INSERT INTO social_room_reveals (room_id, from_user, to_user) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING',
      [room_id, user.id, targetId]
    );
    const reverse = await pool.query(
      'SELECT 1 FROM social_room_reveals WHERE room_id = $1 AND from_user = $2 AND to_user = $3 LIMIT 1',
      [room_id, targetId, user.id]
    );
    if (reverse.rows.length > 0) {
      // Mutual consent! Connect them in recent_players & friendships
      await pool.query(
        `INSERT INTO recent_players (user_id, other_id) VALUES ($1, $2), ($2, $1)
         ON CONFLICT (user_id, other_id) DO UPDATE SET last_played_at = NOW()`,
        [user.id, targetId]
      );
      await pool.query(
        'INSERT INTO friendships (user_a, user_b) VALUES (LEAST($1::uuid, $2::uuid), GREATEST($1::uuid, $2::uuid)) ON CONFLICT DO NOTHING',
        [user.id, targetId]
      );
      emitToUser(targetId, 'social:revealed', {
        slug,
        user: { userId: user.id, nickname: user.nickname, avatar: user.avatar },
      });
      return { mutual: true, user: { userId: targetId, nickname, avatar } };
    }
    return { mutual: false };
  }));

  // Intent-based Gaming Buddies (real active users only, never simulated!)
  server.post('/v1/discover/intent', opts, route(async (user, request, reply) => {
    if (!(await requireSocial(user.id, reply))) return;
    const intent = String((request.body as any)?.intent ?? '').trim().toLowerCase();
    const note = typeof (request.body as any)?.note === 'string' ? (request.body as any).note.trim().slice(0, 80) : '';
    if (!INTENTS.includes(intent)) return bad(reply, `intent must be one of: ${INTENTS.join(', ')}.`);

    await pool.query(
      `INSERT INTO discover_intents (user_id, intent, note, updated_at)
       VALUES ($1, $2, $3, NOW())
       ON CONFLICT (user_id) DO UPDATE SET intent = EXCLUDED.intent, note = EXCLUDED.note, updated_at = NOW()`,
      [user.id, intent, note]
    );

    const buddies = await pool.query(
      `SELECT di.user_id AS "userId", u.nickname, u.avatar, u.interests, di.intent, di.note, di.updated_at AS "updatedAt"
       FROM discover_intents di
       JOIN users u ON u.id = di.user_id
       WHERE di.user_id <> $1
         AND u.banned_at IS NULL
         AND di.updated_at > NOW() - INTERVAL '15 minutes'
         AND NOT EXISTS (SELECT 1 FROM blocks b WHERE (b.blocker_id = $1 AND b.blocked_id = di.user_id) OR (b.blocker_id = di.user_id AND b.blocked_id = $1))
       ORDER BY (di.intent = $2) DESC, di.updated_at DESC
       LIMIT 20`,
      [user.id, intent]
    );
    return { intent, buddies: buddies.rows };
  }));

  server.get('/v1/discover/buddies', opts, route(async (user, request, reply) => {
    if (!(await requireSocial(user.id, reply))) return;
    const buddies = await pool.query(
      `SELECT di.user_id AS "userId", u.nickname, u.avatar, u.interests, di.intent, di.note, di.updated_at AS "updatedAt"
       FROM discover_intents di
       JOIN users u ON u.id = di.user_id
       WHERE di.user_id <> $1
         AND u.banned_at IS NULL
         AND di.updated_at > NOW() - INTERVAL '15 minutes'
         AND NOT EXISTS (SELECT 1 FROM blocks b WHERE (b.blocker_id = $1 AND b.blocked_id = di.user_id) OR (b.blocker_id = di.user_id AND b.blocked_id = $1))
       ORDER BY di.updated_at DESC
       LIMIT 20`,
      [user.id]
    );
    return { buddies: buddies.rows };
  }));
}
