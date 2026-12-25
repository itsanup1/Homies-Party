// Cornhole rules & deterministic 3D projectile/inclined-plane physics,
// mirroring lib/cornhole/cornhole_config.dart, cornhole_models.dart,
// and physics/cornhole_physics.dart.
import { BaseState, GameModule, GameResult, isOver } from './types';

export const BOARD_WIDTH = 60.0;
export const BOARD_LENGTH = 120.0;
export const BOARD_FRONT_HEIGHT = 8.0;
export const BOARD_BACK_HEIGHT = 30.0;
export const BOARD_INCLINE_ANGLE = Math.asin((BOARD_BACK_HEIGHT - BOARD_FRONT_HEIGHT) / BOARD_LENGTH);

export const HOLE_RADIUS = 7.5;
export const HOLE_CENTER_X = 0.0;
export const HOLE_CENTER_Y = BOARD_LENGTH - 23.0; // 97.0

export const THROW_DISTANCE = 60.0;
export const RELEASE_HEIGHT = 25.0;

export const BAG_RADIUS = 7.5;
export const BAG_MASS = 0.45;

export const GRAVITY = 980.0;
export const AIR_DRAG = 0.0006;
export const BOARD_RESTITUTION = 0.18;
export const BOARD_KINETIC_FRICTION = 0.38;
export const BOARD_STATIC_FRICTION = 0.45;
export const GROUND_RESTITUTION = 0.04;
export const GROUND_FRICTION = 0.90;
export const BAG_COLLISION_RESTITUTION = 0.45;
export const VELOCITY_REST_THRESHOLD = 3.0;

export const MIN_LAUNCH_SPEED = 300.0;
export const MAX_LAUNCH_SPEED = 490.0;
export const BASE_PITCH_ANGLE = 0.58;
export const MAX_AIM_YAW = 0.35;
export const MAX_WIND_SPEED = 18.0;

export const BAGS_PER_PLAYER = 4;
export const TARGET_WIN_SCORE = 21;
export const MAX_ROUNDS = 8;
export const POINTS_IN_HOLE = 3;
export const POINTS_ON_BOARD = 1;
export const POINTS_OFF_BOARD = 0;

export const FRAME_DT = 1.0 / 60.0;
export const SUBSTEPS = 2;
export const MAX_SIM_TIME = 5.0;
export const TURN_MS = 35_000;

export type BagWireStatus = 'onBoard' | 'inHole' | 'offBoard';

export interface CornholeBagWire {
  id: number;
  owner: 0 | 1;
  x: number;
  y: number;
  z: number;
  status: BagWireStatus;
  rotation: number;
}

export interface CornholeRoundSummary {
  round: number;
  redRaw: number;
  blueRaw: number;
  redNet: number;
  blueNet: number;
  winnerIndex: number | null;
  summary: string;
}

export interface CornholeThrowRecord {
  shotSeq: number;
  shooterIndex: 0 | 1;
  vx: number;
  vy: number;
  vz: number;
  windSpeedX: number;
  roundBefore: number;
  bagId: number;
  bagsBefore: CornholeBagWire[];
}

export interface CornholeState extends BaseState {
  bags: CornholeBagWire[];
  scores: [number, number];
  bagsRemaining: [number, number];
  round: number;
  windSpeedX: number;
  lastRoundResult: CornholeRoundSummary | null;
  statusMessage: string;
  lastShot: CornholeThrowRecord | null;
}

interface SimBag {
  id: number;
  owner: 0 | 1;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  status: 'flying' | 'sliding' | BagWireStatus;
  rotation: number;
  isAirmail: boolean;
}

export function boardZAt(y: number): number {
  const clampedY = Math.max(0.0, Math.min(BOARD_LENGTH, y));
  const t = clampedY / BOARD_LENGTH;
  return BOARD_FRONT_HEIGHT + t * (BOARD_BACK_HEIGHT - BOARD_FRONT_HEIGHT);
}

function toSimBag(w: CornholeBagWire): SimBag {
  return {
    id: w.id,
    owner: w.owner,
    x: w.x,
    y: w.y,
    z: w.z,
    vx: 0,
    vy: 0,
    vz: 0,
    status: w.status,
    rotation: w.rotation,
    isAirmail: false,
  };
}

