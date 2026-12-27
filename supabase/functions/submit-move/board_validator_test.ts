// =============================================================================
// MAWA RIVALS — DENO UNIT TESTS FOR AUTHORITATIVE SERVER 9x9 BFS VALIDATOR
// Executed in CI via: deno test supabase/functions/submit-move/board_validator_test.ts
// =============================================================================

import {
  bfsHasPath9x9,
  type BoardState,
  sanitizeStealthPayload,
  validatePawnMove,
  validateWallPlacement,
} from "../_shared/board_validator.ts";

function assert(cond: boolean, msg: string): void {
  if (!cond) throw new Error(`Assertion failed: ${msg}`);
}

function makeInitialBoard2P(): BoardState {
  return {
    grid_size: 9,
    wall_grid: 8,
    players: [
      {
        seat: 0,
        x: 4,
        y: 0,
        start_x: 4,
        start_y: 0,
        goal_axis: "y",
        goal_val: 8,
        walls_left: 10,
        team_id: -1,
        stealth_turns: 0,
        frozen_turns: 0,
        finished: false,
        finish_rank: 0,
      },
      {
        seat: 1,
        x: 4,
        y: 8,
        start_x: 4,
        start_y: 8,
        goal_axis: "y",
        goal_val: 0,
        walls_left: 10,
        team_id: -1,
        stealth_turns: 0,
        frozen_turns: 0,
        finished: false,
        finish_rank: 0,
      },
    ],
    h_walls: {},
    v_walls: {},
    finish_order: [],
  };
}

Deno.test("9x9 pawn move: orthogonal step, wall block, straight & diagonal jumps", () => {
  const board = makeInitialBoard2P();
  assert(validatePawnMove(board, 0, 4, 1).ok, "1-step South should be valid");
  assert(!validatePawnMove(board, 0, 4, 2).ok, "2-step without rival should be rejected");

  board.h_walls["4_0"] = 1;
  assert(!validatePawnMove(board, 0, 4, 1).ok, "Step across horizontal wall must fail");

  // Jump & diagonal jump
  board.h_walls = {};
  board.players[0].x = 4;
  board.players[0].y = 3;
  board.players[1].x = 4;
  board.players[1].y = 4;
  assert(validatePawnMove(board, 0, 4, 5).ok, "Straight jump over rival at (4,4) must succeed");

  board.h_walls["4_4"] = 1;
  assert(!validatePawnMove(board, 0, 4, 5).ok, "Straight jump blocked by back wall must fail");
  assert(validatePawnMove(board, 0, 3, 4).ok, "Diagonal jump left around blocked rival must succeed");
  assert(validatePawnMove(board, 0, 5, 4).ok, "Diagonal jump right around blocked rival must succeed");
});

Deno.test("9x9 wall placement: bounds, collinear overlaps, cross '+' & BFS anti-trap", () => {
  const board = makeInitialBoard2P();
  assert(!validateWallPlacement(board, 0, -1, 0, true).ok, "Negative wall coordinate rejected");
  assert(!validateWallPlacement(board, 0, 8, 0, true).ok, "Wall coordinate 8 rejected");

  board.h_walls["3_3"] = 0;
  assert(!validateWallPlacement(board, 1, 3, 3, true).ok, "Exact overlap rejected");
  assert(!validateWallPlacement(board, 1, 2, 3, true).ok, "Left partial overlap rejected");
  assert(!validateWallPlacement(board, 1, 4, 3, true).ok, "Right partial overlap rejected");
  assert(!validateWallPlacement(board, 1, 3, 3, false).ok, "Perpendicular '+' cross rejected");
  assert(validateWallPlacement(board, 1, 5, 3, true).ok, "Adjacent non-overlapping wall accepted");

  // 2-tile pocket around player 0 at (4,0): v(3,0) + v(4,0) + h(4,1) seals P0 completely without '+' crossing!
  const cage = makeInitialBoard2P();
  cage.v_walls["3_0"] = 1;
  cage.v_walls["4_0"] = 1;
  const sealRes = validateWallPlacement(cage, 1, 4, 1, true);
  assert(!sealRes.ok && sealRes.code === "ERR_WALL_BLOCKS_PATH", "BFS must reject wall sealing player 0");

  // Full horizontal wall line with 1 gap at x=8 remains reachable
  const mazeH: Record<string, number> = { "0_2": 1, "2_2": 1, "4_2": 1, "6_2": 1 };
  assert(bfsHasPath9x9(4, 0, "y", 8, mazeH, {}), "Single open column x=8 keeps valid BFS path");
});

Deno.test("Anti-maphack stealth sanitizer strips all coordinates", () => {
  const sanitized = sanitizeStealthPayload("stealth_move", {
    target: [6, 5],
    pos: [6, 5],
    x: 6,
    y: 5,
    from_pos: [6, 4],
    remaining_turns: 2,
  });
  assert(!("target" in sanitized) && !("pos" in sanitized) && !("x" in sanitized), "Coordinates stripped");
  assert(sanitized.remaining_turns === 2, "Remaining turns preserved");
});
