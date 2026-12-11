// Online Would You Rather, mirroring the wholesome prompt deck and majority
// scoring of lib/would_you_rather/wyr_logic.dart. Each player votes secretly
// in parallel; votes stay hidden on the server until everyone active has voted.
import { randomInt } from 'crypto';
import { GameModule, GameResult, isOver } from './types';
import { RoundState, finishByScores, settleLeavers } from './simultaneous';

export const VOTE_MS = 25_000;
export const REVEAL_MS = 8_000;
export const ROUNDS = 5;

export interface WyrPrompt {
  a: string;
  b: string;
}

export const WYR_PROMPTS: WyrPrompt[] = [
  { a: 'Have fingers as long as spaghetti', b: 'Have toes as small as peas' },
  { a: 'Always walk backwards', b: 'Always talk in rhymes' },
  { a: 'Ride a dragon to school', b: 'Have a unicorn as a pet' },
  { a: 'Be able to talk to animals', b: 'Be able to fly slowly' },
  { a: 'Eat pizza for every meal', b: 'Eat pancakes for every meal' },
  { a: 'Live in a treehouse', b: 'Live in a lighthouse' },
  { a: 'Have a pet dinosaur the size of a cat', b: 'Have a pet cat the size of a dinosaur' },
  { a: 'Never have to sleep', b: 'Sleep anywhere, instantly' },
  { a: 'Be a famous movie star', b: 'Be a famous video game character' },
  { a: 'Have a rewind button for your day', b: 'Have a pause button for your day' },
  { a: 'Wear a clown wig every day', b: 'Wear a superhero cape every day' },
  { a: 'Only be able to whisper', b: 'Only be able to shout' },
  { a: 'Have a robot butler', b: 'Have a talking parrot assistant' },
  { a: 'Be tiny for a day', b: 'Be giant for a day' },
  { a: 'Explore the deep ocean', b: 'Explore outer space' },
  { a: 'Always know the time', b: 'Always know the weather' },
  { a: 'Win every board game you play', b: 'Win every guessing game you play' },
  { a: 'Have a snowball fight that never ends', b: 'Have a water balloon fight that never ends' },
  { a: 'Eat only sweet food forever', b: 'Eat only salty food forever' },
  { a: 'Have a bouncy castle at home', b: 'Have a swimming pool at home' },
  { a: 'Be able to jump super high', b: 'Be able to run super fast' },
  { a: 'Have a secret door in your room', b: 'Have a slide instead of stairs' },
  { a: 'Spend a day as a cat', b: 'Spend a day as a dog' },
  { a: 'Hear music whenever you walk', b: 'See confetti whenever you clap' },
  { a: 'Be the best at karaoke', b: 'Be the best at dancing' },
  { a: 'Live in a castle', b: 'Live in a spaceship' },
  { a: 'Have a pocket-sized elephant', b: 'Have a giant hamster' },
  { a: 'Never lose your phone charger', b: 'Never lose your socks' },
  { a: 'Cook like a top chef', b: 'Draw like a famous artist' },
  { a: 'Have invisible ink hands', b: 'Have glow-in-the-dark hair' },
  { a: 'Travel by hot air balloon', b: 'Travel by submarine' },
  { a: 'Have ice cream rain once a year', b: 'Have a chocolate fountain at home' },
  { a: 'Be a pirate captain', b: 'Be a space explorer' },
  { a: 'Have a jetpack', b: 'Have a teleporter that only goes 10 metres' },
  { a: 'Always have the perfect snack', b: 'Always have the perfect playlist' },
  { a: 'Be a master of hide and seek', b: 'Be a master of tag' },
  { a: 'Meet a friendly alien', b: 'Meet a friendly ghost' },
  { a: 'Have a giant slide to anywhere', b: 'Have a trampoline floor everywhere' },
  { a: 'Wear shoes that sing', b: 'Wear a hat that tells jokes' },
  { a: 'Be a brilliant inventor', b: 'Be a brilliant detective' },
];

export interface WyrReveal {
  countA: number;
  countB: number;
  /** 0 for A, 1 for B, -1 for tie. */
  majority: number;
  votes: Record<string, number>;
  gained: Record<string, number>;
}

export interface WyrState extends RoundState {
  phase: 'vote' | 'reveal';
  prompt: WyrPrompt;
  /** User IDs who already voted this round (never what they picked). */
  voted: string[];
  /** User IDs ready to advance out of the reveal phase early. */
  readyNext: string[];
  /** Populated only for the viewing player during vote/reveal. */
  myVote?: number | null;
  reveal: WyrReveal | null;
  _votes: Record<string, number>;
  _used: number[];
}

