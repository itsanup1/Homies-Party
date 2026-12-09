// Server-authoritative Battleship rules, mirroring lib/battleship/.
// 8x8 grid, 4 ships (4, 3, 3, 2). Fleet coordinates live in `_fleets` and are
// projected per-viewer via `projectState`, so an opponent never receives
// unhit ship positions over the wire.
import { randomInt } from 'crypto';
import { BaseState, GameModule, GameResult, MoveContext } from './types';

export const GRID_SIZE = 8;
export const PLACEMENT_MS = 60_000;
export const TURN_MS = 30_000;

export const SHIPS = [
  { type: 'battleship', name: 'Battleship', length: 4 },
  { type: 'cruiser', name: 'Cruiser', length: 3 },
  { type: 'submarine', name: 'Submarine', length: 3 },
  { type: 'destroyer', name: 'Destroyer', length: 2 },
] as const;

export type ShipTypeId = (typeof SHIPS)[number]['type'];
export type ShipOrientation = 'horizontal' | 'vertical';

export interface PlacedShip {
  type: ShipTypeId;
  row: number;
  col: number;
  orientation: ShipOrientation;
}

export interface BattleshipShot {
  row: number;
  col: number;
  hit: boolean;
}

export interface BattleshipLastShot {
  shooterId: string;
  targetId: string;
  row: number;
  col: number;
  hit: boolean;
  sunk: boolean;
  sunkShipType: ShipTypeId | null;
  sunkShipName: string | null;
}

export interface BattleshipState extends BaseState {
  simultaneous: boolean;
  phase: 'placement' | 'battle';
  placed: Record<string, boolean>;
  /** Server-only map of userId -> placed ships. Never sent directly to clients. */
  _fleets: Record<string, PlacedShip[]>;
  /** Keyed by target userId: shots fired against that player's board. */
  shots: Record<string, BattleshipShot[]>;
  /** Keyed by owner userId: only completely sunk ships are listed here. */
  sunkShips: Record<string, PlacedShip[]>;
  lastShot: BattleshipLastShot | null;
}

const SHIP_BY_TYPE = new Map<string, (typeof SHIPS)[number]>(SHIPS.map((s) => [s.type, s]));

export function shipCells(ship: PlacedShip): { row: number; col: number }[] {
  const def = SHIP_BY_TYPE.get(ship.type);
  if (!def) return [];
  const cells: { row: number; col: number }[] = [];
  for (let i = 0; i < def.length; i++) {
    cells.push({
      row: ship.orientation === 'vertical' ? ship.row + i : ship.row,
      col: ship.orientation === 'horizontal' ? ship.col + i : ship.col,
    });
  }
  return cells;
}

export function validateFleet(raw: unknown): { fleet: PlacedShip[] } | { error: string } {
  if (!Array.isArray(raw) || raw.length !== SHIPS.length) {
    return { error: `Place all ${SHIPS.length} ships first.` };
  }
  const seenTypes = new Set<string>();
  const occupied = new Set<string>();
  const fleet: PlacedShip[] = [];

  for (const item of raw) {
    if (!item || typeof item !== 'object') return { error: 'Invalid ship entry.' };
    const { type, row, col, orientation } = item as Record<string, unknown>;
    if (typeof type !== 'string' || !SHIP_BY_TYPE.has(type)) {
      return { error: 'Unknown ship type.' };
    }
    if (seenTypes.has(type)) {
      return { error: 'Duplicate ship type.' };
    }
    if (orientation !== 'horizontal' && orientation !== 'vertical') {
      return { error: 'Invalid ship orientation.' };
    }
    if (
      typeof row !== 'number' ||
      typeof col !== 'number' ||
      !Number.isInteger(row) ||
      !Number.isInteger(col)
    ) {
      return { error: 'Ship coordinates must be whole numbers.' };
    }
    const ship: PlacedShip = { type: type as ShipTypeId, row, col, orientation };
    const cells = shipCells(ship);
    for (const c of cells) {
      if (c.row < 0 || c.row >= GRID_SIZE || c.col < 0 || c.col >= GRID_SIZE) {
        return { error: 'Ship goes outside the 8x8 grid.' };
      }
      const key = `${c.row},${c.col}`;
      if (occupied.has(key)) {
        return { error: 'Ships cannot overlap.' };
      }
      occupied.add(key);
    }
    seenTypes.add(type);
    fleet.push(ship);
  }
  return { fleet };
}

