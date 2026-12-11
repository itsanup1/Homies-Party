// Classic Carrom rules & deterministic 240Hz physics, mirroring
// lib/carrom/carrom_config.dart, carrom_physics.dart, carrom_board_layout.dart,
// and carrom_controller.dart.
import { BaseState, GameModule, GameResult, isOver } from './types';

export const BOARD_SIZE = 800.0;
export const FRAME_THICKNESS = 48.0;
export const PLAYABLE_MIN = FRAME_THICKNESS;
export const PLAYABLE_MAX = BOARD_SIZE - FRAME_THICKNESS;

export const POCKET_RADIUS = 34.0;
export const POCKET_INSET = 76.0;
export const POCKETS: readonly [number, number][] = [
  [POCKET_INSET, POCKET_INSET],
  [BOARD_SIZE - POCKET_INSET, POCKET_INSET],
  [POCKET_INSET, BOARD_SIZE - POCKET_INSET],
  [BOARD_SIZE - POCKET_INSET, BOARD_SIZE - POCKET_INSET],
];

export const CENTER_X = 400.0;
export const CENTER_Y = 400.0;

export const PLAYER1_BASELINE_Y = 640.0;
export const PLAYER2_BASELINE_Y = 160.0;
export const BASELINE_MIN_X = 220.0;
export const BASELINE_MAX_X = 580.0;

export const COIN_RADIUS = 15.0;
export const COIN_MASS = 1.0;
export const STRIKER_RADIUS = 21.0;
export const STRIKER_MASS = 3.0;

export const FRICTION_DECEL = 260.0;
export const VISCOUS_DAMPING = 0.15;
export const COIN_RESTITUTION = 0.92;
export const STRIKER_COIN_RESTITUTION = 0.90;
export const WALL_RESTITUTION = 0.82;
export const MAX_VELOCITY = 1500.0;
export const STOP_THRESHOLD = 5.0;
export const FIXED_DT = 1.0 / 240.0;
export const FRAME_DT = 1.0 / 60.0;
export const MAX_SIM_TIME = 6.0;
export const MAX_SHOT_SPEED = 1350.0;

export const WHITE_POINTS = 20;
export const BLACK_POINTS = 10;
export const QUEEN_POINTS = 50;

export const TURN_MS = 35_000;

export type CarromCoinType = 'white' | 'black' | 'queen';

export interface CarromCoinData {
  id: number;
  type: CarromCoinType;
  x: number;
  y: number;
  isPocketed: boolean;
}

export interface CarromPlayerScore {
  whitePocketed: number;
  blackPocketed: number;
  hasCoveredQueen: boolean;
  score: number;
}

export interface CarromShotRecord {
  shotSeq: number;
  shooterIndex: number;
  strikerX: number;
  strikerY: number;
  vx: number;
  vy: number;
  coinsBefore: CarromCoinData[];
}

export interface CarromState extends BaseState {
  coins: CarromCoinData[];
  strikerX: number;
  strikerY: number;
  queenStatus: 'onBoard' | 'pendingCover' | 'covered';
  queenPocketedBy: number | null;
  scores: [CarromPlayerScore, CarromPlayerScore];
  statusMessage: string;
  lastShot: CarromShotRecord | null;
}

interface SimPiece {
  id: number;
  kind: CarromCoinType | 'striker';
  x: number;
  y: number;
  vx: number;
  vy: number;
  radius: number;
  mass: number;
  isPocketed: boolean;
}

export function calcScore(p: Pick<CarromPlayerScore, 'whitePocketed' | 'blackPocketed' | 'hasCoveredQueen'>): number {
  return p.whitePocketed * WHITE_POINTS + p.blackPocketed * BLACK_POINTS + (p.hasCoveredQueen ? QUEEN_POINTS : 0);
}

