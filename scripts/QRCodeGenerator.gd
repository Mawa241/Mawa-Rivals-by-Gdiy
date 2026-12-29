extends RefCounted
class_name QRCodeGenerator

# ==============================================================================
# MAWA RIVALS — REAL SCANNABLE ISO/IEC 18004 QR CODE ENCODER & DECODER
# Pure GDScript • Versions 1..6 (21x21..41x41) • Byte Mode • ECC Level M
# GF(256) Reed-Solomon • All 8 ISO Mask Patterns + Penalty Scoring • BCH(15,5)
# Guaranteed readable by iOS Camera, Android Lens, and standard QR scanners!
# ==============================================================================

# Version specs for Error Correction Level M (ISO/IEC 18004 Table 9):
# version -> {size, total_cw, ec_per_block, g1_blocks, g1_data_cw, g2_blocks, g2_data_cw, align}
const VERSION_SPECS: Dictionary = {
	1: {"size": 21, "data_cw": 16, "ec_per_block": 10, "g1_b": 1, "g1_d": 16, "g2_b": 0, "g2_d": 0, "align": []},
	2: {"size": 25, "data_cw": 28, "ec_per_block": 16, "g1_b": 1, "g1_d": 28, "g2_b": 0, "g2_d": 0, "align": [6, 18]},
	3: {"size": 29, "data_cw": 44, "ec_per_block": 26, "g1_b": 1, "g1_d": 44, "g2_b": 0, "g2_d": 0, "align": [6, 22]},
	4: {"size": 33, "data_cw": 64, "ec_per_block": 18, "g1_b": 2, "g1_d": 32, "g2_b": 0, "g2_d": 0, "align": [6, 26]},
	5: {"size": 37, "data_cw": 86, "ec_per_block": 24, "g1_b": 2, "g1_d": 43, "g2_b": 0, "g2_d": 0, "align": [6, 30]},
	6: {"size": 41, "data_cw": 108, "ec_per_block": 16, "g1_b": 4, "g1_d": 27, "g2_b": 0, "g2_d": 0, "align": [6, 34]},
}

# Precomputed ISO/IEC 18004 15-bit Format Information strings for ECC Level M (00) + Masks 0..7
# (BCH(15,5) XOR 0x5412 — verified against ISO/IEC 18004 Annex C Table C.1!)
const FORMAT_BITS_M: Array[int] = [
	0x5412, # Mask 0 (data 00000)
	0x5125, # Mask 1 (data 00001)
	0x5E7C, # Mask 2 (data 00010)
	0x5B4B, # Mask 3 (data 00011)
	0x45F9, # Mask 4 (data 00100)
	0x40CE, # Mask 5 (data 00101)
	0x4F97, # Mask 6 (data 00110)
	0x4AA0, # Mask 7 (data 00111)
]

static var _gf_exp: PackedInt32Array = PackedInt32Array()
static var _gf_log: PackedInt32Array = PackedInt32Array()

static func _ensure_gf_tables() -> void:
	if _gf_exp.size() == 512:
		return
	_gf_exp.resize(512)
	_gf_log.resize(256)
	var x: int = 1
	for i in range(255):
		_gf_exp[i] = x
		_gf_log[x] = i
		x <<= 1
		if (x & 0x100) != 0:
			x ^= 0x11D
	for i in range(255, 512):
		_gf_exp[i] = _gf_exp[i - 255]
	_gf_log[0] = 0

static func _gf_mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _gf_exp[_gf_log[a] + _gf_log[b]]

static func _rs_generator_poly(degree: int) -> PackedInt32Array:
	_ensure_gf_tables()
	var poly := PackedInt32Array([1])
	for i in range(degree):
		var root: int = _gf_exp[i]
		var next_poly := PackedInt32Array()
		next_poly.resize(poly.size() + 1)
		next_poly.fill(0)
		for j in range(poly.size()):
			next_poly[j] ^= poly[j]
			next_poly[j + 1] ^= _gf_mul(poly[j], root)
		poly = next_poly
	return poly

static func _rs_compute_ec(data: PackedByteArray, ec_count: int) -> PackedByteArray:
	var gen := _rs_generator_poly(ec_count)
	var rem := PackedInt32Array()
	rem.resize(ec_count)
	rem.fill(0)
	for b in data:
		var factor: int = int(b) ^ rem[0]
		for j in range(ec_count - 1):
			rem[j] = rem[j + 1]
		rem[ec_count - 1] = 0
		if factor != 0:
			for j in range(ec_count):
				rem[j] ^= _gf_mul(gen[j + 1], factor)
	var out := PackedByteArray()
	out.resize(ec_count)
	for j in range(ec_count):
		out[j] = rem[j] & 0xFF
	return out

