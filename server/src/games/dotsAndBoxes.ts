// Dots & Boxes rules, mirroring lib/dots_and_boxes/dots_and_boxes_logic.dart.
import { BaseState, GameModule, GameResult, isOver } from './types';

export const ROWS = 4;
export const COLS = 4;
export const TURN_MS = 30_000;

export interface DotsEdge {
  horizontal: boolean;
  row: number;
  col: number;
}

export interface DotsCell {
  row: number;
  col: number;
}

export interface DotsAndBoxesState extends BaseState {
  rows: number;
  cols: number;
  hEdges: number[][];
  vEdges: number[][];
  boxes: number[][];
  scores: [number, number];
  lastEdge: DotsEdge | null;
  completedBoxes: DotsCell[];
}

function clone(s: DotsAndBoxesState): DotsAndBoxesState {
  return {
    ...s,
    players: s.players.map((p) => ({ ...p })),
    hEdges: s.hEdges.map((r) => [...r]),
    vEdges: s.vEdges.map((r) => [...r]),
    boxes: s.boxes.map((r) => [...r]),
    scores: [s.scores[0], s.scores[1]],
    lastEdge: s.lastEdge ? { ...s.lastEdge } : null,
    completedBoxes: s.completedBoxes.map((b) => ({ ...b })),
  };
}

function isBoxComplete(s: DotsAndBoxesState, r: number, c: number): boolean {
  return (
    s.hEdges[r][c] !== 0 &&
    s.hEdges[r + 1][c] !== 0 &&
    s.vEdges[r][c] !== 0 &&
    s.vEdges[r][c + 1] !== 0
  );
}

/** If a player left, the other wins; otherwise keep turn on an active player. */
function settleLeavers(state: DotsAndBoxesState, active: Set<string>): void {
  const remaining = state.players.filter((p) => active.has(p.userId));
  if (remaining.length < 2) {
    state.winnerId = remaining[0]?.userId ?? null;
    state.draw = remaining.length === 0;
    return;
  }
  for (let i = 0; i < state.players.length && !active.has(state.players[state.turn].userId); i++) {
    state.turn = (state.turn + 1) % state.players.length;
  }
}

export const dotsAndBoxes: GameModule<DotsAndBoxesState> = {
  id: 'dots_and_boxes',
  minPlayers: 2,
  maxPlayers: 2,

  init(userIds, now, version = 0) {
    if (userIds.length !== 2) throw new Error('Dots & Boxes needs exactly 2 players.');
    return {
      players: userIds.map((userId) => ({ userId })),
      turn: 0,
      rows: ROWS,
      cols: COLS,
      hEdges: Array.from({ length: ROWS + 1 }, () => Array(COLS).fill(0)),
      vEdges: Array.from({ length: ROWS }, () => Array(COLS + 1).fill(0)),
      boxes: Array.from({ length: ROWS }, () => Array(COLS).fill(0)),
      scores: [0, 0],
      lastEdge: null,
      completedBoxes: [],
      winnerId: null,
      draw: false,
      version,
      turnDeadline: now + TURN_MS,
    };
  },

  move(prev, userId, input, ctx): GameResult<DotsAndBoxesState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (!prev.players.some((p) => p.userId === userId)) {
      return { error: 'You are not in this game.' };
    }
    const body = (input && typeof input === 'object' ? input : null) as
      | { horizontal?: unknown; row?: unknown; col?: unknown }
      | null;
    const horizontal = body?.horizontal;
    const row = body?.row;
    const col = body?.col;
    if (typeof horizontal !== 'boolean' || typeof row !== 'number' || typeof col !== 'number') {
      return { error: 'Pick a line between two adjacent dots.' };
    }
    if (!Number.isInteger(row) || !Number.isInteger(col)) {
      return { error: 'Line coordinates must be whole numbers.' };
    }
    if (horizontal) {
      if (row < 0 || row > prev.rows || col < 0 || col >= prev.cols) {
        return { error: 'That horizontal line is out of bounds.' };
      }
    } else {
      if (row < 0 || row >= prev.rows || col < 0 || col > prev.cols) {
        return { error: 'That vertical line is out of bounds.' };
      }
    }

    const state = clone(prev);
    settleLeavers(state, ctx.active);
    if (isOver(state)) {
      state.version++;
      return { state };
    }
    if (state.players[state.turn].userId !== userId) {
      return { error: 'It is not your turn.' };
    }

    const mark = state.turn + 1;
    if (horizontal) {
      if (state.hEdges[row][col] !== 0) return { error: 'That line is already drawn.' };
      state.hEdges[row][col] = mark;
    } else {
      if (state.vEdges[row][col] !== 0) return { error: 'That line is already drawn.' };
      state.vEdges[row][col] = mark;
    }
    state.lastEdge = { horizontal, row, col };

    const candidates: [number, number][] = horizontal
      ? [[row - 1, col], [row, col]]
      : [[row, col - 1], [row, col]];

    const newlyCompleted: DotsCell[] = [];
    for (const [br, bc] of candidates) {
      if (br >= 0 && br < state.rows && bc >= 0 && bc < state.cols) {
        if (state.boxes[br][bc] === 0 && isBoxComplete(state, br, bc)) {
          state.boxes[br][bc] = mark;
          state.scores[state.turn] += 1;
          newlyCompleted.push({ row: br, col: bc });
        }
      }
    }
    state.completedBoxes = newlyCompleted;

    if (state.scores[0] + state.scores[1] === state.rows * state.cols) {
      if (state.scores[0] > state.scores[1]) {
        state.winnerId = state.players[0].userId;
      } else if (state.scores[1] > state.scores[0]) {
        state.winnerId = state.players[1].userId;
      } else {
        state.draw = true;
      }
    } else if (newlyCompleted.length === 0) {
      state.turn = 1 - state.turn;
    }

    state.turnDeadline = ctx.now + TURN_MS;
    state.version++;
    return { state };
  },

  skip(prev, active, now): GameResult<DotsAndBoxesState> {
    if (isOver(prev)) return { error: 'The game is already over.' };
    if (now < prev.turnDeadline) return { error: 'The turn has not expired yet.' };
    const state = clone(prev);
    settleLeavers(state, active);
    if (!isOver(state)) {
      state.turn = (state.turn + 1) % state.players.length;
      state.turnDeadline = now + TURN_MS;
    }
    state.version++;
    return { state };
  },
};