export function createInitialCoins(): CarromCoinData[] {
  const coins: CarromCoinData[] = [];
  let nextId = 1;
  const r = COIN_RADIUS;

  coins.push({ id: nextId++, type: 'queen', x: CENTER_X, y: CENTER_Y, isPocketed: false });

  const innerDist = 2.0 * r;
  for (let i = 0; i < 6; i++) {
    const angle = (i * 60.0 * Math.PI) / 180.0;
    coins.push({
      id: nextId++,
      type: i % 2 === 0 ? 'white' : 'black',
      x: CENTER_X + innerDist * Math.cos(angle),
      y: CENTER_Y + innerDist * Math.sin(angle),
      isPocketed: false,
    });
  }

  const outerCornerDist = 4.0 * r;
  const outerEdgeDist = 2.0 * Math.sqrt(3.0) * r;
  const outerPattern: CarromCoinType[] = [
    'black', 'white', 'white', 'black', 'black', 'white',
    'white', 'black', 'black', 'white', 'white', 'black',
  ];
  for (let i = 0; i < 12; i++) {
    const angle = (i * 30.0 * Math.PI) / 180.0;
    const dist = i % 2 === 0 ? outerCornerDist : outerEdgeDist;
    coins.push({
      id: nextId++,
      type: outerPattern[i],
      x: CENTER_X + dist * Math.cos(angle),
      y: CENTER_Y + dist * Math.sin(angle),
      isPocketed: false,
    });
  }
  return coins;
}

function distSq(ax: number, ay: number, bx: number, by: number): number {
  const dx = ax - bx;
  const dy = ay - by;
  return dx * dx + dy * dy;
}

export function isSpotFree(x: number, y: number, radius: number, coins: CarromCoinData[]): boolean {
  for (const c of coins) {
    if (c.isPocketed) continue;
    const minDist = radius + COIN_RADIUS;
    if (distSq(x, y, c.x, c.y) < minDist * minDist - 0.5) return false;
  }
  return true;
}

export function findNearestFreeCenterSpot(coins: CarromCoinData[], radius = COIN_RADIUS): [number, number] {
  if (isSpotFree(CENTER_X, CENTER_Y, radius, coins)) return [CENTER_X, CENTER_Y];

  const stepRadius = 4.0;
  const maxSearchRadius = 200.0;
  const angleSteps = 36;
  for (let r = stepRadius; r <= maxSearchRadius; r += stepRadius) {
    for (let a = 0; a < angleSteps; a++) {
      const angle = a * ((2 * Math.PI) / angleSteps);
      const cx = CENTER_X + r * Math.cos(angle);
      const cy = CENTER_Y + r * Math.sin(angle);
      if (
        cx < PLAYABLE_MIN + radius ||
        cx > PLAYABLE_MAX - radius ||
        cy < PLAYABLE_MIN + radius ||
        cy > PLAYABLE_MAX - radius
      ) {
        continue;
      }
      if (isSpotFree(cx, cy, radius, coins)) return [cx, cy];
    }
  }
  return [CENTER_X, CENTER_Y];
}

export function isStrikerPlacementValid(x: number, baselineY: number, coins: CarromCoinData[]): boolean {
  if (x < BASELINE_MIN_X || x > BASELINE_MAX_X) return false;
  const minAllowed = STRIKER_RADIUS + COIN_RADIUS;
  for (const c of coins) {
    if (c.isPocketed) continue;
    if (distSq(x, baselineY, c.x, c.y) < minAllowed * minAllowed) return false;
  }
  return true;
}

export function clampAndFindValidStrikerX(
  desiredX: number,
  baselineY: number,
  coins: CarromCoinData[]
): number {
  const clampedX = Math.max(BASELINE_MIN_X, Math.min(BASELINE_MAX_X, desiredX));
  if (isStrikerPlacementValid(clampedX, baselineY, coins)) return clampedX;
  const step = 2.0;
  const maxOffset = BASELINE_MAX_X - BASELINE_MIN_X;
  for (let offset = step; offset <= maxOffset; offset += step) {
    const rightX = clampedX + offset;
    if (rightX <= BASELINE_MAX_X && isStrikerPlacementValid(rightX, baselineY, coins)) return rightX;
    const leftX = clampedX - offset;
    if (leftX >= BASELINE_MIN_X && isStrikerPlacementValid(leftX, baselineY, coins)) return leftX;
  }
  return clampedX;
}