export function randomFleet(pick = randomInt): PlacedShip[] {
  const occupied = new Set<string>();
  const fleet: PlacedShip[] = [];
  for (const def of SHIPS) {
    let placed: PlacedShip | null = null;
    for (let attempt = 0; attempt < 200; attempt++) {
      const orientation: ShipOrientation = pick(0, 2) === 0 ? 'horizontal' : 'vertical';
      const maxRow = orientation === 'vertical' ? GRID_SIZE - def.length : GRID_SIZE - 1;
      const maxCol = orientation === 'horizontal' ? GRID_SIZE - def.length : GRID_SIZE - 1;
      const row = pick(0, maxRow + 1);
      const col = pick(0, maxCol + 1);
      const candidate: PlacedShip = { type: def.type, row, col, orientation };
      const cells = shipCells(candidate);
      if (cells.every((c) => !occupied.has(`${c.row},${c.col}`))) {
        cells.forEach((c) => occupied.add(`${c.row},${c.col}`));
        placed = candidate;
        break;
      }
    }
    if (!placed) throw new Error('Failed to generate random fleet.');
    fleet.push(placed);
  }
  return fleet;
}

function clone(s: BattleshipState): BattleshipState {
  const copyMap = <T>(m: Record<string, T[]>) =>
    Object.fromEntries(Object.entries(m).map(([k, v]) => [k, v.map((x) => ({ ...x }))]));
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    placed: { ...s.placed },
    _fleets: copyMap(s._fleets),
    shots: copyMap(s.shots),
    sunkShips: copyMap(s.sunkShips),
    lastShot: s.lastShot ? { ...s.lastShot } : null,
  };
}

function settleLeavers(state: BattleshipState, active: Set<string>): boolean {
  const remaining = state.players.filter((p) => active.has(p.userId));
  if (remaining.length >= 2) return false;
  state.winnerId = remaining[0]?.userId ?? null;
  state.draw = remaining.length === 0;
  state.simultaneous = false;
  return true;
}

function isShipSunk(ship: PlacedShip, hits: Set<string>): boolean {
  return shipCells(ship).every((c) => hits.has(`${c.row},${c.col}`));
}

