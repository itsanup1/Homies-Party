// Pen Fight rules & deterministic 600Hz sub-stepped rigid-body physics,
// mirroring lib/pen_fight/pen_fight_config.dart, pen_fight_models.dart,
// pen_fight_physics.dart, and pen_fight_controller.dart.
import { BaseState, GameModule, GameResult, isOver } from './types';

export const TABLE_WIDTH = 420.0;
export const TABLE_HEIGHT = 420.0;

export const PLAYER1_INIT_POS = { x: 210.0, y: 330.0 };
export const PLAYER2_INIT_POS = { x: 210.0, y: 90.0 };
export const PLAYER1_INIT_ANGLE = -Math.PI / 2;
export const PLAYER2_INIT_ANGLE = Math.PI / 2;

export const FRICTION = 460.0;
export const ANGULAR_FRICTION = 12.0;
export const VISCOUS_DAMPING = 0.35;
export const ANGULAR_VISCOUS_DAMPING = 0.45;
export const BOUNCE = 0.72;
export const CONTACT_FRICTION = 0.25;

export const MAX_SPEED = 850.0;
export const MAX_ANGULAR_SPEED = 26.0;
export const STOP_THRESHOLD = 10.0;
export const ANGULAR_STOP_THRESHOLD = 0.25;
export const MAX_MOTION_TIME = 3.5;

export const FIXED_TIMESTEP = 1.0 / 60.0;
export const PHYSICS_SUBSTEPS = 10;

export const HOLE_CENTER = { x: 210.0, y: 210.0 };
export const HOLE_RADIUS = 38.0;

export const SPINE_SAMPLE_COUNT = 5;
export const OVERHANG_TORQUE_FACTOR = 1.8;

export const ROUNDS_TO_WIN = 2;
export const TURN_MS = 35_000;

export type PenKind = 'balanced' | 'heavy' | 'slim';
export type PenFightTableType = 'classic' | 'hole';

export interface PenSpec {
  mass: number;
  length: number;
  width: number;
  radius: number;
  powerCap: number;
  momentOfInertia: number;
}

function makeSpec(mass: number, length: number, width: number, powerCap: number): PenSpec {
  return {
    mass,
    length,
    width,
    radius: width / 2.0,
    powerCap,
    momentOfInertia: (mass * (length * length + width * width)) / 12.0,
  };
}

export const PEN_SPECS: Record<PenKind, PenSpec> = {
  balanced: makeSpec(1.0, 72.0, 14.0, 600.0),
  heavy: makeSpec(1.36, 74.0, 17.0, 540.0),
  slim: makeSpec(0.76, 70.0, 11.0, 680.0),
};

export interface PenWire {
  type: PenKind;
  x: number;
  y: number;
  angle: number;
  isOffTable: boolean;
}

export interface PenFightShotRecord {
  shotSeq: number;
  shooterIndex: number;
  dx: number;
  dy: number;
  vx: number;
  vy: number;
  roundBefore: number;
  tableBefore: PenFightTableType;
  pensBefore: [PenWire, PenWire];
}

export interface PenFightState extends BaseState {
  pens: [PenWire, PenWire];
  scores: [number, number];
  round: number;
  tableType: PenFightTableType;
  statusMessage: string;
  lastShot: PenFightShotRecord | null;
}

interface SimPen {
  type: PenKind;
  x: number;
  y: number;
  vx: number;
  vy: number;
  angle: number;
  angularVelocity: number;
  radius: number;
  length: number;
  width: number;
  mass: number;
  momentOfInertia: number;
  isOffTable: boolean;
  fallProgress: number;
}

export function tableForRound(round: number): PenFightTableType {
  return round === 2 ? 'hole' : 'classic';
}

function initialPens(p1Type: PenKind = 'balanced', p2Type: PenKind = 'balanced'): [PenWire, PenWire] {
  return [
    {
      type: p1Type,
      x: PLAYER1_INIT_POS.x,
      y: PLAYER1_INIT_POS.y,
      angle: PLAYER1_INIT_ANGLE,
      isOffTable: false,
    },
    {
      type: p2Type,
      x: PLAYER2_INIT_POS.x,
      y: PLAYER2_INIT_POS.y,
      angle: PLAYER2_INIT_ANGLE,
      isOffTable: false,
    },
  ];
}

