-- Up Migration
-- Additive only: extends users profile and adds tables for presence, DMs,
-- anonymous Mystery/Conversation rooms, intent discovery, party invites,
-- achievements, and admin audit history.

ALTER TABLE users ADD COLUMN IF NOT EXISTS bio TEXT NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN IF NOT EXISTS interests TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE users ADD COLUMN IF NOT EXISTS favorite_games TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE users ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE users ADD COLUMN IF NOT EXISTS show_presence BOOLEAN NOT NULL DEFAULT true;

-- 1-on-1 Private Text Messaging (friends only, never blocked)
CREATE TABLE IF NOT EXISTS direct_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  body TEXT NOT NULL,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (sender_id <> recipient_id)
);
CREATE INDEX IF NOT EXISTS dm_pair_idx
  ON direct_messages (LEAST(sender_id, recipient_id), GREATEST(sender_id, recipient_id), created_at DESC);
CREATE INDEX IF NOT EXISTS dm_unread_idx
  ON direct_messages (recipient_id, sender_id) WHERE read_at IS NULL;

-- Anonymous Mystery Rooms & Conversation Rooms
CREATE TABLE IF NOT EXISTS social_rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  category TEXT NOT NULL,
  is_anonymous BOOLEAN NOT NULL DEFAULT true,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS social_room_members (
  room_id UUID NOT NULL REFERENCES social_rooms(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  alias TEXT NOT NULL,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (room_id, user_id),
  UNIQUE (room_id, alias)
);

CREATE TABLE IF NOT EXISTS social_room_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES social_rooms(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  alias TEXT NOT NULL,
  body TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS social_room_msg_idx ON social_room_messages (room_id, created_at DESC);

CREATE TABLE IF NOT EXISTS social_room_mutes (
  muter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  muted_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (muter_id, muted_id),
  CHECK (muter_id <> muted_id)
);

-- Consent-based identity reveal / Meet Again between two Mystery Room members
CREATE TABLE IF NOT EXISTS social_room_reveals (
  room_id UUID NOT NULL REFERENCES social_rooms(id) ON DELETE CASCADE,
  from_user UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  to_user UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (room_id, from_user, to_user),
  CHECK (from_user <> to_user)
);

-- Intent-based Gaming Buddies & Quick Encounters
CREATE TABLE IF NOT EXISTS discover_intents (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  intent TEXT NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Party Invitations sent to Friends
CREATE TABLE IF NOT EXISTS party_invites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
  from_user UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  to_user UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (room_id, to_user),
  CHECK (from_user <> to_user)
);
CREATE INDEX IF NOT EXISTS party_invites_to_idx ON party_invites (to_user, created_at DESC);

-- Server-verified Achievements
CREATE TABLE IF NOT EXISTS user_achievements (
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  achievement_id TEXT NOT NULL,
  unlocked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, achievement_id)
);

-- Admin Audit Log
CREATE TABLE IF NOT EXISTS admin_audit_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  action TEXT NOT NULL,
  target_id TEXT,
  details JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS admin_audit_created_idx ON admin_audit_log (created_at DESC);

-- Seed themed Mystery Rooms and Conversation Rooms idempotently
INSERT INTO social_rooms (slug, title, description, category, is_anonymous) VALUES
  ('2am-club', '2 AM Club', 'Late night anonymous thoughts, chill prompts, and mellow text chats.', 'mystery', true),
  ('childhood-exe', 'Childhood.exe', 'Nostalgia trivia, retro games, and 2000s arcade memories.', 'mystery', true),
  ('hot-takes', 'Hot Takes', 'Share your boldest gaming and pop-culture opinions anonymously.', 'mystery', true),
  ('unpopular-opinions', 'Unpopular Opinions', 'Friendly debates on games, food, and movies with temporary aliases.', 'mystery', true),
  ('music-memories', 'Music & Memories', 'Songs that bring back old couch co-op nights.', 'conversation', true),
  ('random-conversations', 'Random Conversations', 'Text-only moderated casual hangout space for 18+ players.', 'conversation', false)
ON CONFLICT (slug) DO NOTHING;