static func _choose_version(byte_len: int) -> int:
	# Overhead in Byte mode (V1..V6): 4 bits mode + 8 bits length = 12 bits -> needs ceil((12 + 8*len)/8) = len + 2 bytes (or len + 1.5 -> len + 2)
	for v in range(1, 7):
		var cap: int = int(VERSION_SPECS[v]["data_cw"])
		if byte_len + 2 <= cap:
			return v
	return 6

static func _append_bits(bits: Array[int], val: int, bit_count: int) -> void:
	for i in range(bit_count - 1, -1, -1):
		bits.append((val >> i) & 1)

static func _build_codewords(payload: String, version: int) -> PackedByteArray:
	var spec: Dictionary = VERSION_SPECS[version]
	var data_cw_cap: int = int(spec["data_cw"])
	var raw := payload.to_utf8_buffer()
	var max_bytes := data_cw_cap - 2
	if raw.size() > max_bytes:
		raw = raw.slice(0, max_bytes)

	var bits: Array[int] = []
	# Mode indicator: Byte mode = 0100
	_append_bits(bits, 0b0100, 4)
	# Character count indicator: 8 bits for Versions 1..9
	_append_bits(bits, raw.size(), 8)
	for b in raw:
		_append_bits(bits, int(b), 8)
	# Terminator (up to 4 zero bits)
	var cap_bits := data_cw_cap * 8
	var term := mini(4, cap_bits - bits.size())
	for _i in range(term):
		bits.append(0)
	# Pad to byte boundary
	while (bits.size() % 8) != 0:
		bits.append(0)

	var data_cw := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var byte_val: int = 0
		for j in range(8):
			byte_val = (byte_val << 1) | bits[i + j]
		data_cw.append(byte_val)

	# Alternating pad bytes 0xEC, 0x11
	var pad_toggle := false
	while data_cw.size() < data_cw_cap:
		data_cw.append(0x11 if pad_toggle else 0xEC)
		pad_toggle = not pad_toggle

	# Split into blocks and compute Reed-Solomon EC codewords
	var ec_len: int = int(spec["ec_per_block"])
	var g1_b: int = int(spec["g1_b"])
	var g1_d: int = int(spec["g1_d"])
	var g2_b: int = int(spec["g2_b"])
	var g2_d: int = int(spec["g2_d"])

	var data_blocks: Array[PackedByteArray] = []
	var ec_blocks: Array[PackedByteArray] = []
	var offset := 0
	for _b in range(g1_b):
		var blk := data_cw.slice(offset, offset + g1_d)
		offset += g1_d
		data_blocks.append(blk)
		ec_blocks.append(_rs_compute_ec(blk, ec_len))
	for _b in range(g2_b):
		var blk := data_cw.slice(offset, offset + g2_d)
		offset += g2_d
		data_blocks.append(blk)
		ec_blocks.append(_rs_compute_ec(blk, ec_len))

	# Interleave data codewords, then interleave EC codewords
	var final_cw := PackedByteArray()
	var max_d := maxi(g1_d, g2_d)
	for i in range(max_d):
		for blk in data_blocks:
			if i < blk.size():
				final_cw.append(blk[i])
	for i in range(ec_len):
		for eblk in ec_blocks:
			if i < eblk.size():
				final_cw.append(eblk[i])
	return final_cw

static func _set_func_module(matrix: Array, is_func: Array, x: int, y: int, dark: bool) -> void:
	var sz: int = matrix.size()
	if x < 0 or y < 0 or x >= sz or y >= sz:
		return
	matrix[y][x] = 1 if dark else 0
	is_func[y][x] = true

static func _draw_finder(matrix: Array, is_func: Array, cx: int, cy: int) -> void:
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var dist := maxi(absi(dx), absi(dy))
			var dark := (dist != 2 and dist != 4)
			_set_func_module(matrix, is_func, cx + dx, cy + dy, dark)

static func _draw_alignment(matrix: Array, is_func: Array, cx: int, cy: int) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var dist := maxi(absi(dx), absi(dy))
			_set_func_module(matrix, is_func, cx + dx, cy + dy, dist != 1)

