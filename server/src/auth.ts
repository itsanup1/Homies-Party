import { FastifyRequest, FastifyReply } from 'fastify';
import { firebaseAuth } from './firebase';
import { pool } from './db';
import type { DbUser } from './rooms';

export interface FirebaseUserData {
  uid: string;
  email?: string;
}

declare module 'fastify' {
  interface FastifyRequest {
    firebaseUser?: FirebaseUserData;
    dbUser?: DbUser | null;
  }
}

export async function authenticate(request: FastifyRequest, reply: FastifyReply): Promise<void> {
  const authHeader = request.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    await reply.status(401).send({
      error: 'Unauthorized',
      message: 'Missing or invalid Authorization header. Format must be Bearer <token>.',
    });
    return;
  }

  const token = authHeader.substring(7).trim();
  if (!token) {
    await reply.status(401).send({
      error: 'Unauthorized',
      message: 'Authentication token is missing.',
    });
    return;
  }

  try {
    const decoded = await firebaseAuth.verifyIdToken(token);
    request.firebaseUser = {
      uid: decoded.uid,
      email: decoded.email,
    };
  } catch (err: any) {
    await reply.status(401).send({
      error: 'Unauthorized',
      message: 'Invalid or expired authentication token.',
    });
    return;
  }

  // Load user & check suspension in one query so downstream getDbUser() / guest auth needs no second query.
  const userRes = await pool.query(
    'SELECT id, firebase_uid, nickname, avatar, bio, interests, favorite_games, show_presence, last_active_at, created_at, banned_at FROM users WHERE firebase_uid = $1',
    [request.firebaseUser.uid]
  );
  const dbUser = (userRes.rows[0] as DbUser | undefined) ?? null;
  request.dbUser = dbUser;
  if (dbUser?.banned_at) {
    await reply.status(403).send({ error: 'Forbidden', message: 'This account has been suspended.' });
  }
}