function startPrompt(state: WyrState, now: number): void {
  const unused = WYR_PROMPTS.map((_, i) => i).filter((i) => !state._used.includes(i));
  const pool = unused.length > 0 ? unused : WYR_PROMPTS.map((_, i) => i);
  const pick = pool[randomInt(0, pool.length)];
  state._used = [...state._used, pick];
  state.round += 1;
  state.phase = 'vote';
  state.prompt = { ...WYR_PROMPTS[pick] };
  state.voted = [];
  state.readyNext = [];
  state.reveal = null;
  state._votes = {};
  state.turnDeadline = now + VOTE_MS;
}

function toReveal(state: WyrState, now: number): void {
  let countA = 0;
  let countB = 0;
  for (const choice of Object.values(state._votes)) {
    if (choice === 0) countA += 1;
    else if (choice === 1) countB += 1;
  }
  const majority = countA === countB ? -1 : countA > countB ? 0 : 1;
  const gained: Record<string, number> = Object.fromEntries(state.players.map((p) => [p.userId, 0]));
  if (majority !== -1) {
    for (const [id, choice] of Object.entries(state._votes)) {
      if (choice === majority) {
        gained[id] = 1;
        state.scores[id] = (state.scores[id] ?? 0) + 1;
      }
    }
  }
  state.reveal = {
    countA,
    countB,
    majority,
    votes: { ...state._votes },
    gained,
  };
  state.readyNext = [];
  state.phase = 'reveal';
  state.turnDeadline = now + REVEAL_MS;
}

function advance(state: WyrState, now: number): void {
  if (state.phase === 'vote') {
    toReveal(state, now);
  } else if (state.round >= state.rounds) {
    finishByScores(state);
  } else {
    startPrompt(state, now);
  }
}

function clone(s: WyrState): WyrState {
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    scores: { ...s.scores },
    prompt: { ...s.prompt },
    voted: [...s.voted],
    readyNext: [...s.readyNext],
    reveal: s.reveal
      ? {
          ...s.reveal,
          votes: { ...s.reveal.votes },
          gained: { ...s.reveal.gained },
        }
      : null,
    _votes: { ...s._votes },
    _used: [...s._used],
  };
}

export const wyr: GameModule<WyrState> = {
  id: 'wyr',
  minPlayers: 2,
  maxPlayers: 8,

  init(userIds, now, version = 0) {
    if (userIds.length < 2 || userIds.length > 8) {
      throw new Error('Would You Rather needs 2 to 8 players.');
    }
    const state: WyrState = {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      winnerId: null,
      draw: false,
      version,
      turnDeadline: now,
      simultaneous: true,
      round: 0,
      rounds: ROUNDS,
      scores: Object.fromEntries(userIds.map((u) => [u, 0])),
      phase: 'vote',
      prompt: { ...WYR_PROMPTS[0] },
      voted: [],
      readyNext: [],
      reveal: null,
      _votes: {},
      _used: [],
    };
    startPrompt(state, now);
    return state;
  },

  projectState(state, viewerUserId) {
    return {
      ...state,
      myVote: state._votes[viewerUserId] ?? null,
    };
  },

  move(prev, userId, input, ctx): GameResult<WyrState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (!prev.players.some((p) => p.userId === userId)) {
      return { error: 'You are not in this game.' };
    }
    const state = clone(prev);
    if (settleLeavers(state, ctx.active)) {
      state.version++;
      return { state };
    }

    const activeIds = state.players.map((p) => p.userId).filter((id) => ctx.active.has(id));
    const body = (input && typeof input === 'object' ? input : null) as
      | { option?: unknown; next?: unknown }
      | null;

    if (state.phase === 'vote') {
      const option = body?.option;
      if (option !== 0 && option !== 1) {
        return { error: 'Pick option A or option B.' };
      }
      if (state._votes[userId] !== undefined) {
        return { error: 'You already voted this round.' };
      }
      state._votes[userId] = option;
      state.voted.push(userId);
      if (activeIds.every((id) => state._votes[id] !== undefined)) {
        advance(state, ctx.now);
      }
    } else if (state.phase === 'reveal') {
      if (body?.next !== true) {
        return { error: 'Wait for the next question.' };
      }
      if (state.readyNext.includes(userId)) {
        return { error: 'Already ready for the next question.' };
      }
      state.readyNext.push(userId);
      if (activeIds.every((id) => state.readyNext.includes(id))) {
        advance(state, ctx.now);
      }
    }

    state.version++;
    return { state };
  },

  skip(prev, active, now): GameResult<WyrState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (now < prev.turnDeadline) return { error: 'The phase has not expired yet.' };
    const state = clone(prev);
    if (!settleLeavers(state, active)) {
      advance(state, now);
    }
    state.version++;
    return { state };
  },
};

