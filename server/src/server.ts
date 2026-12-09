import dotenv from 'dotenv';
dotenv.config();

import Fastify from 'fastify';
import { pool } from './db';
import { authenticate } from './auth';
import { roomRoutes } from './rooms';
import { socialRoutes } from './social';
import { accountRoutes } from './account';
import { adminRoutes } from './admin';
import { startEventRetention } from './events';
import { eligibilityRoutes } from './eligibility';
import { progressRoutes } from './progress';
import { messageRoutes } from './messages';
import { discoverRoutes } from './discover';
import { startSweeper, stopSweeper } from './sweeper';
import { setupSocketIO } from './socket';
import { listGames } from './games/registry';

const server = Fastify({
  logger: {
    level: process.env.LOG_LEVEL || 'info',
    redact: ['req.headers.authorization'],
  },
});

// Browser testing (Flutter web on another port) or explicit CORS_ORIGIN needs CORS headers.
const corsOrigin = process.env.DEV_AUTH === 'true' ? '*' : (process.env.CORS_ORIGIN || '').trim();
if (corsOrigin) {
  const allowedOrigins = corsOrigin === '*' ? null : new Set(corsOrigin.split(',').map((s) => s.trim()).filter(Boolean));
  server.addHook('onRequest', async (request, reply) => {
    const reqOrigin = request.headers.origin;
    if (corsOrigin === '*') {
      reply.header('Access-Control-Allow-Origin', '*');
    } else if (reqOrigin && allowedOrigins?.has(reqOrigin)) {
      reply.header('Access-Control-Allow-Origin', reqOrigin);
      reply.header('Vary', 'Origin');
    }
    reply.header('Access-Control-Allow-Headers', 'Authorization, Content-Type');
    reply.header('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS');
    if (request.method === 'OPTIONS') return reply.status(204).send();
  });
}

server.addContentTypeParser('application/json', { parseAs: 'string' }, (_req, body, done) => {
  if (!body || (typeof body === 'string' && body.trim() === '')) {
    done(null, {});
    return;
  }
  try {
    const json = JSON.parse(body as string);
    done(null, json);
  } catch (err: any) {
    err.statusCode = 400;
    done(err, undefined);
  }
});

server.get('/health', async () => {
  return {
    status: 'ok',
    app: 'Homies Party Backend',
  };
});

server.get('/health/db', async (_request, reply) => {
  try {
    await pool.query('SELECT 1');
    return { db: 'ok' };
  } catch (error: any) {
    server.log.error(error);
    reply.status(500);
    const detail =
      error?.message ||
      (error?.aggregateErrors && error.aggregateErrors[0]?.message) ||
      error?.code ||
      'Database connection failed';
    return {
      db: 'error',
      message: detail,
    };
  }
});

// Readiness check: verifies database connectivity AND that migrations have created core tables.
server.get('/health/ready', async (_request, reply) => {
  try {
    const res = await pool.query<{ rooms: string | null }>(
      "SELECT to_regclass('public.rooms')::text AS rooms"
    );
    if (!res.rows[0]?.rooms) {
      return reply.status(503).send({
        status: 'not_ready',
        db: 'ok',
        schema: 'missing_migrations',
        message: 'Database connected, but migrations have not been run (npm run migrate:up).',
      });
    }
    return { status: 'ready', db: 'ok', schema: 'ok' };
  } catch (error: any) {
    return reply.status(503).send({
      status: 'not_ready',
      db: 'error',
      message: error?.message || 'Database connection failed.',
    });
  }
});

// Public multiplayer capability catalog for clients.
server.get('/v1/games', async () => {
  return { games: listGames() };
});

// POST /v1/auth/guest (needs login)
server.post('/v1/auth/guest', { preHandler: authenticate }, async (request, reply) => {
  try {
    const uid = request.firebaseUser!.uid;

    const findRes = await pool.query(
      'SELECT id, firebase_uid, nickname, avatar, bio, interests, favorite_games, show_presence, last_active_at, created_at FROM users WHERE firebase_uid = $1',
      [uid]
    );

    if (findRes.rows.length > 0) {
      return reply.send(findRes.rows[0]);
    }

    const randomDigits = Math.floor(1000 + Math.random() * 9000).toString();
    const nickname = `Guest${randomDigits}`;

    const insertRes = await pool.query(
      `INSERT INTO users (firebase_uid, nickname)
       VALUES ($1, $2)
       ON CONFLICT (firebase_uid) DO UPDATE SET firebase_uid = EXCLUDED.firebase_uid
       RETURNING id, firebase_uid, nickname, avatar, bio, interests, favorite_games, show_presence, last_active_at, created_at`,
      [uid, nickname]
    );

    return reply.status(201).send(insertRes.rows[0]);
  } catch (error: any) {
    server.log.error(error);
    return reply.status(500).send({
      error: 'Internal Server Error',
      message: 'Failed to authenticate guest user.',
    });
  }
});

// GET /v1/me (needs login)
server.get('/v1/me', { preHandler: authenticate }, async (request, reply) => {
  try {
    const uid = request.firebaseUser!.uid;

    const userRes = await pool.query(
      'SELECT id, firebase_uid, nickname, avatar, bio, interests, favorite_games, show_presence, last_active_at, created_at FROM users WHERE firebase_uid = $1',
      [uid]
    );

    if (userRes.rows.length === 0) {
      return reply.status(404).send({
        error: 'Not Found',
        message: 'User profile not found.',
      });
    }

    return reply.send(userRes.rows[0]);
  } catch (error: any) {
    server.log.error(error);
    return reply.status(500).send({
      error: 'Internal Server Error',
      message: 'Failed to retrieve profile.',
    });
  }
});