static func _draw_format_bits(matrix: Array, is_func: Array, mask: int) -> void:
	var sz: int = matrix.size()
	var bits: int = FORMAT_BITS_M[mask & 7]
	# First copy around top-left finder
	for i in range(6):
		_set_func_module(matrix, is_func, 8, i, ((bits >> i) & 1) != 0)
	_set_func_module(matrix, is_func, 8, 7, ((bits >> 6) & 1) != 0)
	_set_func_module(matrix, is_func, 8, 8, ((bits >> 7) & 1) != 0)
	_set_func_module(matrix, is_func, 7, 8, ((bits >> 8) & 1) != 0)
	for i in range(9, 15):
		_set_func_module(matrix, is_func, 14 - i, 8, ((bits >> i) & 1) != 0)
	# Second copy around top-right and bottom-left finders
	for i in range(8):
		_set_func_module(matrix, is_func, sz - 1 - i, 8, ((bits >> i) & 1) != 0)
	for i in range(8, 15):
		_set_func_module(matrix, is_func, 8, sz - 15 + i, ((bits >> i) & 1) != 0)
	# Mandatory Dark Module
	_set_func_module(matrix, is_func, 8, sz - 8, true)

static func _mask_bit(mask: int, x: int, y: int) -> bool:
	match mask:
		0: return ((x + y) % 2) == 0
		1: return (y % 2) == 0
		2: return (x % 3) == 0
		3: return ((x + y) % 3) == 0
		4: return (((y / 2) + (x / 3)) % 2) == 0
		5: return (((x * y) % 2) + ((x * y) % 3)) == 0
		6: return ((((x * y) % 2) + ((x * y) % 3)) % 2) == 0
		7: return ((((x + y) % 2) + ((x * y) % 3)) % 2) == 0
	return false

static func _compute_penalty(matrix: Array) -> int:
	var sz: int = matrix.size()
	var penalty := 0
	# Rule 1: 5+ same-color modules in a row/col
	for y in range(sz):
		var run_c: int = matrix[y][0]
		var run_len := 1
		for x in range(1, sz):
			if matrix[y][x] == run_c:
				run_len += 1
				if run_len == 5:
					penalty += 3
				elif run_len > 5:
					penalty += 1
			else:
				run_c = matrix[y][x]
				run_len = 1
	for x in range(sz):
		var run_c: int = matrix[0][x]
		var run_len := 1
		for y in range(1, sz):
			if matrix[y][x] == run_c:
				run_len += 1
				if run_len == 5:
					penalty += 3
				elif run_len > 5:
					penalty += 1
			else:
				run_c = matrix[y][x]
				run_len = 1
	# Rule 2: 2x2 same-color blocks
	for y in range(sz - 1):
		for x in range(sz - 1):
			var c: int = matrix[y][x]
			if c == matrix[y][x + 1] and c == matrix[y + 1][x] and c == matrix[y + 1][x + 1]:
				penalty += 3
	# Rule 3: Finder-like 1:1:3:1:1 patterns (10111010000 or 00001011101)
	for y in range(sz):
		for x in range(sz - 10):
			var p1: bool = (int(matrix[y][x]) == 1 and int(matrix[y][x + 1]) == 0 and int(matrix[y][x + 2]) == 1 and int(matrix[y][x + 3]) == 1 and int(matrix[y][x + 4]) == 1 and int(matrix[y][x + 5]) == 0 and int(matrix[y][x + 6]) == 1 and int(matrix[y][x + 7]) == 0 and int(matrix[y][x + 8]) == 0 and int(matrix[y][x + 9]) == 0 and int(matrix[y][x + 10]) == 0)
			var p2: bool = (int(matrix[y][x]) == 0 and int(matrix[y][x + 1]) == 0 and int(matrix[y][x + 2]) == 0 and int(matrix[y][x + 3]) == 0 and int(matrix[y][x + 4]) == 1 and int(matrix[y][x + 5]) == 0 and int(matrix[y][x + 6]) == 1 and int(matrix[y][x + 7]) == 1 and int(matrix[y][x + 8]) == 1 and int(matrix[y][x + 9]) == 0 and int(matrix[y][x + 10]) == 1)
			if p1 or p2:
				penalty += 40
	for x in range(sz):
		for y in range(sz - 10):
			var p1: bool = (int(matrix[y][x]) == 1 and int(matrix[y + 1][x]) == 0 and int(matrix[y + 2][x]) == 1 and int(matrix[y + 3][x]) == 1 and int(matrix[y + 4][x]) == 1 and int(matrix[y + 5][x]) == 0 and int(matrix[y + 6][x]) == 1 and int(matrix[y + 7][x]) == 0 and int(matrix[y + 8][x]) == 0 and int(matrix[y + 9][x]) == 0 and int(matrix[y + 10][x]) == 0)
			var p2: bool = (int(matrix[y][x]) == 0 and int(matrix[y + 1][x]) == 0 and int(matrix[y + 2][x]) == 0 and int(matrix[y + 3][x]) == 0 and int(matrix[y + 4][x]) == 1 and int(matrix[y + 5][x]) == 0 and int(matrix[y + 6][x]) == 1 and int(matrix[y + 7][x]) == 1 and int(matrix[y + 8][x]) == 1 and int(matrix[y + 9][x]) == 0 and int(matrix[y + 10][x]) == 1)
			if p1 or p2:
				penalty += 40
	# Rule 4: Dark/light ratio balance
	var dark_count := 0
	for y in range(sz):
		for x in range(sz):
			dark_count += matrix[y][x]
	var total := sz * sz
	var k := int(absf(float(dark_count) * 100.0 / float(total) - 50.0) / 5.0)
	penalty += k * 10
	return penalty

