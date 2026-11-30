extends SceneTree
var failures: Array[String] = []
var checks := 0
func _initialize() -> void:
 if not ProjectSettings.load_resource_pack("/run/lumo-intro-probe2-20261130/overlay.zip", true):
  quit(1)
  return
 call_deferred("_run")
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures.append(message)
  push_error("[KartIntroSource] " + message)
func _run() -> void:
 print("[OverlayDebug] sequence_exists=",FileAccess.file_exists("res://scripts/games/kart_intro_sequence.gd"), " bytes=", FileAccess.get_file_as_string("res://scripts/games/kart_intro_sequence.gd").length())
 var cache_probe: Script = load("res://scripts/games/kart_intro_sequence.gd")
 check(cache_probe != null and cache_probe.can_instantiate(), "Overlay sequence readable")
 var base := "/workspace/scratch/a419059a55eb/lumo-intro-staging-20261130/"
 for path in ["scripts/games/kart_intro_sequence.gd", "scripts/games/kart_intro.gd", "scripts/games/kart_island.gd", "scripts/games/kart_audio.gd", "scripts/app/app_boot.gd", "scripts/app/scene_router.gd", "tools/lumo_kart_art/film/action_storyboard.gd", "tools/lumo_kart_art/film/capture_action_section.gd", "tools/lumo_kart_art/film/scene_snapshot.gd", "tools/lumo_kart_art/film/export_action_snapshot.gd", "scripts/tests/kart_intro_sequence_regression.gd", "scripts/tests/kart_intro_regression.gd", "scripts/tests/kart_loading_regression.gd", "scripts/tests/kart_real_lumo_regression.gd"]:
  var script: Script = load(base + path)
  check(script != null and script.can_instantiate(), "Compile " + path)
 var script: Script = load(base + "scripts/games/kart_intro_sequence.gd")
 if script == null or not script.can_instantiate():
  quit(1)
  return
 var clock = script.new()
 check(clock.phase == &"black" and clock.opacity() == 1.0, "Starts completely black")
 check(not clock.can_skip() and not clock.begin_transition("skip"), "Cannot skip before action")
 clock.advance(100.0, 0.0, false)
 check(clock.phase == &"black", "Blocked frame cannot consume logo")
 clock.advance(0.2, 0.0, false)
 check(clock.phase == &"logo", "Original logo phase follows initial black")
 var before: float = clock.phase_time
 clock.advance(1.0, 0.0, true)
 check(clock.phase_time == before, "Focus pause freezes logo")
 for i in range(180):
  if clock.phase == &"logo": clock.advance(1.0 / 60.0, 0.0, false)
 check(clock.phase == &"pause", "Logo ends on black interval")
 for i in range(29): clock.advance(0.1, 0.0, false)
 check(clock.phase == &"pause", "Full three second black hold cannot end at2.9s")
 clock.advance(0.11, 0.0, false)
 check(clock.phase == &"action", "Action follows black hold")
 clock.advance(0.1, 5.99, false)
 check(not clock.can_skip() and not clock.begin_transition("skip"), "5.99 playback seconds cannot skip")
 clock.advance(0.1, 6.0, false)
 check(clock.can_skip(), "Six actual playback seconds unlock skip")
 check(clock.begin_transition("skip") and clock.phase == &"menu_wait", "Skip waits for actual menu")
 clock.advance(10.0, 10.0, false)
 check(clock.phase == &"menu_wait" and clock.opacity() == 1.0, "Unready menu stays covered")
 clock.menu_ready()
 clock.advance(0.2, 10.0, false)
 check(clock.opacity() > 0.0 and clock.opacity() < 1.0, "Prepared menu crossfades")
 for i in range(4): clock.advance(0.2, 10.0, false)
 check(clock.phase == &"done" and clock.opacity() == 0.0, "Crossfade ends without retained matte")
 var stalled = script.new()
 stalled.phase = &"action"
 for i in range(33): stalled.advance(0.25, 0.0, false)
 check(stalled.playback_stalled and not stalled.can_skip(), "Frozen player clock cannot obtain a skip pass")
 var bad = script.new()
 bad.phase = &"action"
 bad.advance(0.1, NAN, false)
 check(bad.playback_stalled and not bad.can_skip(), "Invalid playback clock is rejected")
 var early = script.new()
 early.phase = &"action"
 early.advance(0.1, 16.0, false)
 check(not early.begin_transition("complete"), "Shortened film cannot pass completion")
 check(early.begin_transition("decoder_error"), "Broken film may safely restore menu without accepted completion")
 var report := {"schema":"lumo.intro-source-probe/v1","checks":checks,"failures":failures,"media_accepted":false,"host_accepted":false}
 var file := FileAccess.open("/run/lumo-intro-probe2-20261130/result.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(report,"  ")+"\n")
 file.close()
 print("[KartIntroSource] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks)
 quit(0 if failures.is_empty() else 1)
