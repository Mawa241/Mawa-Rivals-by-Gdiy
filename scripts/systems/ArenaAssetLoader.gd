extends RefCounted
class_name ArenaAssetLoader

# ==============================================================================
# MAWA RIVALS — SMART THREADED ARENA PRELOADER & BOUNDED VRAM LRU CACHE
# - Preloads Day & Night 16:9 arena vistas off the main thread via
#   ResourceLoader.load_threaded_request() to eliminate UI hitches.
# - Maintains a strict LRU cap (max 6 textures = 3 Day+Night worlds) so browsing
#   all 40 worlds on 3 GB smartphones or WebGL2 tabs never leaks or exhausts VRAM.
# ==============================================================================

const DEFAULT_MAX_LRU_TEXTURES: int = 6

static var _max_lru_textures: int = DEFAULT_MAX_LRU_TEXTURES
static var _lru_order: Array[String] = []
static var _lru_cache: Dictionary = {} # path -> Texture2D
static var _pending_threads: Dictionary = {} # path -> bool

static func set_max_cached_textures(cap: int) -> void:
	_max_lru_textures = clampi(cap, 2, 16)
	while _lru_order.size() > _max_lru_textures:
		var oldest := str(_lru_order.pop_front())
		_lru_cache.erase(oldest)

static func get_max_cached_textures() -> int:
	return _max_lru_textures

static func get_cached_count() -> int:
	return _lru_cache.size()

static func preload_arena_by_id(arena_id: String) -> void:
	var arena := ArenaCatalog.get_arena(arena_id)
	preload_arena_dict(arena)

static func preload_arena_dict(arena: Dictionary) -> void:
	if arena.is_empty():
		return
	var bp := str(arena.get("backdrop_path", ""))
	if not bp.is_empty():
		request_async(bp)
	var nbp := str(arena.get("night_backdrop_path", bp.replace(".jpg", "_night.jpg")))
	if not nbp.is_empty():
		request_async(nbp)

static func request_async(path: String) -> void:
	if path.is_empty() or _lru_cache.has(path) or _pending_threads.has(path):
		return
	if not ResourceLoader.exists(path):
		return
	var err := ResourceLoader.load_threaded_request(path, "Texture2D", false, ResourceLoader.CACHE_MODE_REUSE)
	if err == OK:
		_pending_threads[path] = true

static func get_or_load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _lru_cache.has(path):
		_touch_lru(path)
		return _lru_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null

	var tex: Texture2D = null
	if _pending_threads.has(path):
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var res := ResourceLoader.load_threaded_get(path)
			tex = res as Texture2D
		_pending_threads.erase(path)

	if tex == null:
		tex = load(path) as Texture2D

	if tex != null:
		_insert_lru(path, tex)
	return tex

static func poll_pending_into_cache() -> void:
	if _pending_threads.is_empty():
		return
	var finished: Array[String] = []
	for p_v in _pending_threads.keys():
		var p := str(p_v)
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			if res is Texture2D:
				_insert_lru(p, res as Texture2D)
			finished.append(p)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			finished.append(p)
	for f in finished:
		_pending_threads.erase(f)

static func evict_except(keep_paths: Array[String]) -> void:
	var to_remove: Array[String] = []
	for k_v in _lru_order:
		var k := str(k_v)
		if not keep_paths.has(k):
			to_remove.append(k)
	for r in to_remove:
		_lru_order.erase(r)
		_lru_cache.erase(r)

static func clear_all() -> void:
	_lru_order.clear()
	_lru_cache.clear()
	_pending_threads.clear()

static func _touch_lru(path: String) -> void:
	_lru_order.erase(path)
	_lru_order.append(path)

static func _insert_lru(path: String, tex: Texture2D) -> void:
	_lru_cache[path] = tex
	_touch_lru(path)
	while _lru_order.size() > _max_lru_textures:
		var oldest := str(_lru_order.pop_front())
		_lru_cache.erase(oldest)