function toWireBag(b: SimBag): CornholeBagWire {
  let status: BagWireStatus;
  if (b.status === 'inHole') {
    status = 'inHole';
  } else if (b.status === 'onBoard') {
    status = 'onBoard';
  } else if (b.status === 'offBoard') {
    status = 'offBoard';
  } else {
    const inX = Math.abs(b.x) <= BOARD_WIDTH / 2.0;
    const inY = b.y >= 0.0 && b.y <= BOARD_LENGTH;
    status = inX && inY ? 'onBoard' : 'offBoard';
  }
  return {
    id: b.id,
    owner: b.owner,
    x: b.x,
    y: b.y,
    z: status === 'inHole' ? -25.0 : status === 'onBoard' ? boardZAt(b.y) : 0.0,
    status,
    rotation: b.rotation,
  };
}

function areAllSettled(bags: SimBag[]): boolean {
  for (const bag of bags) {
    if (bag.status === 'flying' || bag.status === 'sliding') return false;
    if (bag.status === 'inHole' && bag.z > -20.0) return false;
  }
  return true;
}

function stepPhysicsSubStep(bags: SimBag[], dt: number, windSpeedX: number): void {
  const theta = BOARD_INCLINE_ANGLE;
  const sinTheta = Math.sin(theta);
  const cosTheta = Math.cos(theta);

  for (const bag of bags) {
    if (bag.status === 'inHole') {
      if (bag.z > -25.0) {
        bag.z += bag.vz * dt;
      } else {
        bag.vx = 0;
        bag.vy = 0;
        bag.vz = 0;
      }
      continue;
    }

    if (bag.status === 'flying') {
      const vzNew = bag.vz - GRAVITY * dt;
      const vxNew = bag.vx + (windSpeedX - bag.vx) * AIR_DRAG * 50.0 * dt;
      const vyNew = bag.vy;

      bag.vx = vxNew;
      bag.vy = vyNew;
      bag.vz = vzNew;
      bag.x += bag.vx * dt;
      bag.y += bag.vy * dt;
      bag.z += bag.vz * dt;

      const inBoardX = Math.abs(bag.x) <= BOARD_WIDTH / 2.0;
      const inBoardY = bag.y >= 0.0 && bag.y <= BOARD_LENGTH;

      if (inBoardX && inBoardY) {
        const boardZ = boardZAt(bag.y);
        const distToHole = Math.hypot(bag.x - HOLE_CENTER_X, bag.y - HOLE_CENTER_Y);

        if (distToHole <= HOLE_RADIUS && bag.z <= boardZ + 4.0) {
          bag.status = 'inHole';
          bag.vx = 0;
          bag.vy = 0;
          bag.vz = -140.0;
          continue;
        }

        if (bag.z <= boardZ) {
          bag.z = boardZ;
          const vl = bag.vx;
          const vt = bag.vy * cosTheta + bag.vz * sinTheta;
          const vn = -bag.vy * sinTheta + bag.vz * cosTheta;

          if (vn < -16.0) {
            const vnBounced = -vn * BOARD_RESTITUTION;
            const vlFric = vl * (1.0 - BOARD_KINETIC_FRICTION * 0.35);
            const vtFric = vt * (1.0 - BOARD_KINETIC_FRICTION * 0.35);

            bag.vx = vlFric;
            bag.vy = vtFric * cosTheta - vnBounced * sinTheta;
            bag.vz = vtFric * sinTheta + vnBounced * cosTheta;
            bag.z = boardZ + 0.5;
          } else {
            bag.status = 'sliding';
            bag.isAirmail = false;
            bag.vx = vl;
            bag.vy = vt * cosTheta;
            bag.vz = vt * sinTheta;
          }
        }
      } else {
        if (bag.z <= 0.0) {
          bag.z = 0.0;
          if (Math.abs(bag.vz) > 15.0) {
            bag.vz = -bag.vz * GROUND_RESTITUTION;
          } else {
            bag.vz = 0.0;
          }
          const scale = 1.0 - GROUND_FRICTION * dt * 8.0;
          bag.vx *= scale;
          bag.vy *= scale;
          bag.vz *= scale;

          if (Math.hypot(bag.vx, bag.vy, bag.vz) < VELOCITY_REST_THRESHOLD) {
            bag.vx = 0;
            bag.vy = 0;
            bag.vz = 0;
            bag.status = 'offBoard';
          }
        }
      }
    } else if (bag.status === 'sliding') {
      const inBoardX = Math.abs(bag.x) <= BOARD_WIDTH / 2.0;
      const inBoardY = bag.y >= 0.0 && bag.y <= BOARD_LENGTH;

      if (!inBoardX || !inBoardY) {
        bag.status = 'offBoard';
        bag.z = 0.0;
        bag.vx = 0;
        bag.vy = 0;
        bag.vz = 0;
        continue;
      }

      const distToHole = Math.hypot(bag.x - HOLE_CENTER_X, bag.y - HOLE_CENTER_Y);
      if (distToHole <= HOLE_RADIUS) {
        bag.status = 'inHole';
        bag.vx = 0;
        bag.vy = 0;
        bag.vz = -140.0;
        continue;
      }

      bag.z = boardZAt(bag.y);

      const vl = bag.vx;
      const vt = bag.vy * cosTheta + bag.vz * sinTheta;
      const speed = Math.hypot(vl, vt);

      const fn = GRAVITY * cosTheta;
      const fFric = BOARD_KINETIC_FRICTION * fn;
      const aGravityTangent = -GRAVITY * sinTheta;

      if (speed > 0.1) {
        const aFricL = -fFric * (vl / speed);
        const aFricT = -fFric * (vt / speed) + aGravityTangent;

        const vlNew = vl + aFricL * dt;
        const vtNew = vt + aFricT * dt;
        const newSpeed = Math.hypot(vlNew, vtNew);

        if (
          newSpeed < VELOCITY_REST_THRESHOLD &&
          Math.abs(aGravityTangent) <= BOARD_STATIC_FRICTION * fn
        ) {
          bag.vx = 0;
          bag.vy = 0;
          bag.vz = 0;
          bag.status = 'onBoard';
        } else {
          bag.vx = vlNew;
          bag.vy = vtNew * cosTheta;
          bag.vz = vtNew * sinTheta;
          bag.x += bag.vx * dt;
          bag.y += bag.vy * dt;
          bag.z = boardZAt(bag.y);
        }
      } else {
        bag.vx = 0;
        bag.vy = 0;
        bag.vz = 0;
        bag.status = 'onBoard';
      }
    }
  }

  for (let i = 0; i < bags.length; i++) {
    for (let j = i + 1; j < bags.length; j++) {
      const a = bags[i];
      const b = bags[j];

      if (a.status === 'inHole' || b.status === 'inHole') continue;

      const dx = a.x - b.x;
      const dy = a.y - b.y;
      const dist = Math.hypot(dx, dy);
      const minDist = BAG_RADIUS * 2.0;

      if (dist < minDist && dist > 0.001) {
        const nx = dx / dist;
        const ny = dy / dist;

        const rvx = a.vx - b.vx;
        const rvy = a.vy - b.vy;
        const velAlongNormal = rvx * nx + rvy * ny;

        if (velAlongNormal < 0) {
          const impactSpeed = Math.abs(velAlongNormal);
          const impulseMultiplier =
            impactSpeed < 10.0 ? 0.35 : impactSpeed >= 25.0 ? 1.15 : 0.75;

          const impulse =
            (-(1.0 + BAG_COLLISION_RESTITUTION) * velAlongNormal * impulseMultiplier) / 2.0;

          const ix = impulse * nx;
          const iy = impulse * ny;

          a.vx += ix;
          a.vy += iy;
          b.vx -= ix;
          b.vy -= iy;

          if (Math.abs(impulse) > 4.0) {
            if (a.status === 'onBoard') a.status = 'sliding';
            if (b.status === 'onBoard') b.status = 'sliding';
          }

          const overlap = minDist - dist;
          a.x += nx * overlap * 0.5;
          a.y += ny * overlap * 0.5;
          b.x -= nx * overlap * 0.5;
          b.y -= ny * overlap * 0.5;
        }
      }
    }
  }
}

