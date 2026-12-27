extends RefCounted
class_name ArenaInputController

# ==============================================================================
# MAWA RIVALS — CROSS-DEVICE 16:9 FRAMING, SAFE AREAS & UNIFIED POINTER INPUT
# - Locks 1-to-1 geometric registration between the 16:9 painted world backdrop
#   pedestal and the tilted 3D 9x9 board across 20:9 phones, 16:9 monitors, and
#   4:3 tablets without black bars or horizontal border clipping.
# - Computes notch / Dynamic Island / home-indicator safe-area HUD insets in
#   logical canvas_items coordinates.
# - Unifies touch & mouse pointer picking with >=44px mobile ergonomics, finger
#   lift offset for ghost wall previewing, and generous valid-move tile snapping.
# ==============================================================================

const REF_ASPECT_16_9: float = 16.0 / 9.0
const REF_VERTICAL_FOV_DEG: float = 38.0
const BACKDROP_DISTANCE: float = 85.0
const BACKDROP_OVERSCAN: float = 1.03

const MIN_TOUCH_TARGET_PX: int = 44
const WALL_TOUCH_Y_OFFSET_PX: float = -30.0
const TOUCH_MOVE_SNAP_FACTOR: float = 0.94
const TOUCH_SWIPE_MIN_PX: float = 38.0
const TOUCH_DRAG_DEADZONE_PX: float = 14.0
const EMULATED_MOUSE_GUARD_MSEC: int = 350

# Optional override for automated device-notch QA testing (left, top, right, bottom in logical px)
static var simulated_safe_insets: Vector4i = Vector4i.ZERO

static func compute_16_9_arena_framing(
	vp_size: Vector2,
	tex_aspect: float = REF_ASPECT_16_9,
	ref_fov_deg: float = REF_VERTICAL_FOV_DEG,
	backdrop_dist: float = BACKDROP_DISTANCE
) -> Dictionary:
	var safe_w := maxf(16.0, vp_size.x)
	var safe_h := maxf(16.0, vp_size.y)
	var vp_aspect := safe_w / safe_h
	var ref_aspect := clampf(tex_aspect, 1.45, 2.15)
	var tan_half_ref := tan(deg_to_rad(ref_fov_deg * 0.5))

	var effective_fov := ref_fov_deg
	var tan_half_eff := tan_half_ref
	var aspect_uv_scale := Vector2.ONE

	if vp_aspect >= ref_aspect:
		# 16:9, 19.5:9, 20:9, 21:9 (Ultrawide smartphones & monitors):
		# Keep vertical FOV at 38° so the 3D 9x9 board sits at exact 16:9 height,
		# and map UV.x by (vp_aspect / ref_aspect) so the central 16:9 painted pedestal
		# stays 100% locked under the 3D board while outer wings mirror-blur seamlessly!
		aspect_uv_scale = Vector2(vp_aspect / ref_aspect, 1.0)
	else:
		# 16:10, 3:2, 4:3 (Tablets / iPads / split-screen):
		# Expand vertical FOV so horizontal 16:9 frustum fits completely without clipping
		# East/West directional borders, and map UV.y by (ref_aspect / vp_aspect) so the
		# central 16:9 painted pedestal stays 100% locked under the 3D board!
		tan_half_eff = tan_half_ref * (ref_aspect / vp_aspect)
		effective_fov = rad_to_deg(2.0 * atan(tan_half_eff))
		aspect_uv_scale = Vector2(1.0, ref_aspect / vp_aspect)

	var frustum_h := 2.0 * backdrop_dist * tan_half_eff
	var frustum_w := frustum_h * vp_aspect
	var quad_scale := Vector3(frustum_w * BACKDROP_OVERSCAN, frustum_h * BACKDROP_OVERSCAN, 1.0)

	return {
		"fov": effective_fov,
		"quad_scale": quad_scale,
		"aspect_uv_scale": aspect_uv_scale,
		"vp_aspect": vp_aspect,
	}

static func compute_safe_margins(
	vp: Viewport,
	base_left: int = 18,
	base_top: int = 14,
	base_right: int = 18,
	base_bottom: int = 0
) -> Dictionary:
	var inset_l := simulated_safe_insets.x
	var inset_t := simulated_safe_insets.y
	var inset_r := simulated_safe_insets.z
	var inset_b := simulated_safe_insets.w

	var is_handheld := OS.has_feature("android") or OS.has_feature("ios")
	var disp_name := DisplayServer.get_name().to_lower()
	var is_headless := (disp_name == "headless" or disp_name == "dummy")

	if not is_headless and vp != null:
		var win_mode := DisplayServer.window_get_mode()
		var use_hw_safe_area := is_handheld or win_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or win_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if use_hw_safe_area:
			var win_pos := DisplayServer.window_get_position()
			var win_sz := DisplayServer.window_get_size()
			var safe_rect := DisplayServer.get_display_safe_area()
			if win_sz.x > 0 and win_sz.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
				var logical_sz := vp.get_visible_rect().size
				var sx := logical_sz.x / float(win_sz.x)
				var sy := logical_sz.y / float(win_sz.y)
				var raw_l := maxi(0, safe_rect.position.x - win_pos.x)
				var raw_t := maxi(0, safe_rect.position.y - win_pos.y)
				var raw_r := maxi(0, (win_pos.x + win_sz.x) - (safe_rect.position.x + safe_rect.size.x))
				var raw_b := maxi(0, (win_pos.y + win_sz.y) - (safe_rect.position.y + safe_rect.size.y))
				inset_l = maxi(inset_l, clampi(int(roundf(float(raw_l) * sx)), 0, 96))
				inset_t = maxi(inset_t, clampi(int(roundf(float(raw_t) * sy)), 0, 64))
				inset_r = maxi(inset_r, clampi(int(roundf(float(raw_r) * sx)), 0, 96))
				inset_b = maxi(inset_b, clampi(int(roundf(float(raw_b) * sy)), 0, 48))

	return {
		"left": base_left + inset_l,
		"top": base_top + inset_t,
		"right": base_right + inset_r,
		"bottom": base_bottom + inset_b,
		"inset_left": inset_l,
		"inset_top": inset_t,
		"inset_right": inset_r,
		"inset_bottom": inset_b,
	}

static func apply_wall_touch_offset(screen_pos: Vector2, is_touch: bool) -> Vector2:
	if not is_touch:
		return screen_pos
	return screen_pos + Vector2(0.0, WALL_TOUCH_Y_OFFSET_PX)

static func snap_touch_move_tile(
	hit_pt_local: Vector3,
	valid_moves: Array[Vector2i],
	tile_spacing: float
) -> Vector2i:
	if valid_moves.is_empty():
		return Vector2i(-1, -1)
	var best_tile := Vector2i(-1, -1)
	var best_dist := tile_spacing * TOUCH_MOVE_SNAP_FACTOR
	for m in valid_moves:
		var world_x := (float(m.x) - 4.0) * tile_spacing
		var world_z := (float(m.y) - 4.0) * tile_spacing
		var d := Vector2(hit_pt_local.x - world_x, hit_pt_local.z - world_z).length()
		if d < best_dist:
			best_dist = d
			best_tile = m
	return best_tile