static func encode_matrix(payload: String) -> Dictionary:
	var text := payload.strip_edges()
	if text.is_empty():
		text = build_invite_uri("MAWA")
	var byte_len := text.to_utf8_buffer().size()
	var version := _choose_version(byte_len)
	var spec: Dictionary = VERSION_SPECS[version]
	var sz: int = int(spec["size"])
	var codewords := _build_codewords(text, version)

	var base_matrix: Array = []
	var is_func: Array = []
	for _y in range(sz):
		var row: Array[int] = []
		var frow: Array[bool] = []
		row.resize(sz)
		row.fill(0)
		frow.resize(sz)
		frow.fill(false)
		base_matrix.append(row)
		is_func.append(frow)

	# 1. Timing patterns
	for i in range(sz):
		_set_func_module(base_matrix, is_func, 6, i, (i % 2) == 0)
		_set_func_module(base_matrix, is_func, i, 6, (i % 2) == 0)

	# 2. Three 7x7 Finder patterns + separators
	_draw_finder(base_matrix, is_func, 3, 3)
	_draw_finder(base_matrix, is_func, sz - 4, 3)
	_draw_finder(base_matrix, is_func, 3, sz - 4)

	# 3. Alignment patterns (Versions 2..6)
	var align: Array = spec["align"]
	for i in range(align.size()):
		for j in range(align.size()):
			# Skip the 3 corners occupied by Finder patterns
			if (i == 0 and j == 0) or (i == 0 and j == align.size() - 1) or (i == align.size() - 1 and j == 0):
				continue
			_draw_alignment(base_matrix, is_func, int(align[i]), int(align[j]))

	# 4. Reserve Format Info area (mask 0 placeholder; overwritten per mask)
	_draw_format_bits(base_matrix, is_func, 0)

	# 5. Zig-zag bit placement
	var bit_idx := 0
	var total_bits := codewords.size() * 8
	var right := sz - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in range(sz):
			var upward := (((right + 1) & 2) == 0)
			var y := (sz - 1 - vert) if upward else vert
			for j in range(2):
				var x := right - j
				if not is_func[y][x]:
					var bit_val := 0
					if bit_idx < total_bits:
						bit_val = (int(codewords[bit_idx >> 3]) >> (7 - (bit_idx & 7))) & 1
					base_matrix[y][x] = bit_val
					bit_idx += 1
		right -= 2

	# 6. Test all 8 ISO masks and pick lowest penalty
	var best_mask := 0
	var best_penalty := 999999999
	var best_matrix: Array = []

	for mask in range(8):
		var cand: Array = []
		for y in range(sz):
			var row_copy: Array[int] = []
			row_copy.resize(sz)
			for x in range(sz):
				var v: int = base_matrix[y][x]
				if not is_func[y][x] and _mask_bit(mask, x, y):
					v ^= 1
				row_copy[x] = v
			cand.append(row_copy)
		_draw_format_bits(cand, is_func, mask)
		var pen := _compute_penalty(cand)
		if pen < best_penalty:
			best_penalty = pen
			best_mask = mask
			best_matrix = cand

	return {
		"version": version,
		"size": sz,
		"mask": best_mask,
		"matrix": best_matrix,
		"payload": text,
	}

