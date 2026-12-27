// =============================================================================
// MAWA RIVALS — PURE 9x9 AUTHORITATIVE BOARD & BFS PATHFINDING VALIDATOR (TS)
// Shared by the `submit-move` Supabase Edge Function and CI unit tests.
// Matches BoardLogic.gd & 20261228000000_authoritative_crossplay.sql 1-to-1!
// =============================================================================

export const GRID_SIZE = 9;
export const WALL_GRID = 8;
export const PROTOCOL_VERSION = 2;

export interface PlayerState {
  seat: number;
  x: number;
  y: number;
  start_x: number;
  start_y: number;
  goal_axis: "x" | "y";
  goal_val: 0 | 8;
  walls_left: number;
  team_id: number;
  stealth_turns: number;
  frozen_turns: number;
  finished: boolean;
  finish_rank: number;
}

export interface BoardState {
  grid_size: number;
  wall_grid: number;
  players: PlayerState[];
  h_walls: Record<string, number>;
  v_walls: Record<string, number>;
  finish_order: number[];
}

export interface MoveValidationResult {
  ok: boolean;
  code?: string;
  error?: string;
  sanitizedPayload?: Record<string, unknown>;
}

export function isInBounds(x: number, y: number): boolean {
  return Number.isInteger(x) && Number.isInteger(y) && x >= 0 && x < GRID_SIZE && y >= 0 && y < GRID_SIZE;
}

export function isEdgeBlocked(
  ax: number,
  ay: number,
  bx: number,
  by: number,
  hWalls: Record<string, number>,
  vWalls: Record<string, number>,
): boolean {
  const dx = bx - ax;
  const dy = by - ay;
  if (Math.abs(dx) + Math.abs(dy) !== 1) return true;
  if (!isInBounds(bx, by)) return true;

  if (dy === 1) {
    return (`${ax}_${ay}` in hWalls) || (`${ax - 1}_${ay}` in hWalls);
  }
  if (dy === -1) {
    return (`${ax}_${ay - 1}` in hWalls) || (`${ax - 1}_${ay - 1}` in hWalls);
  }
  if (dx === 1) {
    return (`${ax}_${ay}` in vWalls) || (`${ax}_${ay - 1}` in vWalls);
  }
  return (`${ax - 1}_${ay}` in vWalls) || (`${ax - 1}_${ay - 1}` in vWalls);
}

export function bfsHasPath9x9(
  startX: number,
  startY: number,
  goalAxis: "x" | "y",
  goalVal: number,
  hWalls: Record<string, number>,
  vWalls: Record<string, number>,
): boolean {
  if (!isInBounds(startX, startY)) return true;
  if ((goalAxis === "y" && startY === goalVal) || (goalAxis === "x" && startX === goalVal)) {
    return true;
  }

  const visited = new Uint8Array(81);
  const qx = new Int8Array(81);
  const qy = new Int8Array(81);
  let head = 0;
  let tail = 0;

  qx[tail] = startX;
  qy[tail] = startY;
  tail++;
  visited[startY * 9 + startX] = 1;

  const dirs: ReadonlyArray<readonly [number, number]> = [
    [0, -1],
    [0, 1],
    [-1, 0],
    [1, 0],
  ];

  while (head < tail) {
    const cx = qx[head];
    const cy = qy[head];
    head++;

    for (const [ddx, ddy] of dirs) {
      const nx = cx + ddx;
      const ny = cy + ddy;
      if (nx < 0 || nx >= GRID_SIZE || ny < 0 || ny >= GRID_SIZE) continue;
      const idx = ny * 9 + nx;
      if (visited[idx] === 1) continue;
      if (isEdgeBlocked(cx, cy, nx, ny, hWalls, vWalls)) continue;
      if ((goalAxis === "y" && ny === goalVal) || (goalAxis === "x" && nx === goalVal)) {
        return true;
      }
      visited[idx] = 1;
      qx[tail] = nx;
      qy[tail] = ny;
      tail++;
    }
  }
  return false;
}