export const battleship: GameModule<BattleshipState> = {
  id: 'battleship',
  minPlayers: 2,
  maxPlayers: 2,

  init(userIds, now, version = 0): BattleshipState {
    if (userIds.length !== 2) throw new Error('Battleship needs exactly 2 players.');
    return {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      winnerId: null,
      draw: false,
      version,
      turnDeadline: now + PLACEMENT_MS,
      simultaneous: true,
      phase: 'placement',
      placed: Object.fromEntries(userIds.map((id) => [id, false])),
      _fleets: {},
      shots: Object.fromEntries(userIds.map((id) => [id, []])),
      sunkShips: Object.fromEntries(userIds.map((id) => [id, []])),
      lastShot: null,
    };
  },

  move(prev, userId, input, ctx): GameResult<BattleshipState> {
    if (prev.winnerId || prev.draw) return { error: 'The game is already over.' };

    const state = clone(prev);
    if (settleLeavers(state, ctx.active)) {
      state.version++;
      return { state };
    }

    if (!state.players.some((p) => p.userId === userId)) {
      return { error: 'You are not a player in this match.' };
    }

    if (state.phase === 'placement') {
      if (state.placed[userId]) return { error: 'Your fleet is already locked in.' };
      const parsed = validateFleet((input as { fleet?: unknown } | null)?.fleet);
      if ('error' in parsed) return { error: parsed.error };

      state._fleets[userId] = parsed.fleet;
      state.placed[userId] = true;

      if (state.players.every((p) => state.placed[p.userId])) {
        state.phase = 'battle';
        state.simultaneous = false;
        state.turn = 0;
        state.turnDeadline = ctx.now + TURN_MS;
      }
      state.version++;
      return { state };
    }

    // Battle phase
    if (state.players[state.turn].userId !== userId) {
      return { error: 'It is not your turn.' };
    }
    const row = (input as { row?: unknown } | null)?.row;
    const col = (input as { col?: unknown } | null)?.col;
    if (
      typeof row !== 'number' ||
      typeof col !== 'number' ||
      !Number.isInteger(row) ||
      !Number.isInteger(col) ||
      row < 0 ||
      row >= GRID_SIZE ||
      col < 0 ||
      col >= GRID_SIZE
    ) {
      return { error: 'Choose a valid cell on the 8x8 radar.' };
    }

    const targetId = state.players[1 - state.turn].userId;
    const targetShots = state.shots[targetId] ?? [];
    if (targetShots.some((s) => s.row === row && s.col === col)) {
      return { error: 'That coordinate has already been targeted.' };
    }

    const targetFleet = state._fleets[targetId] ?? [];
    const hitShip = targetFleet.find((ship) =>
      shipCells(ship).some((c) => c.row === row && c.col === col)
    );
    const hit = hitShip !== undefined;
    targetShots.push({ row, col, hit });
    state.shots[targetId] = targetShots;

    let sunk = false;
    let sunkShipType: ShipTypeId | null = null;
    let sunkShipName: string | null = null;

    if (hitShip) {
      const hitSet = new Set(targetShots.filter((s) => s.hit).map((s) => `${s.row},${s.col}`));
      if (isShipSunk(hitShip, hitSet)) {
        sunk = true;
        sunkShipType = hitShip.type;
        sunkShipName = SHIP_BY_TYPE.get(hitShip.type)?.name ?? hitShip.type;
        state.sunkShips[targetId] = [...(state.sunkShips[targetId] ?? []), { ...hitShip }];
      }
    }

    state.lastShot = {
      shooterId: userId,
      targetId,
      row,
      col,
      hit,
      sunk,
      sunkShipType,
      sunkShipName,
    };

    if ((state.sunkShips[targetId]?.length ?? 0) >= SHIPS.length) {
      state.winnerId = userId;
      state.simultaneous = false;
    } else {
      state.turn = 1 - state.turn;
      state.turnDeadline = ctx.now + TURN_MS;
    }

    state.version++;
    return { state };
  },

  skip(prev, active, now): GameResult<BattleshipState> {
    if (prev.winnerId || prev.draw) return { error: 'The game is already over.' };
    if (now < prev.turnDeadline) return { error: 'The turn has not timed out yet.' };

    const state = clone(prev);
    if (settleLeavers(state, active)) {
      state.version++;
      return { state };
    }

    if (state.phase === 'placement') {
      for (const p of state.players) {
        if (!state.placed[p.userId]) {
          state._fleets[p.userId] = randomFleet();
          state.placed[p.userId] = true;
        }
      }
      state.phase = 'battle';
      state.simultaneous = false;
      state.turn = 0;
      state.turnDeadline = now + TURN_MS;
      state.version++;
      return { state };
    }

    state.turn = 1 - state.turn;
    state.turnDeadline = now + TURN_MS;
    state.version++;
    return { state };
  },

  projectState(state, viewerUserId) {
    return {
      players: state.players,
      turn: state.turn,
      winnerId: state.winnerId,
      draw: state.draw,
      version: state.version,
      turnDeadline: state.turnDeadline,
      simultaneous: state.simultaneous,
      phase: state.phase,
      placed: state.placed,
      myFleet: state._fleets[viewerUserId] ?? [],
      shots: state.shots,
      sunkShips: state.sunkShips,
      lastShot: state.lastShot,
    };
  },
};