// PATCH /v1/me (needs login)
server.patch('/v1/me', { preHandler: authenticate }, async (request, reply) => {
  try {
    const body = request.body as Record<string, any> | undefined;

    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return reply.status(400).send({
        error: 'Bad Request',
        message: 'Request body must be a JSON object.',
      });
    }

    const { nickname, avatar, bio, interests, favorite_games, show_presence } = body;

    if (
      nickname === undefined &&
      avatar === undefined &&
      bio === undefined &&
      interests === undefined &&
      favorite_games === undefined &&
      show_presence === undefined
    ) {
      return reply.status(400).send({
        error: 'Bad Request',
        message: 'At least one profile field must be provided.',
      });
    }

    if (nickname !== undefined) {
      if (typeof nickname !== 'string' || nickname.trim().length < 2 || nickname.trim().length > 20) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'Nickname must be a string between 2 and 20 characters.',
        });
      }
    }

    if (avatar !== undefined) {
      if (typeof avatar !== 'string' || avatar.length > 30) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'Avatar must be a string up to 30 characters.',
        });
      }
    }

    if (bio !== undefined) {
      if (typeof bio !== 'string' || bio.length > 160) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'Bio must be a string up to 160 characters.',
        });
      }
    }

    const validateTags = (val: unknown, name: string): string[] | null => {
      if (!Array.isArray(val) || val.length > 10) return null;
      const out: string[] = [];
      for (const item of val) {
        if (typeof item !== 'string') return null;
        const t = item.trim();
        if (!t || t.length > 24) return null;
        out.push(t);
      }
      return out;
    };

    let cleanInterests: string[] | undefined;
    if (interests !== undefined) {
      const parsed = validateTags(interests, 'interests');
      if (!parsed) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'interests must be an array of up to 10 strings (max 24 chars each).',
        });
      }
      cleanInterests = parsed;
    }

    let cleanFavGames: string[] | undefined;
    if (favorite_games !== undefined) {
      const parsed = validateTags(favorite_games, 'favorite_games');
      if (!parsed) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'favorite_games must be an array of up to 10 strings (max 24 chars each).',
        });
      }
      cleanFavGames = parsed;
    }

    if (show_presence !== undefined && typeof show_presence !== 'boolean') {
      return reply.status(400).send({
        error: 'Bad Request',
        message: 'show_presence must be a boolean.',
      });
    }

    const uid = request.firebaseUser!.uid;
    const updates: string[] = [];
    const values: any[] = [];
    let idx = 1;

    if (nickname !== undefined) {
      updates.push(`nickname = $${idx++}`);
      values.push(nickname.trim());
    }
    if (avatar !== undefined) {
      updates.push(`avatar = $${idx++}`);
      values.push(avatar);
    }
    if (bio !== undefined) {
      updates.push(`bio = $${idx++}`);
      values.push(bio.trim());
    }
    if (cleanInterests !== undefined) {
      updates.push(`interests = $${idx++}`);
      values.push(cleanInterests);
    }
    if (cleanFavGames !== undefined) {
      updates.push(`favorite_games = $${idx++}`);
      values.push(cleanFavGames);
    }
    if (show_presence !== undefined) {
      updates.push(`show_presence = $${idx++}`);
      values.push(show_presence);
    }

    values.push(uid);

    const query = `
      UPDATE users
      SET ${updates.join(', ')}
      WHERE firebase_uid = $${idx}
      RETURNING id, firebase_uid, nickname, avatar, bio, interests, favorite_games, show_presence, last_active_at, created_at
    `;

    const updateRes = await pool.query(query, values);

    if (updateRes.rows.length === 0) {
      return reply.status(404).send({
        error: 'Not Found',
        message: 'User profile not found.',
      });
    }

    return reply.send(updateRes.rows[0]);
  } catch (error: any) {
    server.log.error(error);
    return reply.status(500).send({
      error: 'Internal Server Error',
      message: 'Failed to update profile.',
    });
  }
});

server.register(roomRoutes);
server.register(socialRoutes);
server.register(accountRoutes);
server.register(eligibilityRoutes);
server.register(progressRoutes);
server.register(messageRoutes);
server.register(discoverRoutes);
if ((process.env.ADMIN_TOKEN ?? '').length >= 16) {
  server.register(adminRoutes, { token: process.env.ADMIN_TOKEN as string });
}

export const io = setupSocketIO(server.server);

const port = Number(process.env.PORT) || 3000;
const host = process.env.HOST || '0.0.0.0';

export const start = async () => {
  try {
    if (!process.env.DATABASE_URL) {
      console.warn('WARNING: DATABASE_URL is not set. Database-backed routes will fail until configured in server/.env.');
    }
    await server.listen({ port, host });
    startEventRetention();
    if (process.env.DISABLE_SWEEPER !== 'true') startSweeper();
    console.log(`Server listening on http://${host}:${port}`);
  } catch (err) {
    server.log.error(err);
    process.exit(1);
  }
};

let shuttingDown = false;
async function shutdown(signal: string): Promise<void> {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`Received ${signal}, shutting down gracefully...`);
  stopSweeper();
  await new Promise<void>((resolve) => io.close(() => resolve())).catch(() => {});
  await server.close().catch(() => {});
  await pool.end().catch(() => {});
  process.exit(0);
}

process.once('SIGINT', () => { void shutdown('SIGINT'); });
process.once('SIGTERM', () => { void shutdown('SIGTERM'); });

start();
