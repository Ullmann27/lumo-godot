extends RefCounted
## Loader-thread prefetch for production karts. Kept outside
## kart_production_vehicle.gd: that script is hash-bound as a generator source
## of the prepared feedback resources and must keep its exact bytes.

const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
static var _pending: Dictionary = {}


## Every production GLB scene that PRODUCTION.build(id) reads, in load order;
## only existing files. The Meshy family is read only when its close shell exists.
static func scene_paths_for(id: String) -> Array[String]:
	var paths: Array[String] = []
	if not PRODUCTION.supports(id):
		return paths
	var body: String = PRODUCTION.body_of(id)
	for level in range(3):
		paths.append(PRODUCTION.MODEL_DIRECTORY + "aurora_" + body + ("" if level == 0 else "_lod%d" % level) + ".glb")
	paths.append(PRODUCTION.SHELL_DIRECTORY + id + ".glb")
	if ResourceLoader.exists(PRODUCTION.MESHY_SHELL_DIRECTORY + id + ".glb"):
		paths.append(PRODUCTION.MESHY_SHELL_DIRECTORY + id + ".glb")
		paths.append(PRODUCTION.MESHY_LOD_DIRECTORY + id + "_lod1.glb")
		paths.append(PRODUCTION.MESHY_LOD_DIRECTORY + id + "_lod2.glb")
	var existing: Array[String] = []
	for path in paths:
		if ResourceLoader.exists(path):
			existing.append(path)
	return existing


## Starts loader-thread requests for karts that will be built soon, e.g. the
## rivals while the course is still being built. Returns the number of new
## requests; already cached or pending scenes are skipped.
static func prefetch(ids: Array) -> int:
	var started: int = 0
	for id in ids:
		for path: String in scene_paths_for(str(id)):
			if PRODUCTION._scenes.has(path) or _pending.has(path) or ResourceLoader.has_cached(path):
				continue
			if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
				_pending[path] = true
				started += 1
	return started


## Hands every requested scene to the production kart cache. Call right before
## the karts are built; blocks only for files the loader thread has not
## finished yet. A failed request is left to the normal synchronous load.
static func finish() -> int:
	var taken: int = 0
	for path: String in _pending.keys():
		var loaded := ResourceLoader.load_threaded_get(path) as PackedScene
		if loaded != null and not PRODUCTION._scenes.has(path):
			PRODUCTION._scenes[path] = loaded
			taken += 1
	_pending.clear()
	return taken