export function simulateThrow(
  bagsBefore: CornholeBagWire[],
  owner: 0 | 1,
  bagId: number,
  vx: number,
  vy: number,
  vz: number,
  windSpeedX: number,
): CornholeBagWire[] {
  const bags: SimBag[] = bagsBefore.map(toSimBag);
  bags.push({
    id: bagId,
    owner,
    x: 0.0,
    y: -THROW_DISTANCE,
    z: RELEASE_HEIGHT,
    vx,
    vy,
    vz,
    status: 'flying',
    rotation: 0.0,
    isAirmail: true,
  });

  const subDt = FRAME_DT / SUBSTEPS;
  let elapsed = 0.0;
  while (elapsed < MAX_SIM_TIME) {
    for (let s = 0; s < SUBSTEPS; s++) {
      stepPhysicsSubStep(bags, subDt, windSpeedX);
    }
    elapsed += FRAME_DT;
    if (areAllSettled(bags)) break;
  }

  return bags.map(toWireBag);
}

export function scoreBag(status: BagWireStatus): number {
  if (status === 'inHole') return POINTS_IN_HOLE;
  if (status === 'onBoard') return POINTS_ON_BOARD;
  return POINTS_OFF_BOARD;
}

function summarizeRound(round: number, bags: CornholeBagWire[]): CornholeRoundSummary {
  let redRaw = 0;
  let blueRaw = 0;
  for (const b of bags) {
    const pts = scoreBag(b.status);
    if (b.owner === 0) redRaw += pts;
    else blueRaw += pts;
  }

  let redNet = 0;
  let blueNet = 0;
  let winnerIndex: number | null = null;
  let summary: string;

  if (redRaw > blueRaw) {
    redNet = redRaw - blueRaw;
    winnerIndex = 0;
    summary = `Red +${redNet} pts (${redRaw} vs ${blueRaw})`;
  } else if (blueRaw > redRaw) {
    blueNet = blueRaw - redRaw;
    winnerIndex = 1;
    summary = `Blue +${blueNet} pts (${blueRaw} vs ${redRaw})`;
  } else {
    summary = `Round tied at ${redRaw} pts (cancelled)`;
  }

  return { round, redRaw, blueRaw, redNet, blueNet, winnerIndex, summary };
}