function stepPhysicsSubstep(pieces: SimPiece[], dt: number, pocketed: SimPiece[]): void {
  // 1. Move active pieces
  for (const p of pieces) {
    if (p.isPocketed) continue;
    const lenSq = p.vx * p.vx + p.vy * p.vy;
    if (lenSq > 0.0) {
      if (lenSq > MAX_VELOCITY * MAX_VELOCITY) {
        const len = Math.sqrt(lenSq);
        const s = MAX_VELOCITY / len;
        p.vx *= s;
        p.vy *= s;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }
  }

  // 2. Pocket detection
  const pocketRadSq = POCKET_RADIUS * POCKET_RADIUS;
  for (const p of pieces) {
    if (p.isPocketed) continue;
    for (const [px, py] of POCKETS) {
      if (distSq(p.x, p.y, px, py) <= pocketRadSq) {
        p.isPocketed = true;
        p.vx = 0;
        p.vy = 0;
        p.x = px;
        p.y = py;
        pocketed.push(p);
        break;
      }
    }
  }

  // 3. Wall collisions (skip near pocket mouths)
  const mouthRadSq = (POCKET_RADIUS + 14.0) * (POCKET_RADIUS + 14.0);
  for (const p of pieces) {
    if (p.isPocketed) continue;
    let inMouth = false;
    for (const [px, py] of POCKETS) {
      if (distSq(p.x, p.y, px, py) < mouthRadSq) {
        inMouth = true;
        break;
      }
    }
    if (inMouth) continue;
    const minBound = PLAYABLE_MIN + p.radius;
    const maxBound = PLAYABLE_MAX - p.radius;
    if (p.x < minBound) {
      p.x = minBound;
      if (p.vx < 0) p.vx = -p.vx * WALL_RESTITUTION;
    } else if (p.x > maxBound) {
      p.x = maxBound;
      if (p.vx > 0) p.vx = -p.vx * WALL_RESTITUTION;
    }
    if (p.y < minBound) {
      p.y = minBound;
      if (p.vy < 0) p.vy = -p.vy * WALL_RESTITUTION;
    } else if (p.y > maxBound) {
      p.y = maxBound;
      if (p.vy > 0) p.vy = -p.vy * WALL_RESTITUTION;
    }
  }

  // 4. Circle-to-circle elastic collisions
  for (let i = 0; i < pieces.length; i++) {
    const a = pieces[i];
    if (a.isPocketed) continue;
    for (let j = i + 1; j < pieces.length; j++) {
      const b = pieces[j];
      if (b.isPocketed) continue;
      const dx = a.x - b.x;
      const dy = a.y - b.y;
      const dSq = dx * dx + dy * dy;
      const radiusSum = a.radius + b.radius;
      if (dSq >= radiusSum * radiusSum || dSq === 0.0) continue;

      const d = Math.sqrt(dSq);
      const nx = dx / d;
      const ny = dy / d;

      const overlap = radiusSum - d;
      const totalMass = a.mass + b.mass;
      const aRatio = b.mass / totalMass;
      const bRatio = a.mass / totalMass;
      a.x += nx * (overlap * aRatio);
      a.y += ny * (overlap * aRatio);
      b.x -= nx * (overlap * bRatio);
      b.y -= ny * (overlap * bRatio);

      const relVx = a.vx - b.vx;
      const relVy = a.vy - b.vy;
      const velAlongNormal = relVx * nx + relVy * ny;
      if (velAlongNormal > 0.0) continue;

      const e = a.kind === 'striker' || b.kind === 'striker' ? STRIKER_COIN_RESTITUTION : COIN_RESTITUTION;
      const impulseMag = (-(1.0 + e) * velAlongNormal) / (1.0 / a.mass + 1.0 / b.mass);
      const ix = nx * impulseMag;
      const iy = ny * impulseMag;
      a.vx += ix / a.mass;
      a.vy += iy / a.mass;
      b.vx -= ix / b.mass;
      b.vy -= iy / b.mass;
    }
  }

  // 5. Friction deceleration
  for (const p of pieces) {
    if (p.isPocketed) continue;
    const speed = Math.hypot(p.vx, p.vy);
    if (speed === 0.0) continue;
    if (speed < STOP_THRESHOLD) {
      p.vx = 0;
      p.vy = 0;
      continue;
    }
    let newSpeed = speed - FRICTION_DECEL * dt;
    newSpeed *= 1.0 - VISCOUS_DAMPING * dt;
    if (newSpeed < STOP_THRESHOLD) {
      p.vx = 0;
      p.vy = 0;
    } else {
      const ratio = newSpeed / speed;
      p.vx *= ratio;
      p.vy *= ratio;
    }
  }
}

function allAtRest(pieces: SimPiece[]): boolean {
  for (const p of pieces) {
    if (!p.isPocketed && p.vx * p.vx + p.vy * p.vy > 0.0) return false;
  }
  return true;
}

function simulateShot(coins: CarromCoinData[], striker: SimPiece): { pocketed: SimPiece[] } {
  const pieces: SimPiece[] = [
    ...coins.map((c) => ({
      id: c.id,
      kind: c.type,
      x: c.x,
      y: c.y,
      vx: 0,
      vy: 0,
      radius: COIN_RADIUS,
      mass: COIN_MASS,
      isPocketed: c.isPocketed,
    })),
    striker,
  ];
  const pocketed: SimPiece[] = [];
  let elapsed = 0.0;
  while (elapsed < MAX_SIM_TIME) {
    let acc = 0.0;
    while (acc < FRAME_DT) {
      const subDt = FRAME_DT - acc < FIXED_DT ? FRAME_DT - acc : FIXED_DT;
      stepPhysicsSubstep(pieces, subDt, pocketed);
      acc += subDt;
    }
    elapsed += FRAME_DT;
    if (allAtRest(pieces)) break;
  }
  for (let i = 0; i < coins.length; i++) {
    coins[i].x = pieces[i].x;
    coins[i].y = pieces[i].y;
    coins[i].isPocketed = pieces[i].isPocketed;
  }
  return { pocketed };
}

function returnCoinToCenter(coins: CarromCoinData[], type: CarromCoinType): boolean {
  for (const coin of coins) {
    if (coin.type === type && coin.isPocketed) {
      const [sx, sy] = findNearestFreeCenterSpot(coins, COIN_RADIUS);
      coin.isPocketed = false;
      coin.x = sx;
      coin.y = sy;
      return true;
    }
  }
  return false;
}

function cloneState(s: CarromState): CarromState {
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    coins: s.coins.map((c) => ({ ...c })),
    scores: [{ ...s.scores[0] }, { ...s.scores[1] }],
    lastShot: s.lastShot
      ? {
          ...s.lastShot,
          coinsBefore: s.lastShot.coinsBefore.map((c) => ({ ...c })),
        }
      : null,
  };
}

