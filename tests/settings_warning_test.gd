extends SceneTree

const PRECISE_IGNORED := "Precise search is ignored below Ultra."
const PYRAMID_UNUSED := "Coverage pyramid is baked but unused while precise search is on."
const PARALLAX_IGNORED := "Parallax refine only applies below High."
const DEPTH_OFF := "Depth writing is off: the card does not cast or self-shadow."
const CROWDED := "Atlas is crowded at "

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


# --- Warning text in the bake estimate ---
func _run() -> void:
	var base := OctaBakeSettings.new()
	var plain := base.describe(1)
	var unchanged := "1 object(s) -> 2040x2040 atlas, 170 px per view, ~48 MB of video memory (+5 MB if something glows)"
	_check(plain == unchanged, "default settings describe() is unchanged")
	for warning in [PRECISE_IGNORED, PYRAMID_UNUSED, PARALLAX_IGNORED, DEPTH_OFF, CROWDED]:
		_check(not plain.contains(warning), "default settings do not warn: " + warning)

	var precise := OctaBakeSettings.new()
	precise.precise_search = true
	_check(precise.quality == OctaAtlas.Quality.HIGH and precise.describe(1).contains(PRECISE_IGNORED), "precise search below Ultra warns that it is ignored")
	precise.quality = OctaAtlas.Quality.ULTRA
	_check(not precise.describe(1).contains(PRECISE_IGNORED), "precise search at Ultra does not warn")

	var pyramid := OctaBakeSettings.new()
	pyramid.quality = OctaAtlas.Quality.ULTRA
	pyramid.precise_search = true
	_check(not pyramid.describe(1).contains(PYRAMID_UNUSED), "precise search alone does not warn about the pyramid")
	pyramid.coverage_pyramid = true
	_check(pyramid.describe(1).contains(PYRAMID_UNUSED), "coverage pyramid with precise search warns that the pyramid is unused")

	var parallax := OctaBakeSettings.new()
	parallax.quality = OctaAtlas.Quality.MEDIUM
	parallax.parallax_refine = true
	_check(not parallax.describe(1).contains(PARALLAX_IGNORED), "parallax refine at Medium does not warn")
	parallax.quality = OctaAtlas.Quality.HIGH
	_check(parallax.describe(1).contains(PARALLAX_IGNORED), "parallax refine at High warns that it only applies below High")

	var flat := OctaBakeSettings.new()
	flat.write_depth = false
	_check(flat.describe(1).contains(DEPTH_OFF), "write depth off warns that the card cannot cast or self-shadow")

	var crowded := OctaBakeSettings.new()
	crowded.max_atlas_size = 512
	crowded.grid_size = 32
	var crowded_text := crowded.describe(1)
	_check(crowded_text.contains(CROWDED + "16 px per view"), "a crowded atlas warns about pixels per view")
	_check(crowded_text.contains("max_atlas_size") and crowded_text.contains("fewer objects"), "the crowded warning names the fix")

	var roomy := OctaBakeSettings.new()
	_check(not roomy.describe(1).contains(CROWDED), "the default atlas is not reported as crowded")

	print("RESULT %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails else 0)