function toSimPen(w: PenWire): SimPen {
  const spec = PEN_SPECS[w.type];
  return {
    type: w.type,
    x: w.x,
    y: w.y,
    vx: 0,
    vy: 0,
    angle: w.angle,
    angularVelocity: 0,
    radius: spec.radius,
    length: spec.length,
    width: spec.width,
    mass: spec.mass,
    momentOfInertia: spec.momentOfInertia,
    isOffTable: w.isOffTable,
    fallProgress: w.isOffTable ? 1.0 : 0.0,
  };
}

function toWire(p: SimPen): PenWire {
  return {
    type: p.type,
    x: p.x,
    y: p.y,
    angle: p.angle,
    isOffTable: p.isOffTable,
  };
}

function normalizeAngle(angle: number): number {
  let a = angle % (2 * Math.PI);
  if (a > Math.PI) a -= 2 * Math.PI;
  if (a < -Math.PI) a += 2 * Math.PI;
  return a;
}

function spineEndpoints(p: SimPen): { ax: number; ay: number; bx: number; by: number } {
  const fx = Math.cos(p.angle);
  const fy = Math.sin(p.angle);
  const half = Math.max(0.0, (p.length - p.width) / 2.0);
  return {
    ax: p.x - fx * half,
    ay: p.y - fy * half,
    bx: p.x + fx * half,
    by: p.y + fy * half,
  };
}

function clamp01(v: number): number {
  return Math.max(0.0, Math.min(1.0, v));
}

function clampLen(vx: number, vy: number, maxLen: number): { vx: number; vy: number } {
  const lenSq = vx * vx + vy * vy;
  if (lenSq > maxLen * maxLen) {
    const len = Math.sqrt(lenSq);
    if (len === 0.0) return { vx: 0, vy: 0 };
    const s = maxLen / len;
    return { vx: vx * s, vy: vy * s };
  }
  return { vx, vy };
}

function integrateMotion(pen: SimPen, dt: number): void {
  if (pen.isOffTable) {
    if (pen.fallProgress < 1.0) {
      pen.fallProgress = clamp01(pen.fallProgress + dt * 2.5);
      pen.x += pen.vx * (dt * 0.4);
      pen.y += pen.vy * (dt * 0.4);
      pen.angle += pen.angularVelocity * (dt * 0.4);
    } else {
      pen.vx = 0;
      pen.vy = 0;
      pen.angularVelocity = 0;
    }
    return;
  }

  const clamped = clampLen(pen.vx, pen.vy, MAX_SPEED);
  pen.vx = clamped.vx;
  pen.vy = clamped.vy;
  pen.angularVelocity = Math.max(-MAX_ANGULAR_SPEED, Math.min(MAX_ANGULAR_SPEED, pen.angularVelocity));

  if (pen.vx * pen.vx + pen.vy * pen.vy > 0.0) {
    pen.x += pen.vx * dt;
    pen.y += pen.vy * dt;
  }
  if (Math.abs(pen.angularVelocity) > 0.0) {
    pen.angle = normalizeAngle(pen.angle + pen.angularVelocity * dt);
  }
}

function checkTableBounds(pen: SimPen, tableType: PenFightTableType): void {
  if (pen.isOffTable) return;
  if (pen.x < 0.0 || pen.x > TABLE_WIDTH || pen.y < 0.0 || pen.y > TABLE_HEIGHT) {
    pen.isOffTable = true;
    pen.fallProgress = 0.0;
    return;
  }
  if (tableType === 'hole') {
    const dx = pen.x - HOLE_CENTER.x;
    const dy = pen.y - HOLE_CENTER.y;
    if (Math.sqrt(dx * dx + dy * dy) <= HOLE_RADIUS) {
      pen.isOffTable = true;
      pen.fallProgress = 0.0;
    }
  }
}