function settleLeavers(state: CarromState, active: Set<string>): boolean {
  const remaining = state.players.filter((p) => active.has(p.userId));
  if (remaining.length >= 2) return false;
  state.winnerId = remaining[0]?.userId ?? null;
  state.draw = remaining.length === 0;
  return true;
}

const baselineYForTurn = (turn: number): number =>
  turn === 0 ? PLAYER1_BASELINE_Y : PLAYER2_BASELINE_Y;

export const carrom: GameModule<CarromState> = {
  id: 'carrom',
  minPlayers: 2,
  maxPlayers: 2,

  init(userIds, now, version = 0): CarromState {
    if (userIds.length !== 2) throw new Error('Carrom needs exactly 2 players.');
    const coins = createInitialCoins();
    const strikerY = PLAYER1_BASELINE_Y;
    const strikerX = clampAndFindValidStrikerX((BASELINE_MIN_X + BASELINE_MAX_X) / 2.0, strikerY, coins);
    return {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      coins,
      strikerX,
      strikerY,
      queenStatus: 'onBoard',
      queenPocketedBy: null,
      scores: [
        { whitePocketed: 0, blackPocketed: 0, hasCoveredQueen: false, score: 0 },
        { whitePocketed: 0, blackPocketed: 0, hasCoveredQueen: false, score: 0 },
      ],
      statusMessage: "White's turn — position striker and shoot",
      lastShot: null,
      winnerId: null,
      draw: false,
      version,
      turnDeadline: now + TURN_MS,
    };
  },

  move(prev, userId, input, ctx): GameResult<CarromState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (!prev.players.some((p) => p.userId === userId)) {
      return { error: 'You are not in this game.' };
    }

    const state = cloneState(prev);
    if (settleLeavers(state, ctx.active)) {
      state.version++;
      return { state };
    }
    if (state.players[state.turn].userId !== userId) {
      return { error: 'It is not your turn.' };
    }

    const body = (input && typeof input === 'object' ? input : null) as
      | { strikerX?: unknown; dx?: unknown; dy?: unknown; power?: unknown }
      | null;
    const rawX = body?.strikerX;
    const dx = body?.dx;
    const dy = body?.dy;
    const power = body?.power;
    if (
      typeof rawX !== 'number' ||
      typeof dx !== 'number' ||
      typeof dy !== 'number' ||
      typeof power !== 'number' ||
      !Number.isFinite(rawX) ||
      !Number.isFinite(dx) ||
      !Number.isFinite(dy) ||
      !Number.isFinite(power)
    ) {
      return { error: 'Drag back from the striker to take a shot.' };
    }
    if (power < 0.05 || power > 1.0) {
      return { error: 'Shot power must be between 0.05 and 1.0.' };
    }
    const dirLen = Math.hypot(dx, dy);
    if (dirLen < 1e-6) {
      return { error: 'Pick an aim direction.' };
    }
    const nx = dx / dirLen;
    const ny = dy / dirLen;

    const shooterIdx = state.turn;
    const baselineY = baselineYForTurn(shooterIdx);
    const validStrikerX = clampAndFindValidStrikerX(rawX, baselineY, state.coins);
    const coinsBefore = state.coins.map((c) => ({ ...c }));

    const shotSpeed = power * MAX_SHOT_SPEED;
    const vx = nx * shotSpeed;
    const vy = ny * shotSpeed;

    const strikerPiece: SimPiece = {
      id: 999,
      kind: 'striker',
      x: validStrikerX,
      y: baselineY,
      vx,
      vy,
      radius: STRIKER_RADIUS,
      mass: STRIKER_MASS,
      isPocketed: false,
    };

    const { pocketed } = simulateShot(state.coins, strikerPiece);
    const strikerPocketed = pocketed.some((p) => p.kind === 'striker');
    const queenPocketedThisShot = pocketed.some((p) => p.kind === 'queen');
    const whiteThisShot = pocketed.filter((p) => p.kind === 'white').length;
    const blackThisShot = pocketed.filter((p) => p.kind === 'black').length;
    const coinsThisShot = whiteThisShot + blackThisShot;

    const pScore = state.scores[shooterIdx];
    let queenStatus = state.queenStatus;
    let queenBy = state.queenPocketedBy;
    let extraShot = false;
    let statusMsg = '';

    if (strikerPocketed) {
      if (queenPocketedThisShot) {
        returnCoinToCenter(state.coins, 'queen');
        queenStatus = 'onBoard';
        queenBy = null;
      } else if (queenStatus === 'pendingCover' && queenBy === shooterIdx) {
        returnCoinToCenter(state.coins, 'queen');
        queenStatus = 'onBoard';
        queenBy = null;
      }
      pScore.whitePocketed += whiteThisShot;
      pScore.blackPocketed += blackThisShot;
      const totalPocketed = pScore.whitePocketed + pScore.blackPocketed;
      if (totalPocketed > 0) {
        let returned = false;
        if (pScore.blackPocketed > 0) {
          returned = returnCoinToCenter(state.coins, 'black');
          if (returned) pScore.blackPocketed--;
        }
        if (!returned && pScore.whitePocketed > 0) {
          returned = returnCoinToCenter(state.coins, 'white');
          if (returned) pScore.whitePocketed--;
        }
        statusMsg = returned
          ? 'Foul! Striker pocketed. 1 coin returned to center.'
          : 'Foul! Striker pocketed. Turn ends.';
      } else {
        statusMsg = 'Foul! Striker pocketed. Turn ends.';
      }
      extraShot = false;
    } else if (queenPocketedThisShot) {
      if (coinsThisShot >= 1) {
        pScore.hasCoveredQueen = true;
        pScore.whitePocketed += whiteThisShot;
        pScore.blackPocketed += blackThisShot;
        queenStatus = 'covered';
        queenBy = shooterIdx;
        extraShot = true;
        statusMsg = 'Queen pocketed and covered! Extra shot.';
      } else {
        queenStatus = 'pendingCover';
        queenBy = shooterIdx;
        extraShot = true;
        statusMsg = 'Queen pocketed! Cover on your next shot.';
      }
    } else if (queenStatus === 'pendingCover' && queenBy === shooterIdx) {
      if (coinsThisShot >= 1) {
        pScore.hasCoveredQueen = true;
        pScore.whitePocketed += whiteThisShot;
        pScore.blackPocketed += blackThisShot;
        queenStatus = 'covered';
        extraShot = true;
        statusMsg = 'Queen covered! Extra shot.';
      } else {
        const remaining = state.coins.some((c) => !c.isPocketed);
        if (remaining) {
          returnCoinToCenter(state.coins, 'queen');
          queenStatus = 'onBoard';
          queenBy = null;
          statusMsg = 'Failed to cover Queen. Queen returned to center.';
        }
        extraShot = false;
      }
    } else if (coinsThisShot > 0) {
      pScore.whitePocketed += whiteThisShot;
      pScore.blackPocketed += blackThisShot;
      extraShot = true;
      statusMsg = 'Nice shot! Extra turn.';
    } else {
      extraShot = false;
      statusMsg = 'No coin pocketed. Turn passes.';
    }

    state.scores[0].score = calcScore(state.scores[0]);
    state.scores[1].score = calcScore(state.scores[1]);
    state.queenStatus = queenStatus;
    state.queenPocketedBy = queenBy;

    const nextVersion = prev.version + 1;
    state.lastShot = {
      shotSeq: nextVersion,
      shooterIndex: shooterIdx,
      strikerX: validStrikerX,
      strikerY: baselineY,
      vx,
      vy,
      coinsBefore,
    };

    const remainingBoard = state.coins.some((c) => !c.isPocketed);
    if (!remainingBoard) {
      if (state.queenStatus === 'pendingCover' && state.queenPocketedBy !== null) {
        state.scores[state.queenPocketedBy].hasCoveredQueen = true;
        state.scores[state.queenPocketedBy].score = calcScore(state.scores[state.queenPocketedBy]);
        state.queenStatus = 'covered';
      }
      if (state.scores[0].score > state.scores[1].score) {
        state.winnerId = state.players[0].userId;
      } else if (state.scores[1].score > state.scores[0].score) {
        state.winnerId = state.players[1].userId;
      } else {
        state.draw = true;
      }
      state.statusMessage = state.winnerId ? 'Board cleared!' : "It's a draw!";
      state.version = nextVersion;
      return { state };
    }

    const nextTurn = extraShot ? shooterIdx : 1 - shooterIdx;
    const nextBaselineY = baselineYForTurn(nextTurn);
    const nextStrikerX = clampAndFindValidStrikerX(
      (BASELINE_MIN_X + BASELINE_MAX_X) / 2.0,
      nextBaselineY,
      state.coins
    );
    state.turn = nextTurn;
    state.strikerX = nextStrikerX;
    state.strikerY = nextBaselineY;
    state.statusMessage = statusMsg;
    state.turnDeadline = ctx.now + TURN_MS;
    state.version = nextVersion;
    return { state };
  },

  skip(prev, active, now): GameResult<CarromState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (now < prev.turnDeadline) return { error: 'The turn has not expired yet.' };
    const state = cloneState(prev);
    if (!settleLeavers(state, active)) {
      const nextTurn = (state.turn + 1) % state.players.length;
      const nextBaselineY = baselineYForTurn(nextTurn);
      state.turn = nextTurn;
      state.strikerX = clampAndFindValidStrikerX(
        (BASELINE_MIN_X + BASELINE_MAX_X) / 2.0,
        nextBaselineY,
        state.coins
      );
      state.strikerY = nextBaselineY;
      state.statusMessage = 'Time expired. Turn passes.';
      state.turnDeadline = now + TURN_MS;
    }
    state.version++;
    return { state };
  },
};