static func make_qr_image(
	payload: String,
	target_px: int = 240,
	quiet_zone: int = 4,
	dark_col: Color = Color(0.05, 0.03, 0.14, 1.0),
	light_col: Color = Color(1.0, 1.0, 1.0, 1.0)
) -> Image:
	var enc := encode_matrix(payload)
	var sz: int = int(enc["size"])
	var matrix: Array = enc["matrix"]
	var total_modules := sz + quiet_zone * 2
	var scale := maxi(2, int(floorf(float(target_px) / float(total_modules))))
	var img_px := total_modules * scale

	var img := Image.create(img_px, img_px, false, Image.FORMAT_RGB8)
	img.fill(light_col)
	for y in range(sz):
		var row: Array = matrix[y]
		for x in range(sz):
			if int(row[x]) == 1:
				var px0 := (x + quiet_zone) * scale
				var py0 := (y + quiet_zone) * scale
				for dy in range(scale):
					for dx in range(scale):
						img.set_pixel(px0 + dx, py0 + dy, dark_col)
	return img

static func make_qr_texture(
	payload: String,
	target_px: int = 240,
	quiet_zone: int = 4,
	dark_col: Color = Color(0.05, 0.03, 0.14, 1.0),
	light_col: Color = Color(1.0, 1.0, 1.0, 1.0)
) -> ImageTexture:
	var img := make_qr_image(payload, target_px, quiet_zone, dark_col, light_col)
	return ImageTexture.create_from_image(img)

# ==============================================================================
# PURE-GDSCRIPT QR IMAGE DECODER (FOR IMPORTING SHARED QR PNGs ON PC WINDOWS!)
# Supports clean unrotated QR images (Versions 1..6, ECC Level M, Byte mode).
# ==============================================================================

static func decode_qr_image(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"ok": false, "error": "Image QR vide ou invalide."}
	var w := img.get_width()
	var h := img.get_height()
	if w < 21 or h < 21:
		return {"ok": false, "error": "Image trop petite pour contenir un QR Code."}

	# 1. Compute luminance threshold & tight bounding box of dark modules
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if lum < 0.52:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	if max_x <= min_x or max_y <= min_y:
		return {"ok": false, "error": "Aucun motif QR détecté dans l'image."}

	var box_w := float(max_x - min_x + 1)
	var box_h := float(max_y - min_y + 1)
	if absf(box_w - box_h) / maxf(box_w, box_h) > 0.12:
		return {"ok": false, "error": "Le QR Code doit être recadré proprement (carré)."}

	# Try Versions 1..6 to find exact finder + timing + format match!
	for version in range(1, 7):
		var spec: Dictionary = VERSION_SPECS[version]
		var sz: int = int(spec["size"])
		var mod_w := box_w / float(sz)
		var mod_h := box_h / float(sz)
		if mod_w < 1.0 or mod_h < 1.0:
			continue
		var mat: Array = []
		for r in range(sz):
			var row: Array[int] = []
			row.resize(sz)
			var sy := clampi(int(roundf(float(min_y) + (float(r) + 0.5) * mod_h)), 0, h - 1)
			for c in range(sz):
				var sx := clampi(int(roundf(float(min_x) + (float(c) + 0.5) * mod_w)), 0, w - 1)
				var px := img.get_pixel(sx, sy)
				var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
				row[c] = 1 if lum < 0.52 else 0
			mat.append(row)

		var dec := _decode_matrix_version(mat, version)
		if bool(dec.get("ok", false)):
			return dec

	return {"ok": false, "error": "Impossible de lire ce QR Code (utilise un QR Mawa Rivals valide)."}