function clone(s: CornholeState): CornholeState {
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    bags: s.bags.map((b) => ({ ...b })),
    scores: [s.scores[0], s.scores[1]],
    bagsRemaining: [s.bagsRemaining[0], s.bagsRemaining[1]],
    lastRoundResult: s.lastRoundResult ? { ...s.lastRoundResult } : null,
    lastShot: s.lastShot
      ? { ...s.lastShot, bagsBefore: s.lastShot.bagsBefore.map((b) => ({ ...b })) }
      : null,
  };
}

function settleLeavers(state: CornholeState, active: Set<string>): void {
  const remaining = state.players.filter((p) => active.has(p.userId));
  if (remaining.length < 2) {
    state.winnerId = remaining[0]?.userId ?? null;
    state.draw = remaining.length === 0;
    state.statusMessage = state.winnerId ? 'Opponent left the room.' : 'Game ended.';
    return;
  }
  if (!active.has(state.players[state.turn].userId)) {
    state.turn = 1 - state.turn;
  }
}

function advanceTurnOrRound(
  next: CornholeState,
  shooterIdx: 0 | 1,
  settledBags: CornholeBagWire[],
  nextWindFn: () => number,
): void {
  const redRem = next.bagsRemaining[0];
  const blueRem = next.bagsRemaining[1];

  if (redRem === 0 && blueRem === 0) {
    const result = summarizeRound(next.round, settledBags);
    next.lastRoundResult = result;
    next.scores[0] += result.redNet;
    next.scores[1] += result.blueNet;

    const matchDone =
      next.scores[0] >= TARGET_WIN_SCORE ||
      next.scores[1] >= TARGET_WIN_SCORE ||
      next.round >= MAX_ROUNDS;

    if (matchDone) {
      next.bags = settledBags;
      if (next.scores[0] > next.scores[1]) {
        next.winnerId = next.players[0].userId;
        next.statusMessage = `Red wins ${next.scores[0]}-${next.scores[1]}!`;
      } else if (next.scores[1] > next.scores[0]) {
        next.winnerId = next.players[1].userId;
        next.statusMessage = `Blue wins ${next.scores[1]}-${next.scores[0]}!`;
      } else {
        next.draw = true;
        next.winnerId = null;
        next.statusMessage = `Match tied ${next.scores[0]}-${next.scores[1]}!`;
      }
      return;
    }

    const nextStarter = result.winnerIndex !== null ? result.winnerIndex : 1 - shooterIdx;
    next.round += 1;
    next.bags = [];
    next.bagsRemaining = [BAGS_PER_PLAYER, BAGS_PER_PLAYER];
    next.windSpeedX = nextWindFn();
    next.turn = nextStarter;
    next.statusMessage = `${result.summary} · Round ${next.round}`;
    return;
  }

  next.bags = settledBags;
  const oppIdx = (1 - shooterIdx) as 0 | 1;
  next.turn = next.bagsRemaining[oppIdx] > 0 ? oppIdx : shooterIdx;
}