function closestPointsOnSegments(
  p1x: number, p1y: number, q1x: number, q1y: number,
  p2x: number, p2y: number, q2x: number, q2y: number,
) {
  const d1x = q1x - p1x;
  const d1y = q1y - p1y;
  const d2x = q2x - p2x;
  const d2y = q2y - p2y;
  const rx = p1x - p2x;
  const ry = p1y - p2y;

  const a = d1x * d1x + d1y * d1y;
  const e = d2x * d2x + d2y * d2y;
  const f = d2x * rx + d2y * ry;

  let s: number;
  let t: number;

  if (a <= 1e-8 && e <= 1e-8) {
    s = 0.0;
    t = 0.0;
  } else if (a <= 1e-8) {
    s = 0.0;
    t = clamp01(f / e);
  } else if (e <= 1e-8) {
    t = 0.0;
    s = clamp01(-(d1x * rx + d1y * ry) / a);
  } else {
    const c = d1x * rx + d1y * ry;
    const b = d1x * d2x + d1y * d2y;
    const denom = a * e - b * b;

    s = Math.abs(denom) > 1e-8 ? clamp01((b * f - c * e) / denom) : 0.0;
    t = (b * s + f) / e;

    if (t < 0.0) {
      t = 0.0;
      s = clamp01(-c / a);
    } else if (t > 1.0) {
      t = 1.0;
      s = clamp01((b - c) / a);
    }
  }

  const c1x = p1x + d1x * s;
  const c1y = p1y + d1y * s;
  const c2x = p2x + d2x * t;
  const c2y = p2y + d2y * t;
  const dist = Math.hypot(c1x - c2x, c1y - c2y);

  return { c1x, c1y, c2x, c2y, dist };
}

function resolveCapsuleCollision(a: SimPen, b: SimPen): void {
  const sA = spineEndpoints(a);
  const sB = spineEndpoints(b);
  const seg = closestPointsOnSegments(sA.ax, sA.ay, sA.bx, sA.by, sB.ax, sB.ay, sB.bx, sB.by);
  const radiusSum = a.radius + b.radius;
  if (seg.dist >= radiusSum) return;

  const dist = seg.dist;
  const overlap = radiusSum - dist;

  let nx: number;
  let ny: number;
  if (dist > 1e-5) {
    nx = (seg.c1x - seg.c2x) / dist;
    ny = (seg.c1y - seg.c2y) / dist;
  } else {
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    const len = Math.hypot(dx, dy);
    if (len > 1e-5) {
      nx = dx / len;
      ny = dy / len;
    } else {
      nx = 0.0;
      ny = -1.0;
    }
  }

  const cx = (seg.c1x + seg.c2x) * 0.5;
  const cy = (seg.c1y + seg.c2y) * 0.5;

  const invMassA = 1.0 / a.mass;
  const invMassB = 1.0 / b.mass;
  const totalInvMass = invMassA + invMassB;

  a.x += nx * (overlap * (invMassA / totalInvMass));
  a.y += ny * (overlap * (invMassA / totalInvMass));
  b.x -= nx * (overlap * (invMassB / totalInvMass));
  b.y -= ny * (overlap * (invMassB / totalInvMass));

  const rAx = cx - a.x;
  const rAy = cy - a.y;
  const rBx = cx - b.x;
  const rBy = cy - b.y;

  const vAcx = a.vx - a.angularVelocity * rAy;
  const vAcy = a.vy + a.angularVelocity * rAx;
  const vBcx = b.vx - b.angularVelocity * rBy;
  const vBcy = b.vy + b.angularVelocity * rBx;

  const relVx = vAcx - vBcx;
  const relVy = vAcy - vBcy;
  const velAlongNormal = relVx * nx + relVy * ny;
  if (velAlongNormal >= 0.0) return;

  const invIA = 1.0 / a.momentOfInertia;
  const invIB = 1.0 / b.momentOfInertia;

  const rACrossN = rAx * ny - rAy * nx;
  const rBCrossN = rBx * ny - rBy * nx;
  const kn = invMassA + invMassB + rACrossN * rACrossN * invIA + rBCrossN * rBCrossN * invIB;
  if (kn <= 0.0) return;

  const jn = (-(1.0 + BOUNCE) * velAlongNormal) / kn;
  const impNx = nx * jn;
  const impNy = ny * jn;

  const tx = -ny;
  const ty = nx;
  const vt = relVx * tx + relVy * ty;
  const rACrossT = rAx * ty - rAy * tx;
  const rBCrossT = rBx * ty - rBy * tx;
  const kt = invMassA + invMassB + rACrossT * rACrossT * invIA + rBCrossT * rBCrossT * invIB;
  let jt = kt > 0.0 ? -vt / kt : 0.0;
  const maxJt = CONTACT_FRICTION * jn;
  jt = Math.max(-maxJt, Math.min(maxJt, jt));

  const totalImpX = impNx + tx * jt;
  const totalImpY = impNy + ty * jt;

  a.vx += totalImpX * invMassA;
  a.vy += totalImpY * invMassA;
  a.angularVelocity += (rAx * totalImpY - rAy * totalImpX) * invIA;

  b.vx -= totalImpX * invMassB;
  b.vy -= totalImpY * invMassB;
  b.angularVelocity -= (rBx * totalImpY - rBy * totalImpX) * invIB;

  const cA = clampLen(a.vx, a.vy, MAX_SPEED);
  a.vx = cA.vx;
  a.vy = cA.vy;
  const cB = clampLen(b.vx, b.vy, MAX_SPEED);
  b.vx = cB.vx;
  b.vy = cB.vy;
  a.angularVelocity = Math.max(-MAX_ANGULAR_SPEED, Math.min(MAX_ANGULAR_SPEED, a.angularVelocity));
  b.angularVelocity = Math.max(-MAX_ANGULAR_SPEED, Math.min(MAX_ANGULAR_SPEED, b.angularVelocity));
}