static func _decode_matrix_version(mat: Array, version: int) -> Dictionary:
	var spec: Dictionary = VERSION_SPECS[version]
	var sz: int = int(spec["size"])
	# Verify 3 finder corners (center dark, ring 1 light, ring 2 dark, border dark)
	for center in [Vector2i(3, 3), Vector2i(sz - 4, 3), Vector2i(3, sz - 4)]:
		var cx: int = center.x
		var cy: int = center.y
		if int(mat[cy][cx]) != 1:
			return {"ok": false}
		if int(mat[cy - 2][cx - 2]) != 0 or int(mat[cy + 2][cx + 2]) != 0:
			return {"ok": false}
		if int(mat[cy - 3][cx - 3]) != 1 or int(mat[cy + 3][cx + 3]) != 1:
			return {"ok": false}

	# Read format bits from top-left strip
	var fmt_val: int = 0
	for i in range(6):
		fmt_val |= (int(mat[i][8]) << i)
	fmt_val |= (int(mat[7][8]) << 6)
	fmt_val |= (int(mat[8][8]) << 7)
	fmt_val |= (int(mat[8][7]) << 8)
	for i in range(9, 15):
		fmt_val |= (int(mat[8][14 - i]) << i)

	var matched_mask := -1
	for m in range(8):
		if FORMAT_BITS_M[m] == fmt_val:
			matched_mask = m
			break
	if matched_mask < 0:
		return {"ok": false}

	# Build function mask map for this version
	var dummy_mat: Array = []
	var is_func: Array = []
	for _y in range(sz):
		var dr: Array[int] = []
		var fr: Array[bool] = []
		dr.resize(sz); dr.fill(0)
		fr.resize(sz); fr.fill(false)
		dummy_mat.append(dr)
		is_func.append(fr)
	for i in range(sz):
		_set_func_module(dummy_mat, is_func, 6, i, true)
		_set_func_module(dummy_mat, is_func, i, 6, true)
	_draw_finder(dummy_mat, is_func, 3, 3)
	_draw_finder(dummy_mat, is_func, sz - 4, 3)
	_draw_finder(dummy_mat, is_func, 3, sz - 4)
	var align: Array = spec["align"]
	for i in range(align.size()):
		for j in range(align.size()):
			if (i == 0 and j == 0) or (i == 0 and j == align.size() - 1) or (i == align.size() - 1 and j == 0):
				continue
			_draw_alignment(dummy_mat, is_func, int(align[i]), int(align[j]))
	_draw_format_bits(dummy_mat, is_func, matched_mask)

	# Extract unmasked bit stream in zig-zag order
	var bits: Array[int] = []
	var right := sz - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in range(sz):
			var upward := (((right + 1) & 2) == 0)
			var y := (sz - 1 - vert) if upward else vert
			for j in range(2):
				var x := right - j
				if not is_func[y][x]:
					var bv: int = int(mat[y][x])
					if _mask_bit(matched_mask, x, y):
						bv ^= 1
					bits.append(bv)
		right -= 2

	var total_cw: int = int(spec["data_cw"]) + (int(spec["g1_b"]) + int(spec["g2_b"])) * int(spec["ec_per_block"])
	if bits.size() < total_cw * 8:
		return {"ok": false}
	var all_cw := PackedByteArray()
	all_cw.resize(total_cw)
	for i in range(total_cw):
		var b := 0
		for j in range(8):
			b = (b << 1) | bits[i * 8 + j]
		all_cw[i] = b

	# De-interleave data blocks and verify Reed-Solomon EC codewords!
	var g1_b: int = int(spec["g1_b"])
	var g1_d: int = int(spec["g1_d"])
	var ec_len: int = int(spec["ec_per_block"])
	var blocks: Array[PackedByteArray] = []
	for _b in range(g1_b):
		blocks.append(PackedByteArray())
	var idx := 0
	for _i in range(g1_d):
		for b in range(g1_b):
			blocks[b].append(all_cw[idx])
			idx += 1
	for b in range(g1_b):
		var expected_ec := _rs_compute_ec(blocks[b], ec_len)
		for i in range(ec_len):
			var actual_byte: int = int(all_cw[int(spec["data_cw"]) + i * g1_b + b])
			if actual_byte != int(expected_ec[i]):
				return {"ok": false}

	# Concatenate data bytes and parse Byte mode payload
	var data_bits: Array[int] = []
	for blk in blocks:
		for byte_v in blk:
			for j in range(7, -1, -1):
				data_bits.append((int(byte_v) >> j) & 1)

	if data_bits.size() < 12:
		return {"ok": false}
	var mode := (data_bits[0] << 3) | (data_bits[1] << 2) | (data_bits[2] << 1) | data_bits[3]
	if mode != 0b0100:
		return {"ok": false}
	var char_count := 0
	for i in range(4, 12):
		char_count = (char_count << 1) | data_bits[i]
	if 12 + char_count * 8 > data_bits.size():
		return {"ok": false}
	var out_bytes := PackedByteArray()
	out_bytes.resize(char_count)
	for i in range(char_count):
		var bv := 0
		for j in range(8):
			bv = (bv << 1) | data_bits[12 + i * 8 + j]
		out_bytes[i] = bv
	return {"ok": true, "payload": out_bytes.get_string_from_utf8(), "version": version, "mask": matched_mask}