export const cornhole: GameModule<CornholeState> = {
  id: 'cornhole',
  minPlayers: 2,
  maxPlayers: 2,

  init(userIds, now, version = 0): CornholeState {
    if (userIds.length !== 2) throw new Error('Cornhole needs exactly 2 players.');
    return {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      bags: [],
      scores: [0, 0],
      bagsRemaining: [BAGS_PER_PLAYER, BAGS_PER_PLAYER],
      round: 1,
      windSpeedX: 0.0,
      lastRoundResult: null,
      statusMessage: 'Flick toward the board to toss!',
      lastShot: null,
      winnerId: null,
      version,
      turnDeadline: now + TURN_MS,
    };
  },

  move(state, userId, input, ctx): GameResult<CornholeState> {
    if (isOver(state)) return { error: 'The game is already over.' };
    if (state.players[state.turn].userId !== userId) return { error: 'It is not your turn.' };
    if (!input || typeof input !== 'object' || Array.isArray(input)) {
      return { error: 'Provide { aimYaw, power }.' };
    }

    const { aimYaw, power } = input as Record<string, unknown>;
    if (
      typeof aimYaw !== 'number' || !Number.isFinite(aimYaw) ||
      typeof power !== 'number' || !Number.isFinite(power)
    ) {
      return { error: 'aimYaw and power must be finite numbers.' };
    }
    if (aimYaw < -MAX_AIM_YAW - 1e-6 || aimYaw > MAX_AIM_YAW + 1e-6) {
      return { error: `aimYaw must be between -${MAX_AIM_YAW} and ${MAX_AIM_YAW}.` };
    }
    if (power < 0.05 || power > 1.0) {
      return { error: 'power must be between 0.05 and 1.0.' };
    }

    const shooterIdx = state.turn as 0 | 1;
    if (state.bagsRemaining[shooterIdx] <= 0) {
      return { error: 'No bags remaining this round.' };
    }

    const next = clone(state);
    const bagsBefore = next.bags.map((b) => ({ ...b }));
    const roundBefore = next.round;
    const bagId = bagsBefore.length + 1;

    const clampedYaw = Math.max(-MAX_AIM_YAW, Math.min(MAX_AIM_YAW, aimYaw));
    const speed = MIN_LAUNCH_SPEED + power * (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED);
    const vx = speed * Math.sin(clampedYaw);
    const vy = speed * Math.cos(BASE_PITCH_ANGLE);
    const vz = speed * Math.sin(BASE_PITCH_ANGLE);

    const settledBags = simulateThrow(bagsBefore, shooterIdx, bagId, vx, vy, vz, next.windSpeedX);
    next.bagsRemaining[shooterIdx] -= 1;

    next.lastShot = {
      shotSeq: (state.lastShot?.shotSeq ?? 0) + 1,
      shooterIndex: shooterIdx,
      vx,
      vy,
      vz,
      windSpeedX: next.windSpeedX,
      roundBefore,
      bagId,
      bagsBefore,
    };

    const landed = settledBags[settledBags.length - 1];
    const outcomeLabel =
      landed.status === 'inHole'
        ? 'In the hole! (+3)'
        : landed.status === 'onBoard'
          ? 'On the board! (+1)'
          : 'Off the board';
    next.statusMessage = outcomeLabel;

    const nextWind = () => {
      const n = ctx.randomInt(-135, 136);
      return Number((n / 10).toFixed(1));
    };
    advanceTurnOrRound(next, shooterIdx, settledBags, nextWind);

    next.version += 1;
    next.turnDeadline = ctx.now + TURN_MS;
    settleLeavers(next, ctx.active);
    return { state: next };
  },

  skip(state, active, now): GameResult<CornholeState> {
    if (isOver(state)) return { error: 'The game is already over.' };
    if (now < state.turnDeadline) return { error: 'The turn has not expired yet.' };

    const next = clone(state);
    const remaining = next.players.filter((p) => active.has(p.userId));
    if (remaining.length < 2) {
      settleLeavers(next, active);
    } else {
      const shooterIdx = next.turn as 0 | 1;
      if (next.bagsRemaining[shooterIdx] > 0) {
        next.bagsRemaining[shooterIdx] -= 1;
      }
      next.statusMessage = 'Turn skipped (timeout).';
      advanceTurnOrRound(next, shooterIdx, next.bags, () => 0.0);
    }
    next.version += 1;
    next.turnDeadline = now + TURN_MS;
    return { state: next };
  },
};