function applyOverhangEdgePhysics(pen: SimPen, dt: number): void {
  const { ax, ay, bx, by } = spineEndpoints(pen);
  let insideCount = 0;
  let sumX = 0.0;
  let sumY = 0.0;

  for (let i = 0; i < SPINE_SAMPLE_COUNT; i++) {
    const t = i / (SPINE_SAMPLE_COUNT - 1);
    const px = ax + (bx - ax) * t;
    const py = ay + (by - ay) * t;
    if (px >= 0.0 && px <= TABLE_WIDTH && py >= 0.0 && py <= TABLE_HEIGHT) {
      insideCount++;
      sumX += px;
      sumY += py;
    }
  }

  const lenSq = pen.vx * pen.vx + pen.vy * pen.vy;
  if (insideCount > 0 && insideCount < SPINE_SAMPLE_COUNT && lenSq > 1.0) {
    const rSupX = sumX / insideCount - pen.x;
    const rSupY = sumY / insideCount - pen.y;
    const len = Math.sqrt(lenSq);
    const fricMag = FRICTION * pen.mass * (insideCount / SPINE_SAMPLE_COUNT);
    const fricFx = (-pen.vx / len) * fricMag;
    const fricFy = (-pen.vy / len) * fricMag;
    const torque = (rSupX * fricFy - rSupY * fricFx) * OVERHANG_TORQUE_FACTOR;
    pen.angularVelocity += (torque / pen.momentOfInertia) * dt;
  }
}

function applyFriction(pen: SimPen, dt: number): void {
  if (pen.isOffTable) return;

  const speed = Math.hypot(pen.vx, pen.vy);
  if (speed > 0.0) {
    if (speed < STOP_THRESHOLD) {
      pen.vx = 0.0;
      pen.vy = 0.0;
    } else {
      let newSpeed = speed - FRICTION * dt;
      newSpeed *= 1.0 - VISCOUS_DAMPING * dt;
      if (newSpeed < STOP_THRESHOLD) {
        pen.vx = 0.0;
        pen.vy = 0.0;
      } else {
        const ratio = newSpeed / speed;
        pen.vx *= ratio;
        pen.vy *= ratio;
      }
    }
  }

  const spinSpeed = Math.abs(pen.angularVelocity);
  if (spinSpeed > 0.0) {
    if (spinSpeed < ANGULAR_STOP_THRESHOLD) {
      pen.angularVelocity = 0.0;
    } else {
      let newSpin = spinSpeed - ANGULAR_FRICTION * dt;
      newSpin *= 1.0 - ANGULAR_VISCOUS_DAMPING * dt;
      pen.angularVelocity =
        newSpin < ANGULAR_STOP_THRESHOLD ? 0.0 : (pen.angularVelocity > 0 ? 1.0 : -1.0) * newSpin;
    }
  }

  applyOverhangEdgePhysics(pen, dt);
}