# ==============================================================================
# UNIVERSAL HTTPS WEB/PWA INVITE URL & ROOM CODE PARSER
# Always generates browser-native `https://.../?room=CODE` links (NEVER custom
# `mawarivals://` schemes that browsers block with ERR_UNKNOWN_URL_SCHEME!).
# Compatible with iOS Safari, Android Chrome, Desktop browsers, PWA & App Links.
# ==============================================================================

const DEFAULT_PUBLIC_WEB_URL: String = "https://mawa241.github.io/Mawa-Rivals-by-Gdiy/"
static var _cached_public_web_url: String = ""

static func _normalize_web_base_url(raw: String) -> String:
	var u := raw.strip_edges()
	if u.is_empty():
		return ""
	var low := u.to_lower()
	if not low.begins_with("https://") and not low.begins_with("http://localhost") and not low.begins_with("http://127.0.0.1"):
		return ""
	var q_pos := u.find("?")
	if q_pos >= 0:
		u = u.left(q_pos)
	var h_pos := u.find("#")
	if h_pos >= 0:
		u = u.left(h_pos)
	if u.ends_with("/index.html"):
		u = u.left(u.length() - 10)
	if not u.ends_with("/"):
		u += "/"
	return u

static func get_public_web_base_url() -> String:
	# 1. On Web / PWA, always use the live browser URL so links match the exact deployed host!
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var win: Variant = JavaScriptBridge.get_interface("window")
		if win != null and win.location != null:
			var live_u := _normalize_web_base_url(str(win.location.origin) + str(win.location.pathname))
			if not live_u.is_empty():
				return live_u
	if not _cached_public_web_url.is_empty():
		return _cached_public_web_url
	# 2. Optional admin/build override in config/supabase_config.json ("web_url") or OS env MAWA_WEB_URL
	if FileAccess.file_exists("res://config/supabase_config.json"):
		var f := FileAccess.open("res://config/supabase_config.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var cfg_u := _normalize_web_base_url(str((parsed as Dictionary).get("web_url", "")))
				if not cfg_u.is_empty():
					_cached_public_web_url = cfg_u
					return _cached_public_web_url
	var env_u := _normalize_web_base_url(OS.get_environment("MAWA_WEB_URL"))
	if not env_u.is_empty():
		_cached_public_web_url = env_u
		return _cached_public_web_url
	_cached_public_web_url = DEFAULT_PUBLIC_WEB_URL
	return _cached_public_web_url

static func build_invite_uri(room_code: String, lan_host: String = "", lan_port: int = 0) -> String:
	var clean_code := room_code.strip_edges().to_upper()
	var base := get_public_web_base_url()
	if not lan_host.is_empty() and lan_port > 0:
		return "%s?room=%s&lan=%s:%d" % [base, clean_code, lan_host, lan_port]
	return "%s?room=%s" % [base, clean_code]

static func build_share_message(room_code: String, host_pseudo: String, mode_label: String, invite_uri: String) -> String:
	var clean_code := room_code.strip_edges().to_upper()
	return "Rejoins ma partie MAWA RIVALS ! (%s - Hôte: %s)\nCode du salon : %s\nJouer directement : %s" % [
		mode_label, host_pseudo, clean_code, invite_uri
	]

static func _extract_token_until_whitespace(txt: String, start_idx: int) -> String:
	var n := txt.length()
	var end_idx := n
	for i in range(start_idx, n):
		var ch := txt.unicode_at(i)
		if ch == 32 or ch == 10 or ch == 13 or ch == 9 or ch == 34 or ch == 39 or ch == 60 or ch == 62:
			end_idx = i
			break
	return txt.substr(start_idx, end_idx - start_idx).strip_edges().trim_suffix(".").trim_suffix(",").trim_suffix(")")

static func _clean_room_code(raw: String) -> String:
	var out := ""
	var up := raw.strip_edges().to_upper()
	for i in range(up.length()):
		var c := up.unicode_at(i)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90):
			out += up[i]
		else:
			break
	return out