export function validateWallPlacement(
  board: BoardState,
  actorSeat: number,
  wx: number,
  wy: number,
  horizontal: boolean,
  isLaser = false,
): MoveValidationResult {
  const actor = board.players[actorSeat];
  if (!actor) {
    return { ok: false, code: "ERR_INVALID_SEAT", error: "Siège joueur invalide." };
  }
  if (!isLaser && actor.walls_left <= 0) {
    return { ok: false, code: "ERR_NO_WALLS_LEFT", error: "Plus aucun mur disponible !" };
  }
  if (!Number.isInteger(wx) || !Number.isInteger(wy) || wx < 0 || wx >= WALL_GRID || wy < 0 || wy >= WALL_GRID) {
    return { ok: false, code: "ERR_WALL_OUT_OF_BOUNDS", error: "Emplacement de mur hors limites (0..7)." };
  }

  const key = `${wx}_${wy}`;
  if (horizontal) {
    if (
      key in board.h_walls ||
      `${wx - 1}_${wy}` in board.h_walls ||
      `${wx + 1}_${wy}` in board.h_walls ||
      key in board.v_walls
    ) {
      return { ok: false, code: "ERR_WALL_OVERLAP", error: "Chevauchement ou croisement de mur interdit." };
    }
  } else {
    if (
      key in board.v_walls ||
      `${wx}_${wy - 1}` in board.v_walls ||
      `${wx}_${wy + 1}` in board.v_walls ||
      key in board.h_walls
    ) {
      return { ok: false, code: "ERR_WALL_OVERLAP", error: "Chevauchement ou croisement de mur interdit." };
    }
  }

  const nextH = horizontal ? { ...board.h_walls, [key]: actorSeat } : board.h_walls;
  const nextV = horizontal ? board.v_walls : { ...board.v_walls, [key]: actorSeat };

  for (const pl of board.players) {
    if (pl.finished) continue;
    if (!bfsHasPath9x9(pl.x, pl.y, pl.goal_axis, pl.goal_val, nextH, nextV)) {
      return {
        ok: false,
        code: "ERR_WALL_BLOCKS_PATH",
        error: "Mur interdit : aucun joueur ne peut être totalement enfermé !",
      };
    }
  }

  return { ok: true };
}

export function validatePawnMove(
  board: BoardState,
  actorSeat: number,
  targetX: number,
  targetY: number,
): MoveValidationResult {
  const actor = board.players[actorSeat];
  if (!actor) {
    return { ok: false, code: "ERR_INVALID_SEAT", error: "Siège joueur invalide." };
  }
  if (!isInBounds(targetX, targetY)) {
    return { ok: false, code: "ERR_OUT_OF_BOUNDS", error: "Déplacement hors du plateau 9x9." };
  }

  for (const pl of board.players) {
    if (pl.seat !== actorSeat && !pl.finished && pl.stealth_turns === 0) {
      if (pl.x === targetX && pl.y === targetY) {
        return { ok: false, code: "ERR_TILE_OCCUPIED", error: "Cette case est déjà occupée." };
      }
    }
  }

  const dx = targetX - actor.x;
  const dy = targetY - actor.y;

  // 1) Orthogonal 1-tile step
  if (Math.abs(dx) + Math.abs(dy) === 1) {
    if (!isEdgeBlocked(actor.x, actor.y, targetX, targetY, board.h_walls, board.v_walls)) {
      return { ok: true };
    }
    return { ok: false, code: "ERR_BLOCKED_BY_WALL", error: "Un mur bloque ce passage." };
  }

  // 2) Straight 2-tile jump over adjacent rival
  if ((Math.abs(dx) === 2 && dy === 0) || (dx === 0 && Math.abs(dy) === 2)) {
    const mx = actor.x + dx / 2;
    const my = actor.y + dy / 2;
    const midOccupied = board.players.some((p) => p.seat !== actorSeat && !p.finished && p.x === mx && p.y === my);
    if (
      midOccupied &&
      !isEdgeBlocked(actor.x, actor.y, mx, my, board.h_walls, board.v_walls) &&
      !isEdgeBlocked(mx, my, targetX, targetY, board.h_walls, board.v_walls)
    ) {
      return { ok: true };
    }
  }

  // 3) Diagonal jump around adjacent rival
  if (Math.abs(dx) === 1 && Math.abs(dy) === 1) {
    for (const p of board.players) {
      if (p.seat === actorSeat || p.finished) continue;
      if (
        (p.x === actor.x + dx && p.y === actor.y) ||
        (p.x === actor.x && p.y === actor.y + dy)
      ) {
        if (
          !isEdgeBlocked(actor.x, actor.y, p.x, p.y, board.h_walls, board.v_walls) &&
          !isEdgeBlocked(p.x, p.y, targetX, targetY, board.h_walls, board.v_walls)
        ) {
          return { ok: true };
        }
      }
    }
  }

  return { ok: false, code: "ERR_ILLEGAL_MOVE", error: "Déplacement illégal rejeté par le serveur." };
}

export function sanitizeStealthPayload(
  moveType: string,
  payload: Record<string, unknown>,
): Record<string, unknown> {
  if (moveType !== "stealth_move") return { ...payload };
  const copy: Record<string, unknown> = { ...payload };
  delete copy.target;
  delete copy.pos;
  delete copy.x;
  delete copy.y;
  delete copy.from_pos;
  return copy;
}