function isPenResting(pen: SimPen): boolean {
  if (pen.isOffTable) {
    return pen.fallProgress >= 1.0 || (pen.vx === 0.0 && pen.vy === 0.0 && pen.angularVelocity === 0.0);
  }
  return pen.vx === 0.0 && pen.vy === 0.0 && pen.angularVelocity === 0.0;
}

export function simulateShot(
  pensIn: [PenWire, PenWire],
  shooterIndex: number,
  vx: number,
  vy: number,
  tableType: PenFightTableType,
): [SimPen, SimPen] {
  const pen1 = toSimPen(pensIn[0]);
  const pen2 = toSimPen(pensIn[1]);
  const shooter = shooterIndex === 0 ? pen1 : pen2;
  const clamped = clampLen(vx, vy, MAX_SPEED);
  shooter.vx = clamped.vx;
  shooter.vy = clamped.vy;
  shooter.angularVelocity = 0.0;
  shooter.angle = Math.atan2(shooter.vy, shooter.vx);

  const subStepDt = FIXED_TIMESTEP / PHYSICS_SUBSTEPS;
  let elapsed = 0.0;
  while (elapsed < MAX_MOTION_TIME) {
    for (let s = 0; s < PHYSICS_SUBSTEPS; s++) {
      integrateMotion(pen1, subStepDt);
      integrateMotion(pen2, subStepDt);
      checkTableBounds(pen1, tableType);
      checkTableBounds(pen2, tableType);
      if (!pen1.isOffTable && !pen2.isOffTable) {
        resolveCapsuleCollision(pen1, pen2);
      }
      applyFriction(pen1, subStepDt);
      applyFriction(pen2, subStepDt);
    }
    elapsed += FIXED_TIMESTEP;
    if (isPenResting(pen1) && isPenResting(pen2)) break;
  }

  if (!pen1.isOffTable) {
    pen1.vx = 0;
    pen1.vy = 0;
    pen1.angularVelocity = 0;
  }
  if (!pen2.isOffTable) {
    pen2.vx = 0;
    pen2.vy = 0;
    pen2.angularVelocity = 0;
  }

  return [pen1, pen2];
}

function clone(s: PenFightState): PenFightState {
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    pens: [{ ...s.pens[0] }, { ...s.pens[1] }],
    scores: [s.scores[0], s.scores[1]],
    lastShot: s.lastShot
      ? {
          ...s.lastShot,
          pensBefore: [{ ...s.lastShot.pensBefore[0] }, { ...s.lastShot.pensBefore[1] }],
        }
      : null,
  };
}