static func parse_invite_payload(raw_input: String) -> Dictionary:
	var txt := raw_input.strip_edges()
	if txt.is_empty():
		return {"ok": false, "error": "Entre un code de salon ou colle un lien d'invitation."}

	# 1. Extract universal HTTPS/HTTP URL (or legacy deep-link) if pasted alone or inside a message!
	var uri_idx := txt.find("https://")
	if uri_idx < 0:
		uri_idx = txt.find("http://")
	if uri_idx < 0:
		uri_idx = txt.find("mawarivals://")
	if uri_idx >= 0:
		var uri_str := _extract_token_until_whitespace(txt, uri_idx)
		var q_idx := uri_str.find("?")
		if q_idx < 0:
			q_idx = uri_str.find("#")
		if q_idx >= 0:
			var query := uri_str.substr(q_idx + 1)
			var params: Dictionary = {}
			for pair in query.split("&"):
				var kv := pair.split("=", true, 1)
				if kv.size() == 2:
					params[kv[0].to_lower()] = kv[1].strip_edges()
			var code := _clean_room_code(str(params.get("code", params.get("room", params.get("join", "")))))
			var lan_val := str(params.get("lan", "")).strip_edges()
			if code.length() >= 4:
				if not lan_val.is_empty():
					var lan_parts := _split_host_port(lan_val)
					if bool(lan_parts["ok"]):
						return {
							"ok": true,
							"mode": "lan",
							"code": code,
							"lan_host": lan_parts["host"],
							"lan_port": lan_parts["port"],
						}
				return {"ok": true, "mode": "supabase", "code": code, "lan_host": "", "lan_port": 0}

	# 2. Compact LAN syntax: CODE@IP:PORT or IP:PORT (even inside a pasted line)
	if "@" in txt:
		var at_idx := txt.find("@")
		var left_tok := txt.substr(0, at_idx).strip_edges().split(" ")[-1].split("\n")[-1]
		var right_tok := _extract_token_until_whitespace(txt, at_idx + 1)
		var code := _clean_room_code(left_tok)
		var hp := _split_host_port(right_tok)
		if code.length() >= 4 and bool(hp["ok"]):
			return {
				"ok": true,
				"mode": "lan",
				"code": code,
				"lan_host": hp["host"],
				"lan_port": hp["port"],
			}

	# 3. Direct IP:PORT without code
	if ":" in txt and "." in txt and not ("\n" in txt):
		var hp := _split_host_port(txt)
		if bool(hp["ok"]):
			return {
				"ok": true,
				"mode": "lan",
				"code": "LAN",
				"lan_host": hp["host"],
				"lan_port": hp["port"],
			}

	# 4. Plain alphanumeric 4..8 char room code (or extracted after "Code :")
	var re := RegEx.new()
	re.compile("\\b([A-Za-z0-9]{4,8})\\b")
	var clean_upper := txt.to_upper()
	if clean_upper.length() >= 4 and clean_upper.length() <= 8 and _is_alnum(clean_upper):
		return {"ok": true, "mode": "supabase", "code": clean_upper, "lan_host": "", "lan_port": 0}
	var code_marker := clean_upper.find("CODE")
	if code_marker >= 0:
		var sub := clean_upper.substr(code_marker + 4)
		# Skip French filler words like "DU SALON"
		var colon := sub.find(":")
		if colon >= 0:
			sub = sub.substr(colon + 1)
		var m := re.search(sub)
		if m != null:
			var cand := m.get_string(1)
			if cand != "DU" and cand != "SALON":
				return {"ok": true, "mode": "supabase", "code": cand, "lan_host": "", "lan_port": 0}

	return {"ok": false, "error": "Format invalide. Entre un code (ex: K7MA), un lien https://.../?room=K7MA ou CODE@IP:PORT."}

static func _split_host_port(raw: String) -> Dictionary:
	var s := raw.strip_edges()
	var idx := s.rfind(":")
	if idx <= 0:
		return {"ok": false}
	var host := s.substr(0, idx).strip_edges()
	var port_str := s.substr(idx + 1).strip_edges()
	if not port_str.is_valid_int():
		return {"ok": false}
	var port := int(port_str)
	if host.is_empty() or port < 1024 or port > 65535:
		return {"ok": false}
	return {"ok": true, "host": host, "port": port}

static func _is_alnum(s: String) -> bool:
	for i in range(s.length()):
		var c := s.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		if not ok:
			return false
	return true