function settleLeavers(state: PenFightState, active: Set<string>): void {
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

export const penFight: GameModule<PenFightState> = {
  id: 'pen_fight',
  minPlayers: 2,
  maxPlayers: 2,

  init(userIds, now, version = 0): PenFightState {
    if (userIds.length !== 2) throw new Error('Pen Fight needs exactly 2 players.');
    return {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      pens: initialPens(),
      scores: [0, 0],
      round: 1,
      tableType: 'classic',
      statusMessage: 'Drag backward from your pen and release to flick.',
      lastShot: null,
      winnerId: null,
      version,
      turnDeadline: now + TURN_MS,
    };
  },

  move(state, userId, input, ctx): GameResult<PenFightState> {
    if (isOver(state)) return { error: 'The game is already over.' };
    if (!input || typeof input !== 'object' || Array.isArray(input)) {
      return { error: 'Provide { dx, dy, power } or { penType }.' };
    }

    const body = input as Record<string, unknown>;

    // Optional pre-break pen style switch before the first shot of the match.
    if (typeof body.penType === 'string' && body.dx === undefined && body.dy === undefined) {
      if (state.lastShot !== null) {
        return { error: 'Cannot change pen after shots have started.' };
      }
      const actorIdx = state.players.findIndex((p) => p.userId === userId);
      if (actorIdx === -1) return { error: 'You are not in this match.' };
      if (body.penType !== 'balanced' && body.penType !== 'heavy' && body.penType !== 'slim') {
        return { error: 'penType must be balanced, heavy, or slim.' };
      }
      const next = clone(state);
      next.pens[actorIdx].type = body.penType;
      next.version += 1;
      next.turnDeadline = ctx.now + TURN_MS;
      return { state: next };
    }

    if (state.players[state.turn].userId !== userId) {
      return { error: 'It is not your turn.' };
    }

    const { dx, dy, power } = body;
    if (
      typeof dx !== 'number' || !Number.isFinite(dx) ||
      typeof dy !== 'number' || !Number.isFinite(dy) ||
      typeof power !== 'number' || !Number.isFinite(power)
    ) {
      return { error: 'dx, dy and power must be finite numbers.' };
    }
    if (power < 0.05 || power > 1.0) {
      return { error: 'power must be between 0.05 and 1.0.' };
    }
    const dirLen = Math.hypot(dx, dy);
    if (dirLen < 1e-6) {
      return { error: 'Direction vector cannot be zero.' };
    }

    const next = clone(state);
    const shooterIdx = next.turn;
    const oppIdx = 1 - shooterIdx;
    const pensBefore: [PenWire, PenWire] = [{ ...next.pens[0] }, { ...next.pens[1] }];
    const roundBefore = next.round;
    const tableBefore = next.tableType;

    const ux = dx / dirLen;
    const uy = dy / dirLen;
    const speed = power * PEN_SPECS[next.pens[shooterIdx].type].powerCap;
    const vx = ux * speed;
    const vy = uy * speed;

    const [sim1, sim2] = simulateShot(pensBefore, shooterIdx, vx, vy, tableBefore);
    next.lastShot = {
      shotSeq: (state.lastShot?.shotSeq ?? 0) + 1,
      shooterIndex: shooterIdx,
      dx: ux,
      dy: uy,
      vx,
      vy,
      roundBefore,
      tableBefore,
      pensBefore,
    };

    const p1Fell = sim1.isOffTable;
    const p2Fell = sim2.isOffTable;
    const shooterFell = shooterIdx === 0 ? p1Fell : p2Fell;
    const opponentFell = shooterIdx === 0 ? p2Fell : p1Fell;

    if (p1Fell || p2Fell) {
      // Exact rule: if shooter's own pen fell (alone or both), opponent wins the round;
      // only if opponent fell alone does the shooter win the round.
      const roundWinnerIdx = shooterFell ? oppIdx : shooterIdx;
      next.scores[roundWinnerIdx] += 1;

      if (next.scores[roundWinnerIdx] >= ROUNDS_TO_WIN) {
        next.pens = [toWire(sim1), toWire(sim2)];
        next.winnerId = next.players[roundWinnerIdx].userId;
        next.statusMessage = shooterFell
          ? (opponentFell ? 'Both pens fell off! Opponent wins the match.' : 'Self-foul off table! Opponent wins the match.')
          : 'Knockout! Match won!';
      } else {
        next.round += 1;
        next.tableType = tableForRound(next.round);
        next.pens = initialPens(next.pens[0].type, next.pens[1].type);
        next.turn = oppIdx;
        next.statusMessage = shooterFell
          ? `Round ${roundBefore} lost (foul) · Round ${next.round} starts!`
          : `Knockout! Round ${next.round} (${next.tableType === 'hole' ? 'Hole Table' : 'Classic Table'})`;
      }
    } else {
      next.pens = [toWire(sim1), toWire(sim2)];
      next.turn = oppIdx;
      next.statusMessage = 'Nice shot! Next turn.';
    }

    next.version += 1;
    next.turnDeadline = ctx.now + TURN_MS;
    settleLeavers(next, ctx.active);
    return { state: next };
  },

  skip(state, active, now): GameResult<PenFightState> {
    if (isOver(state)) return { error: 'The game is already over.' };
    if (now < state.turnDeadline) return { error: 'The turn has not expired yet.' };
    const next = clone(state);
    const remaining = next.players.filter((p) => active.has(p.userId));
    if (remaining.length < 2) {
      settleLeavers(next, active);
    } else {
      next.turn = 1 - next.turn;
      next.statusMessage = 'Turn skipped (timeout).';
    }
    next.version += 1;
    next.turnDeadline = now + TURN_MS;
    return { state: next };
  },
};
