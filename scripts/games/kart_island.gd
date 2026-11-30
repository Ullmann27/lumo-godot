extends Node3D
# gdlint: disable=max-file-lines
## Free steering arcade racing, original Lumo worlds, five complete modes and host-safe saves.
## Product rule (Heinz, 2026-10-04): no learning questions, learning cups or answer timers in Kart.

const UI = preload("res://scripts/games/kart_ui_theme.gd")
const KART_AUDIO = preload("res://scripts/games/kart_audio.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const TUNING = preload("res://scripts/games/kart_tuning.gd")
const GARAGE = preload("res://scripts/games/kart_spatial_menu.gd")
const REFERENCE_LANDING = preload("res://scripts/games/kart_neon_hub.gd")
const INTRO = preload("res://scripts/games/kart_intro.gd")
const RECORDS = preload("res://scripts/games/kart_records.gd")
const TRACK_PASS = preload("res://scripts/games/kart_track_pass.gd")
const ARENA_BATTLE = preload("res://scripts/games/kart_arena_battle.gd")
const ARENA = preload("res://scripts/games/kart_arena.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const PHYSICAL_LOOP = preload("res://scripts/games/kart_physical_loop.gd")
const REFERENCE_RULES = preload("res://scripts/games/kart_reference_rules.gd")
const REFERENCE_RIVALS = preload("res://scripts/games/kart_reference_rivals.gd")
const ROAD_SURFACES = preload("res://scripts/games/kart_road_surfaces.gd")
const TRACK_PIECES = preload("res://scripts/games/track_pieces/kart_track_pieces.gd")
const RIVAL_STUNTS = preload("res://scripts/games/kart_rival_stunts.gd")
const RIVAL_FLIGHT = preload("res://scripts/games/kart_rival_flight.gd")
const WORLD = preload("res://scripts/games/kart_world.gd")
const DARKRIDE_EVENT = preload("res://scripts/games/kart_darkride_event_director.gd")
const ACTION = preload("res://scripts/games/kart_action_course.gd")
const ADVENTURE_DRAMA = preload("res://scripts/games/kart_adventure_drama.gd")
const WINDWERK_TRIALS = preload("res://scripts/games/kart_windwerk_trials.gd")
const ROADSIDE_LASSO = preload("res://scripts/games/kart_roadside_lasso.gd")
const SHAPES = preload("res://scripts/games/kart_world_meshes.gd")
const MINIMAP = preload("res://scripts/games/kart_hud/kart_race_minimap.gd")
const RACE_HUD = preload("res://scripts/games/kart_hud/kart_race_hud.gd")
const TOUCH_ACTION = preload("res://scripts/games/kart_touch_action.gd")
const JOYSTICK = preload("res://scripts/games/kart_joystick.gd")
const RIVAL_ITEM_FX = preload("res://scripts/games/kart_rival_item_fx.gd")
const RIVAL_RACECRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const RIVAL_RAMP_PLAN = preload("res://scripts/games/kart_rival_ramp_plan.gd")
const RIVAL_DRIVING = preload("res://scripts/games/kart_rival_driving.gd")
const CHILD_ASSIST = preload("res://scripts/games/kart_child_assist.gd")
const OPPONENT_ROSTER = preload("res://scripts/games/lumo_opponent_roster.gd")
const VISUAL_GRADE = preload("res://scripts/games/kart_visual_grade.gd")
const CHASE_FOLLOW = preload("res://scripts/games/kart_chase_follow.gd")
var camera_follow = CHASE_FOLLOW.new()
const SPEED_FX = preload("res://scripts/games/kart_speed_fx.gd")
const DRIVE_FEEDBACK = preload("res://scripts/games/kart_drive_feedback.gd")
## Fahrgefühl-Effekte (Funken, Spuren, Rauch, Motor, Federung): scripts/games/kart_fx/.
const DRIVE_FX = preload("res://scripts/games/kart_fx/kart_drive_fx.gd")
const RESONANCE = preload("res://scripts/games/kart_resonance_system.gd")
const STUNT = preload("res://scripts/games/kart_sonnenhafen_stunt_sequence.gd")
const MYSTERY_PRISM = preload("res://scripts/games/kart_mystery_prism.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const AIR_TRICK = preload("res://scripts/games/kart_air_trick.gd")
const JUMP_HINT = preload("res://scripts/games/visual/kart_jump_speed_hint.gd")
const PASSAGES = preload("res://scripts/games/kart_passages.gd")
const THRILLS = preload("res://scripts/games/kart_track_thrills.gd")
const PASSAGE_ART = preload("res://scripts/games/kart_passage_art.gd")
## LUMO-Passagen (Eisbrücke, Kronenbrücke, Lianenaffe): Zähler für Tests und Ergebnis.
var passage_falls: int = 0
var passage_hits: int = 0
var passage_announced: Dictionary = {}
var _passage_last_phase: Dictionary = {}
var _passage_hit_cooldown: float = 0.0
const MESSAGE_SECONDS: float = 4.5
var _message_seen: String = ""
var _message_age: float = 0.0
var _traffic_player_entry: int = -1
## Karts (rivals + child) at the front of the last _rival_traffic list; static obstacles follow.
var _traffic_kart_entries: int = -1
var passage_creep: String = ""
var passage_fall_respawn: float = -1.0
## The jump speed hint appears this many metres before the ramp starts.
const JUMP_HINT_LEAD_M: float = 70.0
## Maximum intentional lateral displacement during a precision flight.
const PRECISION_AIR_LATERAL_M: float = 2.0
const ITEM_CATALOG = preload("res://scripts/games/kart_items/kart_item_catalog.gd")
## Item-Protokoll ohne Spielwirkung (Tests, Balance-Messung).
const ITEM_TELEMETRY = preload("res://scripts/games/kart_items/kart_item_telemetry.gd")
const ITEM_ZONES = preload("res://scripts/games/kart_items/kart_item_zones.gd")
## „LUMO Sternenkompass“: Darstellung der einmaligen Ziehung (kart_items/kart_star_compass.gd).
const STAR_COMPASS = preload("res://scripts/games/kart_items/kart_star_compass.gd")
var star_compass = STAR_COMPASS.new()
## Faire Sternraketen: Start-/Rettungsschutz, Verfolger-Limit, keine Treffer an Sturzstellen.
const ROCKET_FAIRNESS = preload("res://scripts/games/kart_items/kart_rocket_fairness.gd")
var rocket_fairness = ROCKET_FAIRNESS.new()
var item_telemetry = ITEM_TELEMETRY.new()
const RACE_RULES = preload("res://scripts/games/kart_items/kart_race_rules.gd")
const ITEM_RUNTIME = preload("res://scripts/games/kart_items/kart_item_runtime.gd")
const FX_DIRECTOR = preload("res://scripts/games/kart_items/kart_fx_director.gd")
const ITEM_BOX_SCENE = preload("res://scenes/games/props/kart_item_box.tscn")
const ITEM_HUD = preload("res://scripts/games/kart_items/kart_item_hud.gd")
const ROCKET_PODS = preload("res://scripts/games/kart_items/kart_rocket_pods.gd")
const ROCKET_FLIGHT = preload("res://scripts/games/kart_items/kart_rocket_flight.gd")
const FRAME_SMOOTHER = preload("res://scripts/games/kart_items/kart_frame_smoother.gd")
const ITEM_STATUS_FX = preload("res://scripts/games/kart_items/kart_item_status_fx.gd")
const SHIELD_DOME = preload("res://scripts/games/kart_items/kart_shield_dome.gd")
## Hook items-neu: erweiterte Items (Donnerstern, Frostkristall, Feuermeteor, Festung, Wirbelwind).
const ITEM_EXT = preload("res://scripts/games/kart_items/ext/kart_item_ext.gd")
const BOOST_RING_SCENE = preload("res://scenes/games/props/kart_boost_ring.tscn")
const MODAL_STYLE = preload("res://scripts/games/kart_modal_style.gd")
const TRIGGER_GROUP := "lumo_kart_triggers"
## Built-in boost ring layout per course (fraction of lap, lateral offset).
const BOOST_RING_LAYOUT: Array = [[0.27, 0.0], [0.61, -1.6]]
## A row of surprise boxes across the road (lateral metres) at two calm spots per lap.
const CATALOG_BOX_ROW: Array[float] = [-3.2, 0.0, 3.2]
const CATALOG_BOX_ROWS_PER_LAP: int = 2
const CATALOG_BOX_RADIUS: float = 2.2
const TOTAL_LAPS: int = 2
const ROAD_WIDTH: float = 10.8
const SESSION: String = "user://kart_sonnenhafen_session.cfg"
const PREFERENCES: String = "user://kart_preferences.cfg"
const BOOST_ACCELERATION_MULTIPLIER: float = POWERTRAIN.BOOST_ACCELERATION
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const PART_CATALOG = preload("res://scripts/games/kart_part_catalog.gd")
const RESULT_KIT = preload("res://scripts/games/kart_result_kit.gd")
const RESULT_BADGE = preload("res://scripts/games/kart_result_badge.gd")
const RESULT_WIDGETS = preload("res://scripts/games/kart_result_widgets.gd")
const FRIEND_DUEL = preload("res://scripts/games/kart_friends/kart_friend_duel.gd")
const DESIGN_VIEWPORT := Vector2(1280.0, 720.0)
const PEDAL_PAD_BASE_SIZE := Vector2(440.0, 300.0)
## Version 4 drops the removed learning-question state; older saves still resume as plain races.
const SESSION_VERSION: int = 4
const SESSION_VERSIONS: Array[int] = [1, 2, 3, 4]
const MODE_IDS: Array[String] = ["race", "cup", "time_trial", "training", "arena"]
## Drift turbo tiers: blue after 0.8 s of full steering, orange after 1.8 s, purple after 2.7 s.
const DRIFT_TIERS: Array[float] = RACE_RULES.DRIFT_TIERS
const DRIFT_BOOST_SECONDS: Array[float] = RACE_RULES.DRIFT_BOOST_SECONDS
## Arcade jump: strong gravity and a capped take-off speed keep flights short and readable.
## Tuned on the Himmelsinseln gap: 17 m/s (Entdecken) clears it, a crawl below ~13 m/s falls,
## turbo speed lands before the crystal cave.
const JUMP_GRAVITY: float = 30.0
const JUMP_MAX_LIFT: float = 4.0
## The hero ramp has a longer arc; all other launches retain their baseline gravity.
var current_jump_gravity: float = JUMP_GRAVITY
## AI pulse is deliberately telegraphed: children get a readable dodge/shield window.
const RIVAL_PULSE_WARNING_SECONDS: float = 0.65
const RIVAL_PULSE_RADIUS: float = 9.5
## Save only bounded gameplay durations; absent fields keep older sessions neutral.
const RIVAL_SESSION_TIMERS: Dictionary = {
	"opponent_stuns": 2.3,
	"opponent_item_cooldowns": 1.8,
	"opponent_boost_times": 2.2,
	"opponent_shield_times": 5.0,
	"opponent_pulse_warning_times": RIVAL_PULSE_WARNING_SECONDS,
}
## Streckenvorschau vor dem Countdown: Kameraflug über markante Abschnitte,
## jederzeit per Tippen/Taste überspringbar, entfällt bei reduzierten Animationen.
const PREVIEW_SECONDS: float = 5.0
const PREVIEW_BLEND_SECONDS: float = 1.1
var curve: Curve3D
var world: LumoRaceWorld
var windwerk_trials: Node3D
var roadside_lasso: Node3D
var darkride_event = DARKRIDE_EVENT.new()
var track_length: float
var distance: float = 0.0
var lane: float = 0.0
var lateral_velocity: float = 0.0
var steering: float = 0.0
var brake: float = 0.0
var speed: float = 0.0
var countdown: float = 3.5
var preview_left: float = 0.0
var preview_total: float = 0.0
## Kart-Einstieg: "auto" zeigt das Intro beim ersten Menü (nicht bei reduzierter
## Bewegung und nicht in automatisierten --script-Prüfungen), "force"/"off" für Tests.
var music_volume: float = 1.0
var effects_volume: float = 1.0
var intro_mode: String = "auto"
var intro_done: bool = false
var intro: Control
## Startaufstellung: Die Karts rollen in den letzten Sekunden der Vorschau aus
## GRID_ROLL_DISTANCE Metern auf ihre Startplätze.
const GRID_ROLL_SECONDS: float = 2.0
const GRID_ROLL_DISTANCE: float = 9.0
var grid_from: Array[Transform3D] = []
var grid_to: Array[Transform3D] = []
## Zuletzt beim Einrollen gesetzte Lage je Kart (erkennt Karts, die von außen versetzt wurden).
var grid_last: Array[Transform3D] = []
## Startampel: drei rote Lampen im Takt des Countdowns, dann alle grün.
const START_GREEN_SECONDS: float = 0.9
var start_lights: PanelContainer
var start_lamps: Array[Panel] = []
var start_green_left: float = 0.0
var start_light_state: int = -1
var start_light_diameter: float = -1.0
var countdown_label: Label
## Titelkarte der Streckenvorschau (Name, Weltmotto, Überspringen-Hinweis).
var preview_card: PanelContainer
var preview_name: Label
var preview_tag: Label
var preview_skip: Label
## Zieleinlauf-Kamerafahrt: läuft nach dem Ziel, bevor das Ergebnis erscheint.
const FINISH_CINE_SECONDS: float = 3.2
const FINISH_CINE_REDUCED_SECONDS: float = 0.35
var finish_cine_left: float = 0.0
var finish_coast_speed: float = 0.0
var finish_coast_reverse: bool = false
var finish_road_distance: float = -1.0
var finish_camera_world: int = 0
var finish_camera_boxes: Array[Dictionary] = []
var finish_place: int = 0
var finish_confetti: Node3D
var lap_times: Array[float] = []
var lap_started_at: float = 0.0
var elapsed: float = 0.0
var boost_time: float = 0.0
var boosts: int = 1
var drift_charge: float = 0.0
var drift_tier_count: Array[int] = [0, 0, 0]
## Arcade gameplay layer (items, spins, slipstream, tricks, combos, catch-up).
var item_charges: int = 0
var player_spin_time: float = 0.0
var magnet_time: float = 0.0
var aurora_time: float = 0.0
var slipstream_charge: float = 0.0
var slipstream_ready_leader: int = -1
var combo: int = 0
var last_boost_source_at: float = -100.0
var item_runtime: Node3D
var item_ext: Node3D  # Hook items-neu
var fx: Node3D
## Raketen-Inszenierung (Spur, Einschlag, Wirbel, Trefferbild) und bildweise Glättung.
var rocket_flight: Node3D
var frame_smoother: Node
## Laufender Sternmagnet / Nordlicht-Lauf als Ring am Kart.
var item_status_fx: Node3D
var track_triggers: Array[Node3D] = []
var trigger_cooldowns: Dictionary = {}
var opponent_spin_times: Array[float] = []
var opponent_aurora_times: Array[float] = []
var opponent_previous_positions: Array[Vector3] = []
var player_previous_position := Vector3.ZERO
var gameplay_stats: Dictionary = {}
var wall_contacts: int = 0
var airborne: bool = false
var air_trick: Dictionary = {}
var vertical_speed: float = 0.0
var air_time: float = 0.0
var jump_count: int = 0
var landing_count: int = 0
## Brief post-landing settle so hard touchdowns don't yank the kart sideways.
var landing_settle: float = 0.0
## Camera FOV punch for mini-turbo and item bursts (visual only).
var camera_punch: float = 0.0
## Eased field of view without the short kicks (0 = not set yet).
var camera_base_fov: float = 0.0
var gap_falls: int = 0
## Sonnenhafen precision jump: the kicker in flight, and the measured results.
var precision_kicker: Dictionary = {}
var spatial_flight: Dictionary = {}
var reference_step_origin: Vector3 = Vector3.ZERO
var reference_runtime: Node3D
var precision_launch_lateral: float = 0.0
var last_precision_landing: String = ""
var last_precision_flown: float = 0.0
var precision_results: Dictionary = {}
var jump_hint: Control
## Action-Parcours: genutzte Turbo-Felder (je Runde einmal), Slalom-Fortschritt, Schanzen, Stürze.
var action_pads_used: Dictionary = {}
var action_gates_hit: int = 0
var action_gates_passed: int = 0
var action_slaloms_cleared: int = 0
var action_pads_triggered: int = 0
var action_kicker_jumps: int = 0
var action_edge_falls: int = 0
var action_in_dive: bool = false
var dive_tint: ColorRect
var wall_sound_timer: float = 0.0
var wrong_way: bool = false
var wrong_way_seconds: float = 0.0
var drifting: bool = false
var racing: bool = false
var finished: bool = false
var paused: bool = false
var abandoned: bool = false
var rng := RandomNumberGenerator.new()
## Fester Zufalls-Seed nur für Tests und Messungen; -1 (Standard) lässt das Spiel wie bisher zufällig.
## Wird bei jedem Rennstart neu gesetzt, damit Vorher/Nachher-Läufe gleich beginnen.
var race_seed: int = -1
var player: LumoRaceKart
var camera: Camera3D
var speed_fx: Node3D
var drive_feedback: Node3D
var drive_fx: Node3D
var opponents: Array[LumoRaceKart] = []
var opponent_distances: Array[float] = [-4, -7, -10, -13, -16]
var opponent_lanes: Array[float] = [-3.2, -1.65, -0.1, 1.45, 3.0]
var rival_contact_timer: float = 0.0
## Sideways velocity (m/s) two touching karts receive; decays with their grip.
const CONTACT_IMPULSE: float = 3.2
var checkpoint_index: int = 0
var result_id: String = ""
var result_payload: Dictionary = {}
var gems: Array[Node3D] = []
var gem_distances: Array[float] = []
var collected: Dictionary = {}
var item_boxes: Array[Node3D] = []
var item_box_distances: Array[float] = []
var item_box_laterals: Array[float] = []
var item_box_collected: Dictionary = {}
## Surprise item boxes (branch item system) beside the HEAD skill resonance rings.
var catalog_boxes: Array[Node3D] = []
var catalog_box_distances: Array[float] = []
var catalog_box_laterals: Array[float] = []
var catalog_box_collected: Dictionary = {}
var previous_catalog_indices: Array[int] = []
var rival_catalog_collected: Dictionary = {}
var hud: Label
var message: Label
var boost_button: Control
var drift_button: Control
var joystick: Control
var gas_button: Control
var brake_button: Control
## Right-thumb pedals. With "Auto-Gas" the kart accelerates by itself (keyboard, tests, younger
## children); otherwise GAS must be held, as on a handheld kart racer.
var gas_held: bool = false
var auto_gas: bool = true
var modal_backdrop: ColorRect
var modal: PanelContainer
var modal_column: VBoxContainer
var modal_scroll: ScrollContainer
var modal_padding: MarginContainer
var pause_navigation: HBoxContainer
## Zieleinlauf: Tafel rechts (quer) bzw. unten (hoch), ohne Abdunklung; die
## Kamera stellt das Kart in die freie Fläche.
var result_view: bool = false
var result_scale: float = 1.0
var result_camera_time: float = 0.0
## Bildschirmanteil (0..1), in dessen Mitte das Kart stehen soll, und der Anteil
## der freien Fläche an Breite und Höhe.
var result_focus: Vector2 = Vector2(0.5, 0.5)
var result_free: Vector2 = Vector2.ONE
var safe_ui: Control
var muted: bool = false
var host_sound_enabled: bool = true
var host_reduce_motion: bool = false
var preferred_reduced_motion: bool = false
## Hook kart-garage: Linkshänder-Steuerung (Lenk-Stick rechts, Knöpfe links), siehe kart_race_hud.gd.
var left_handed: bool = false
var reduced_motion: bool = false
var lightweight: bool = false
var difficulty: String = "gemuetlich"
var save_timer: float = 0.0
## Persist the first real racing second, then keep the normal five-second cadence.
var first_active_snapshot_pending: bool = false
var hit_timer: float = 0.0
var obstacle_distances: Array[float] = []
var kart_audio: Node
var last_countdown_tick: int = 4
var engine_player: AudioStreamPlayer
var materials: Dictionary = {}
var boxes: Dictionary = {}
var sphere_mesh: SphereMesh
var crystal_mesh: ArrayMesh
var star_mesh: ArrayMesh
var race_root: Node3D
var garage: Control
var reference_landing: Control
var menu_active: bool = true
var mode: String = "race"
var track_id: String = "sonnenhafen"
var selected_driver: String = "fox"
var selected_kart: String = "comet"
## Tuning-Werkstatt des aktuellen Kindes (Stufen, Aussehen, Sternebudget) und die daraus
## berechneten Fahrfaktoren des gewählten Karts. Leer = Werte direkt aus der Flotte.
var workshop
var kart_factors: Dictionary = {}
var loop_state = PHYSICAL_LOOP.new()
var loop_count: int = 0
var player_heading: float = 0.0
var physical_velocity := Vector3.ZERO
var previous_road_distance: float = 0.0
var offroad_seconds: float = 0.0
var open_edge_fall: bool = false
var reset_count: int = 0
var shield_time: float = 0.0
var shield_visual: MeshInstance3D
var pulse_visual: MeshInstance3D
var pulse_age: float = 1.0
var item: String = ""
var item_button: Control
var opponent_headings: Array[float] = []
var opponent_stuns: Array[float] = []
var opponent_items: Array[String] = []
var opponent_item_cooldowns: Array[float] = []
var opponent_boost_times: Array[float] = []
var opponent_shield_times: Array[float] = []
var opponent_pulse_warning_times: Array[float] = []
var opponent_item_fx: Array = []
var opponent_scores: Array[int] = []
var opponent_targets: Array[int] = []
var battle: Node3D
var arena: Node3D
var arena_scores: int = 0
var arena_pickup_timers: Array[float] = []
var cup_index: int = 0
var cup_points: Array[int] = [0, 0, 0, 0, 0, 0]
var cup_results: Array = []
var pending_cup_next: bool = false
var completed_race: bool = false
var records = RECORDS.new()
## Geister-Duell mit Freunden (scripts/games/kart_friends/).
var friend_duel = FRIEND_DUEL.new()
var track_pass
var _track_pass_owner := ""
var ghost: LumoRaceKart
var ghost_valid: bool = true
var best_record: bool = false
var setup_snapshot: Dictionary = {}
const REVERSE_ENGAGE_SECONDS: float = 0.28
const REVERSE_SPEED: float = 5.0
var control_brake: float = 0.0
var brake_visual_amount: float = 0.0
var reverse_hold_time: float = 0.0
var map: Control
var map_panel: PanelContainer
var _minimap_layout_pending := false
var hud_content: MarginContainer
var controls_row: HBoxContainer
var controls_gap: Control
var pedal_pad: Control
var top_menu_button: Button
var top_reset_button: Button
var top_pause_button: Button
## Erste Einführung dieses Kindes (CanvasLayer) oder null, wenn sie nicht eingehängt wird.
var first_run_guide: CanvasLayer
var saved_session_available: bool = false
var session_config := ConfigFile.new()
var graphics_profile: String = "high"
var menu_settings_open: bool = false
var menu_settings_navigation: HBoxContainer
var previous_scale := Vector2i(720, 1280)
var previous_size := Vector2i(720, 1280)
var previous_orientation: int = DisplayServer.SCREEN_PORTRAIT
var previous_auto_accept_quit: bool = true
var previous_quit_on_go_back: bool = true
var _session_handed_off: bool = false


func _ready() -> void:
	set_physics_process(false)
	rng.randomize()
	result_id = HostBridge.new_result_id()
	# Capture the owner at entry; changing host options later cannot attribute
	# the current child's already-running race to another child.
	track_pass = TRACK_PASS.new(str(HostBridge.launch_options().get("childKey", "standalone")))
	previous_auto_accept_quit = get_tree().auto_accept_quit
	previous_quit_on_go_back = get_tree().quit_on_go_back
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	_load_preferences()
	previous_scale = get_window().content_scale_size
	previous_size = get_window().size
	previous_orientation = DisplayServer.screen_get_orientation()
	get_window().content_scale_size = Vector2i(1280, 720)
	if OS.has_feature("android") or OS.has_feature("ios"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		if not await _wait_for_landscape():
			push_warning(
				"[KartFold] Host surface stayed non-landscape; continuing with responsive layout. "
				+ "The Kart still requests sensor-landscape; host orientation and hinge geometry "
				+ "must be provided by the Android integration."
			)
	elif DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		get_window().size = Vector2i(1280, 720)
	_build_ui()
	# Erste Einführung je Kind (zeigt sich erst im Rennen): scripts/games/guides/kart_guide.gd
	first_run_guide = load("res://scripts/games/guides/kart_guide.gd").attach(self)
	if is_instance_valid(first_run_guide):
		# Streckenkarte und Meldung weichen Lumos Sprechblase aus.
		for changed: Signal in [
			first_run_guide.bubble.item_rect_changed, first_run_guide.bubble.visibility_changed
		]:
			changed.connect(_sync_guide_notice)
			changed.connect(_queue_minimap_layout)
	_build_engine_sound()
	saved_session_available = (
		session_config.load(SESSION) == OK
		and int(session_config.get_value("race", "version", 0)) in SESSION_VERSIONS
	)
	_show_garage()
	friend_duel.attach(self)
	set_physics_process(true)
	if (
		str(HostBridge.launch_options().get("kartEntry", "")) == "parcours"
		and not bool(SceneRouter.launch_options.get("parcoursEntryUsed", false))
	):
		# Direkter Einstieg aus der App in den Abenteuer-Parcours (Weltwahl).
		_open_parcours.call_deferred(garage.setup.duplicate(true))
	print("[Kart] Holographic garage ready: %d modes, %d worlds, free steering" % [CATALOG.MODES.size(), CATALOG.TRACKS.size()])


func _wait_for_landscape() -> bool:
	# Native rotation is asynchronous. Build the heavy scene after the surface resizes.
	var deadline: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		var pixels: Vector2i = DisplayServer.window_get_size()
		if pixels.x > pixels.y and get_window().size.x > get_window().size.y:
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			print(
				(
					"[KartViewport] landscape surface=%s logical=%s"
					% [pixels, get_viewport().get_visible_rect().size]
				)
			)
			return true
		await get_tree().process_frame
	return false


func _build_world() -> void:
	# All production callers require a synchronous world replacement. Unbind
	# external owners before freeing the old subtree, and let exit-tree hooks
	# restore their camera/vehicle offsets while those nodes are still valid.
	darkride_event.bind_world(null)
	if is_instance_valid(kart_audio):
		kart_audio.bind_world(null)
		kart_audio.stop_motors()
	if is_instance_valid(item_hud):
		item_hud.camera = null
	if is_instance_valid(race_root):
		remove_child(race_root)
		race_root.free()
	race_root = null
	player = null
	camera = null
	drive_fx = null
	drive_feedback = null
	speed_fx = null
	shield_visual = null
	pulse_visual = null
	race_root = Node3D.new()
	race_root.name = "ActiveRace"
	add_child(race_root)
	gems.clear()
	gem_distances.clear()
	item_boxes.clear()
	item_box_distances.clear()
	item_box_laterals.clear()
	item_box_collected.clear()
	catalog_boxes.clear()
	previous_catalog_indices.clear()
	rival_catalog_collected.clear()
	catalog_box_distances.clear()
	catalog_box_laterals.clear()
	catalog_box_collected.clear()
	item_telemetry.clear()
	rocket_fairness.reset()
	obstacle_distances.clear()
	opponents.clear()
	opponent_headings.clear()
	opponent_stuns.clear()
	opponent_items.clear()
	opponent_item_cooldowns.clear()
	opponent_boost_times.clear()
	opponent_shield_times.clear()
	opponent_pulse_warning_times.clear()
	opponent_item_fx.clear()
	opponent_scores.clear()
	opponent_targets.clear()
	arena_pickup_timers.clear()
	opponent_spin_times.clear()
	opponent_aurora_times.clear()
	opponent_previous_positions.clear()
	track_triggers.clear()
	trigger_cooldowns.clear()
	ghost = null
	windwerk_trials = null
	roadside_lasso = null
	world = null
	reference_runtime = null
	arena = null
	battle = null
	crystal_mesh = _gem_mesh()
	star_mesh = SHAPES.star()
	if mode == "arena":
		arena = ARENA.new()
		race_root.add_child(arena)
		arena.build(lightweight)
		track_length = 240
		if setup_snapshot.get("arena_rule", "") == "battle":
			battle = ARENA_BATTLE.new()
			arena.add_child(battle)
			battle.build(self)
		else:
			for position in arena.pickups:
				gems.append(_mesh(race_root, crystal_mesh, position, Color("89f3ff")))
				arena_pickup_timers.append(0.0)
	else:
		world = WORLD.new()
		world.set_meta("reduce_motion", reduced_motion)
		race_root.add_child(world)
		world.build(lightweight, track_id)
		reference_runtime = world.get_node_or_null("ReferenceCourseRuntime")
		if is_instance_valid(kart_audio):
			kart_audio.bind_world(world)
		roadside_lasso = ROADSIDE_LASSO.new()
		roadside_lasso.name = "RoadsideLasso"
		world.add_child(roadside_lasso)
		roadside_lasso.setup(world)
		if track_id == "windwerk_3000":
			windwerk_trials = WINDWERK_TRIALS.new()
			windwerk_trials.name = "WindwerkTrials"
			world.add_child(windwerk_trials)
			windwerk_trials.setup(world)
		darkride_event.bind_world(world)
		curve = world.curve
		track_length = world.length
		for i in range(24):
			# Gold star tokens (reference k03) on the courses; the arena keeps its crystals.
			var d: float = (float(i) + 0.5) * track_length / 24
			var at: Vector3 = _track_position(d, float(i % 3 - 1) * 2.3) + Vector3.UP * 0.95
			var token: MeshInstance3D = _mesh(race_root, star_mesh, at, Color("ffc94a"))
			token.scale = Vector3.ONE * 0.55
			token.material_override = _glow_material(Color("ffc94a"), 0.6)
			gems.append(token)
			gem_distances.append(d)
		# Stunt stars on the loop's riding line and over its boost pad (Sonnenhafen).
		for at in STUNT.star_positions(world):
			var stunt_star: MeshInstance3D = _mesh(race_root, star_mesh, at, Color("ffc94a"))
			stunt_star.scale = Vector3.ONE * 0.55
			stunt_star.material_override = _glow_material(Color("ffc94a"), 0.6)
			gems.append(stunt_star)
			gem_distances.append(STUNT.loop_start(world))
		# Turbo-Felder und Item-Ringe folgen der Abenteuer-Dramaturgie je Strecke
		# (kart_adventure_drama.gd); Strecken ohne eigene Dramaturgie behalten die alten Werte.
		# LUMO passages: no pad, ring or box on a narrow deck, a plaza or at Kiri's line.
		for fraction in ADVENTURE_DRAMA.turbo_fractions(track_id):
			_turbo_pad(_clear_at(float(fraction) * track_length))
		var item_layout: Array = ADVENTURE_DRAMA.item_layout(track_id)
		for entry in item_layout:
			_item_box(_clear_at(float(entry[0]) * track_length), float(entry[1]))
		for entry in BOOST_RING_LAYOUT:
			_boost_ring(_clear_at(float(entry[0]) * track_length), float(entry[1]))
		# In langen freien Abschnitten kommen zusätzliche Überraschungsprismen dazu.
		for zone in ITEM_ZONES.plan(world, _catalog_zone_occupied()):
			for lateral in zone.laterals:
				if zone.original:
					previous_catalog_indices.append(catalog_boxes.size())
				_catalog_box(float(zone.distance), float(lateral))
	player = VEHICLE.new()
	player.set_meta("roadside_speed_factor", 1.0)
	var driver: Dictionary = CATALOG.entry(CATALOG.DRIVERS, selected_driver)
	player.set_look(_ensure_workshop().look(selected_kart))
	player.configure(selected_driver, driver.color, selected_kart)
	player.set_animated_lumo_enabled(true)
	player.reduced_motion = reduced_motion
	player.set_graphics_quality(graphics_profile)
	race_root.add_child(player)
	drive_feedback = DRIVE_FEEDBACK.new()
	drive_feedback.reduced_motion = reduced_motion
	race_root.add_child(drive_feedback)
	drive_feedback.bind_vehicle(player)
	# Hook kart_fx: Fahrgefühl-Effekte lesen nur den echten Fahrzustand dieses Rennens.
	drive_fx = DRIVE_FX.new()
	race_root.add_child(drive_fx)
	drive_fx.bind_race(self)
	shield_visual = SHIELD_DOME.new()
	shield_visual.reduced_motion = reduced_motion
	player.add_child(shield_visual)
	pulse_visual = MeshInstance3D.new()
	var pulse_mesh := TorusMesh.new()
	pulse_mesh.inner_radius = 0.82
	pulse_mesh.outer_radius = 1.28
	pulse_mesh.rings = 48
	pulse_mesh.ring_segments = 8
	pulse_visual.mesh = pulse_mesh
	var pulse_material := StandardMaterial3D.new()
	pulse_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pulse_material.albedo_color = Color("d4b8ff")
	pulse_material.emission_enabled = true
	pulse_material.emission = Color("c58cff")
	pulse_material.emission_energy_multiplier = 2.6
	pulse_visual.material_override = pulse_material
	pulse_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse_visual.visible = false
	race_root.add_child(pulse_visual)
	var animals: Array[String] = ["otter", "rabbit", "badger", "cat", "fox"]
	var colors: Array[Color] = [Color("75d7f1"), Color("a696ee"), Color("83dab9"), Color("c8d8ef"), Color("6987db")]
	var reference_rivals: bool = OPPONENT_ROSTER.ready_for_race()
	if reference_rivals:
		# Five opponents stay the race budget, but the larger shared cast rotates
		# deterministically by track instead of silently using the first five forever.
		var roster := OPPONENT_ROSTER.rotation("kart", int(track_id.hash()))
		var chosen: Array[Dictionary] = []
		for entry: Dictionary in roster:
			if str(entry.id) == selected_driver:
				continue
			chosen.append(entry)
			if chosen.size() == animals.size():
				break
		if mode == "race" and track_id == "jungle_emerald_3600" and selected_driver != "frog":
			var has_frog := chosen.any(func(entry: Dictionary) -> bool: return str(entry.id) == "frog")
			if not has_frog:
				var frog_index := roster.find_custom(func(entry: Dictionary) -> bool: return str(entry.id) == "frog")
				if frog_index >= 0 and not chosen.is_empty():
					chosen[chosen.size() - 1] = roster[frog_index]
		if chosen.size() == animals.size():
			for index in range(animals.size()):
				animals[index] = str(chosen[index].id)
				colors[index] = Color(str(chosen[index].color))
		else:
			reference_rivals = false
	var rival_count: int = 0 if mode in ["time_trial", "training"] else 5
	var rival_karts: Array[String] = _rival_karts()
	for i in range(rival_count):
		var opponent: LumoRaceKart = VEHICLE.new()
		opponent.set_meta("roadside_speed_factor", 1.0)
		opponent.set_meta("reference_rival", reference_rivals)
		# Without the authored roster a fox can race as a rival: then it is
		# the real Lumo too, never the stand-in figure.
		opponent.set_animated_lumo_enabled(animals[i] == "fox")
		# Leistungsteile der Rivalen (ab „Abenteuer“), sichtbar und mit Wirkung.
		opponent.set_look(PART_CATALOG.rival_parts(i, difficulty))
		opponent.configure(animals[i], colors[i], rival_karts[i % rival_karts.size()])
		opponent.set_reference_rival_enabled(reference_rivals)
		opponent.reduced_motion = reduced_motion
		opponent.set_graphics_quality(graphics_profile)
		race_root.add_child(opponent)
		opponents.append(opponent)
		opponent_stuns.append(0.0)
		opponent_items.append("")
		opponent_item_cooldowns.append(0.0)
		opponent_boost_times.append(0.0)
		opponent_shield_times.append(0.0)
		opponent_pulse_warning_times.append(0.0)
		var rival_fx = RIVAL_ITEM_FX.new()
		rival_fx.set_reduced_motion(reduced_motion)
		opponent.add_child(rival_fx)
		opponent_item_fx.append(rival_fx)
		opponent_scores.append(0)
		opponent_targets.append(i * 5)
		opponent_headings.append(0.0)
		opponent_spin_times.append(0.0)
		opponent_aurora_times.append(0.0)
		opponent_previous_positions.append(Vector3.ZERO)
	kart_audio.configure_motors(player, opponents)
	camera = Camera3D.new()
	camera.fov = VISUAL_GRADE.BASE_FOV
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.current = true
	camera.far = float(LumoQuality.budget(graphics_profile).camera_far)
	race_root.add_child(camera)
	speed_fx = SPEED_FX.new()
	speed_fx.name = "CameraSpeedFx"
	camera.add_child(speed_fx)
	speed_fx.set_motion(0.0, false, reduced_motion)
	_build_gameplay_layer()
	if mode == "arena":
		player.position = Vector3(0, 0.04, 28)
		player_heading = 0
		for i in range(opponents.size()):
			var angle: float = TAU * float(i + 1) / 6.0
			opponents[i].position = Vector3(sin(angle) * 28, 0.04, cos(angle) * 28)
			opponent_headings[i] = angle
		if is_instance_valid(battle):
			battle.start(self)
	else:
		player.transform = world.reset_transform(distance, lane)
		player.position.y += 0.035
		player_heading = _heading(distance)
		previous_road_distance = fposmod(distance, track_length)
		for i in range(opponents.size()):
			opponents[i].transform = world.reset_transform(opponent_distances[i], opponent_lanes[i])
			opponent_headings[i] = _heading(opponent_distances[i])
		_prepare_grid_roll()
		if mode == "time_trial":
			records.begin(track_id, selected_kart, difficulty)
			ghost = friend_duel.build_ghost(self)
			if ghost == null and not records.replay.is_empty():
				ghost = VEHICLE.new()
				# Lumo's ghost is the real Lumo as well, not the stand-in figure.
				ghost.set_animated_lumo_enabled(selected_driver == "fox")
				ghost.configure(selected_driver, Color("d3faff"), selected_kart)
				ghost.reduced_motion = reduced_motion
				# Lock the replay skin before applying transparency; a later driver
				# LOD replacement would otherwise reintroduce opaque materials.
				ghost.set_graphics_quality("low")
				race_root.add_child(ghost)
				_set_ghost_materials(ghost)
	_update_vehicles(0)
	_update_camera(1.0, true)
	map.configure(self)
	map_panel.visible = mode != "arena"


func _set_ghost_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.4, 0.88, 1.0, 0.23)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_ghost_materials(child)


func _show_garage() -> void:
	menu_active = true
	_update_audio()
	var opening_requested := not intro_done and _intro_wanted()
	if is_instance_valid(kart_audio):
		kart_audio.set_paused(false)
		if not opening_requested:
			kart_audio.play_menu()
	racing = false
	paused = false
	modal.hide()
	modal_backdrop.hide()
	hud_content.hide()
	map_panel.hide()
	if is_instance_valid(item_hud):
		item_hud.hide()
		item_hud.camera = null
	if is_instance_valid(race_root):
		# Saving is complete before entering here. Release the race camera, world,
		# render targets and five rival rigs before building the showroom on Android.
		darkride_event.bind_world(null)
		if is_instance_valid(kart_audio):
			kart_audio.bind_world(null)
		remove_child(race_root)
		race_root.free()
		race_root = null
		player = null
		camera = null
		world = null
		arena = null
		opponents.clear()
	if is_instance_valid(dive_tint):
		dive_tint.hide()
	records.update_unlocks(ProgressStore.total_stars(), CATALOG.DRIVERS, CATALOG.KARTS)
	if is_instance_valid(garage):
		garage.queue_free()
	garage = GARAGE.new()
	garage.stars = ProgressStore.total_stars()
	garage.unlocked_ids = records.earned_unlocks
	garage.workshop = _ensure_workshop()
	garage.has_saved_race = saved_session_available
	garage.reduced_motion = reduced_motion
	garage.graphics_profile = graphics_profile
	garage.track_pass = track_pass
	if not setup_snapshot.is_empty():
		var restored: Dictionary = setup_snapshot.duplicate(true)
		restored["mode"] = _known_mode(str(restored.get("mode", "race")))
		garage.setup = restored
	else:
		# Frischer Einstieg: ein neues Kind beginnt auf "Entdecken", sonst gilt
		# die Stufe, die dieses Kind zuletzt gefahren oder eingestellt hat.
		garage.setup["difficulty"] = known_level(difficulty)
		var remembered: String = garage.workshop.preferred_kart()
		if not remembered.is_empty():
			var candidate: Dictionary = CATALOG.entry(CATALOG.KARTS, remembered)
			if str(candidate.id) == remembered and (remembered == garage.workshop.saved_kart or CATALOG.unlocked(candidate, garage.stars, garage.unlocked_ids)):
				garage.setup["kart"] = remembered
		var previous_driver: String = garage.workshop.saved_driver
		if not previous_driver.is_empty():
			var actor: Dictionary = CATALOG.entry(CATALOG.DRIVERS, previous_driver)
			if str(actor.id) == previous_driver:
				garage.setup["driver"] = previous_driver
	garage.start_requested.connect(_start_selected_race)
	garage.resume_requested.connect(_resume_saved_race)
	garage.main_menu_requested.connect(func(): _show_reference_landing(true))
	garage.exit_requested.connect(_return_to_app)
	safe_ui.add_child(garage)
	# Art-directed landing is the first screen in an actual Android launch.
	# Keep CLI headless gameplay tests deterministic and unchanged.
	if not OS.get_cmdline_args().has("--script"):
		_show_reference_landing(not setup_snapshot.is_empty())
	if not intro_done:
		intro_done = true
		var wants_film := opening_requested
		SceneRouter.launch_options.erase("kartOpeningFilm")
		if wants_film:
			intro = INTRO.new()
			intro.audio = kart_audio
			intro.reduced_motion = reduced_motion
			# The opaque film replaces the preview temporarily. Avoid rendering two
			# full-resolution scenes underneath the video decoder on a folding phone.
			var previous_visible: bool = garage.visible
			var previous_mode: ProcessMode = garage.process_mode
			var preview: SubViewport = garage.preview_viewport
			var previous_update := preview.render_target_update_mode
			garage.hide()
			garage.process_mode = Node.PROCESS_MODE_DISABLED
			preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
			intro.transition_started.connect(func():
				if is_instance_valid(garage):
					garage.process_mode = previous_mode
					garage.visible = previous_visible
				if is_instance_valid(preview):
					preview.render_target_update_mode = previous_update)
			intro.finished.connect(func(): intro = null)
			safe_ui.add_child(intro)


func _show_reference_landing(preserve_setup: bool = false) -> void:
	if not is_instance_valid(garage) or not is_instance_valid(safe_ui):
		return
	if is_instance_valid(reference_landing):
		reference_landing.queue_free()
	reference_landing = REFERENCE_LANDING.new()
	reference_landing.total_stars = ProgressStore.total_stars()
	if not preserve_setup:
		garage.setup.mode = "cup"
	reference_landing.current_mode = _known_mode(str(garage.setup.mode))
	reference_landing.selected_track = str(garage.setup.get("track", ""))
	reference_landing.mode_selected.connect(_reference_select_mode)
	reference_landing.quick_start.connect(_reference_quick_start)
	reference_landing.open_settings.connect(_reference_open_settings)
	reference_landing.return_to_games.connect(func(): _return_to_app("games"))
	reference_landing.stage_region_changed.connect(garage.set_landing_stage_region)
	reference_landing.preview_rotate_requested.connect(_reference_rotate_kart)
	garage.show()
	garage.set_landing_active(true)
	safe_ui.add_child(reference_landing)


func _hide_reference_landing() -> void:
	if is_instance_valid(reference_landing):
		reference_landing.hide()
	if is_instance_valid(garage):
		garage.show()
		garage.set_landing_active(false)


func _reference_select_mode(selected: String) -> void:
	if not is_instance_valid(garage):
		return
	if _is_catalog_track(selected):
		# Neon-Menü: Strecken-Highlight und Wochen-Abenteuer wählen echte Katalogstrecken.
		garage.setup["track"] = selected
		_single_race_for_chosen_course()
		print("[Kart] track_selected: ", selected, " mode=", garage.setup.mode)
		return
	match selected:
		"parcours":
			_open_parcours(garage.setup)
			return
		"arena_battle":
			garage.setup["mode"] = "arena"
			garage.setup["arena_rule"] = "battle"
			return
		"race", "cup", "time_trial", "training", "arena":
			garage.setup.erase("arena_rule")
			# Mode selection updates the actual next race on the same live stage.
			garage.setup["mode"] = selected
			return
		"driver":
			garage.step = 1
		"garage":
			garage.step = 2
		"world":
			# Die Streckenliste gibt es nur für Rennarten mit frei wählbarer Strecke.
			_single_race_for_chosen_course()
			garage.step = 3
		"difficulty":
			garage.step = 4
		"modes":
			garage.step = 0
		_:
			return
	_hide_reference_landing()
	garage._refresh()
	garage._apply_responsive_layout.call_deferred()



## Abenteuer-Parcours: eigene Szene (scripts/games/parcours/) mit dem gewählten Kart und
## Fahrer; deren Weltwahl führt zurück ins Kart-Menü.
func _open_parcours(setup: Dictionary) -> void:
	SceneRouter.launch_options["kart"] = str(setup.get("kart", selected_kart))
	SceneRouter.launch_options["driver"] = str(setup.get("driver", selected_driver))
	SceneRouter.launch_options["parcoursEntryUsed"] = true
	SceneRouter.goto("kart_parcours")


## Wer eine Strecke aussucht, will genau diese fahren. Cup und Arena haben keine
## frei wählbare Strecke und würden die Wahl stillschweigend übergehen (Issue #204).
func _single_race_for_chosen_course() -> void:
	if str(garage.setup.get("mode", "race")) not in ["cup", "arena"]:
		return
	garage.setup["mode"] = "race"
	if is_instance_valid(reference_landing) and reference_landing.has_method("set_current_mode"):
		reference_landing.set_current_mode("race")


static func _is_catalog_track(id: String) -> bool:
	for entry in CATALOG.TRACKS:
		if str(entry.id) == id:
			return true
	return false


func _reference_rotate_kart(radians: float) -> void:
	if not is_instance_valid(garage) or not is_instance_valid(garage.preview_pivot):
		return
	if not is_finite(radians):
		return
	garage.preview_angle = fposmod(garage.preview_angle + clampf(radians, -PI * 0.5, PI * 0.5), TAU)
	garage.preview_pivot.rotation.y = garage.preview_angle
	garage._fit_welcome_camera()

func _reference_open_settings() -> void:
	if not menu_active or not is_instance_valid(garage):
		return
	menu_settings_open = true
	difficulty = str(garage.setup.difficulty)
	_clear_column(modal_column)
	modal_scroll.scroll_vertical = 0
	pause_navigation.hide()
	modal_column.add_child(_label("Deine Kart-Einstellungen", 28))
	modal_column.add_child(_label("Ton, Steuerung und Darstellung für deine nächste Fahrt.", 18))
	_append_preferences()
	menu_settings_navigation.show()
	MODAL_STYLE.dress(modal, _modal_dp_scale())
	modal.show()
	modal_backdrop.move_to_front()
	modal.move_to_front()
	_apply_responsive_layout()
	_apply_responsive_layout.call_deferred()


func _close_menu_settings() -> void:
	menu_settings_open = false
	menu_settings_navigation.hide()
	modal.hide()


func _menu_back() -> void:
	if menu_settings_open:
		_close_menu_settings()
	elif is_instance_valid(garage) and garage.handle_back():
		return
	elif is_instance_valid(reference_landing) and reference_landing.visible:
		if reference_landing.has_method("handle_back") and reference_landing.handle_back():
			return
		_return_to_world()
	elif is_instance_valid(garage):
		garage._back()
	else:
		_return_to_world()


func _reference_quick_start() -> void:
	if not is_instance_valid(garage):
		return
	var selection: Dictionary = garage.setup.duplicate(true)
	var requested: String = str(reference_landing.current_mode) if is_instance_valid(reference_landing) else "cup"
	selection["mode"] = _known_mode(requested) if requested in MODE_IDS else _known_mode(str(garage.setup.mode))
	_hide_reference_landing()
	_start_selected_race(selection)


func _intro_wanted() -> bool:
	if intro_mode == "off" or reduced_motion:
		return false
	if SceneRouter.launch_options.has("kartOpeningFilm") and not bool(SceneRouter.launch_options.kartOpeningFilm):
		return false
	if intro_mode == "force":
		return true
	if bool(SceneRouter.launch_options.get("kartEntryPrepared", false)) and not bool(SceneRouter.launch_options.get("kartOpeningFilm", false)):
		return false
	# Automatisierte Szenenprüfungen starten mit --script und erwarten das Menü sofort.
	return not OS.get_cmdline_args().has("--script")


func _start_selected_race(setup: Dictionary) -> void:
	if str(setup.get("mode", "")) == "parcours":
		_open_parcours(setup)
		return
	setup_snapshot = setup.duplicate(true)
	mode = _known_mode(str(setup.get("mode", "race")))
	selected_driver = str(setup.get("driver", "fox"))
	selected_kart = str(setup.get("kart", "comet"))
	track_id = str(setup.get("track", "sonnenhafen"))
	if not _is_catalog_track(track_id):
		# Unbekannte Strecken wurden früher stillschweigend zu Sonnenhafen.
		push_warning("[Kart] Unbekannte Strecke '%s' – Rennen nicht gestartet" % track_id)
		if is_instance_valid(garage) and is_instance_valid(garage.detail):
			garage.detail.text = "Diese Strecke ist noch nicht startbereit. Bitte wähle eine andere."
		return
	difficulty = str(setup.get("difficulty", "gemuetlich"))
	if is_instance_valid(garage) and not _ensure_workshop().remember_vehicle(selected_kart, selected_driver):
		garage.show_workshop_save_failure()
		return
	cup_index = 0
	cup_points = [0, 0, 0, 0, 0, 0]
	cup_results.clear()
	if mode == "cup":
		track_id = str(CATALOG.TRACKS[0].id)
	_begin_race()


static func _known_mode(requested: String) -> String:
	# Saved setups from older builds may still name the removed learning cup.
	if requested == "learn_cup":
		return "cup"
	return requested if requested in MODE_IDS else "race"


func _close_garage_for_race() -> void:
	for screen in [reference_landing, garage]:
		if is_instance_valid(screen):
			screen.hide()
			screen.queue_free()
	reference_landing = null
	garage = null


func _begin_race() -> void:
	_session_handed_off = false
	_track_pass_owner = track_pass.child_key.sha256_text()
	_refresh_kart_factors()
	_reset_action_course()
	loop_state = PHYSICAL_LOOP.new()
	loop_count = 0
	_close_garage_for_race()
	menu_active = false
	hud_content.show()
	modal.hide()
	finished = false
	completed_race = false
	paused = false
	racing = false
	abandoned = false
	pending_cup_next = false
	distance = 0
	lane = 0
	elapsed = 0
	save_timer = 0.0
	first_active_snapshot_pending = true
	countdown = 3.5
	last_countdown_tick = 4
	preview_total = PREVIEW_SECONDS if mode != "arena" and not reduced_motion else 0.0
	preview_left = preview_total
	finish_cine_left = 0.0
	finish_place = 0
	lap_times.clear()
	lap_started_at = 0.0
	if is_instance_valid(finish_confetti):
		finish_confetti.queue_free()
	if is_instance_valid(controls_row):
		controls_row.show()
	start_green_left = 0.0
	if is_instance_valid(start_lights):
		start_lights.hide()
	speed = 0
	boost_time = 0
	boosts = 1
	steering = 0
	brake = 0
	control_brake = 0
	brake_visual_amount = 0.0
	reverse_hold_time = 0.0
	drift_charge = 0
	drift_tier_count = [0, 0, 0]
	wall_contacts = 0
	airborne = false
	air_trick = {}
	vertical_speed = 0
	air_time = 0
	jump_count = 0
	landing_count = 0
	gap_falls = 0
	passage_falls = 0
	passage_hits = 0
	passage_announced.clear()
	passage_creep = ""
	passage_fall_respawn = -1.0
	_passage_last_phase.clear()
	_passage_hit_cooldown = 0.0
	precision_kicker = {}
	spatial_flight = {}
	precision_launch_lateral = 0.0
	last_precision_landing = ""
	last_precision_flown = 0.0
	precision_results = {}
	wrong_way = false
	wrong_way_seconds = 0
	drifting = false
	shield_time = 0
	item = ""
	_reset_gameplay_layer()
	physical_velocity = Vector3.ZERO
	checkpoint_index = 0
	arena_scores = 0
	reset_count = 0
	offroad_seconds = 0
	open_edge_fall = false
	ghost_valid = true
	best_record = false
	collected.clear()
	opponent_distances = [-4, -7, -10, -13, -16]
	opponent_lanes = [-3.2, -1.65, -0.1, 1.45, 3.0]
	result_id = HostBridge.new_result_id()
	result_payload = {}
	if race_seed >= 0:
		rng.seed = race_seed
		seed(race_seed)
	_build_world()
	if is_instance_valid(kart_audio):
		kart_audio.set_paused(false)
		kart_audio.play_track("arena" if mode == "arena" else track_id)
	message.text = (
		"Stick links lenkt · rechts GAS halten, BREMSE, DRIFT, SPEED, TAKTIK"
		if OS.has_feature("android") or OS.has_feature("ios")
		else "W: Gas · S: Bremse · A/D: lenken · Umschalt: Drift · Leertaste: Boost · E: Taktik"
	)
	_save_preferences()
	_save_session()
	# Showing the race after the garage changes container minimum sizes. The
	# world also changes minimap visibility; resolve both for the actual surface.
	_apply_responsive_layout()
	_apply_responsive_layout.call_deferred()
	# The real Android acceptance test must distinguish the actual 3D race
	# from the visually rich five-step garage. Only emit this marker after
	# _build_world() has completed and the race HUD has been shown.
	if not is_instance_valid(race_root) or not is_instance_valid(player) or not is_instance_valid(camera):
		push_error("[Kart] Failed to assemble the playable 3D race")
	else:
		if is_instance_valid(world) and str(world.track_id) != track_id:
			push_error("[Kart] Gewählte Strecke %s, gebaute Welt %s" % [track_id, world.track_id])
		print("[Kart] race…51930 tokens truncated…ES)
	preferred_reduced_motion = bool(config.get_value("race", "reduced_motion", false))
	left_handed = bool(config.get_value("race", "left_handed", false))  # Hook kart-garage
	var host_options: Dictionary = SceneRouter.launch_options.duplicate(true)
	host_options.merge(HostBridge.launch_options(), true)
	host_sound_enabled = bool(host_options.get("soundEnabled", true))
	host_reduce_motion = bool(host_options.get("reduceAnimations", false))
	reduced_motion = preferred_reduced_motion or host_reduce_motion
	if is_instance_valid(world):
		WORLD.SPECTACLE.set_reduced_motion(world, reduced_motion)
	# Without hardware graphics (emulator, very weak device) the race starts light.
	lightweight = bool(
		config.get_value(
			"race", "lightweight",
			SettingsStore.get_profile() == "low" or PerformanceManager.software_rendered_mobile()
		)
	)
	muted = bool(config.get_value("race", "muted", false))
	music_volume = clampf(float(config.get_value("race", "music_volume", 1.0)), 0.0, 1.0)
	effects_volume = clampf(float(config.get_value("race", "effects_volume", 1.0)), 0.0, 1.0)
	# Touch devices start with the GAS pedal; keyboard and automated runs keep auto-gas.
	var touch_device: bool = OS.has_feature("android") or OS.has_feature("ios")
	auto_gas = bool(config.get_value("race", "auto_gas", not touch_device))
	# Die Stufe gehört zum Kind. Der frühere gemeinsame Wert "race/difficulty" stammte
	# aus der erzwungenen Startstufe "Extrem" und war keine Wahl – er zählt nicht mehr.
	difficulty = known_level(str(config.get_value("levels", _level_key(), "gemuetlich")))
	var choice: String = SettingsStore.get_graphics_choice()
	if choice.is_empty():
		var inherited: String = "low" if lightweight else LumoQuality.tier()
		choice = str(config.get_value("race", "graphics_profile", inherited))
		if choice not in LumoQuality.TIERS:
			choice = inherited
	if PerformanceManager.software_rendered_mobile():
		choice = "low"
	graphics_profile = LumoQuality.base_tier(choice)
	lightweight = graphics_profile == "low"
	LumoQuality.set_graphics_choice(choice, false)


func _graphics_choice() -> String:
	if graphics_profile == "high" and PerformanceManager.is_ultra():
		return "ultra"
	return graphics_profile


## Schlüssel des Kindes für seine gespeicherte Gegnerstufe (wie beim Streckenpass).
func _level_key() -> String:
	var options: Dictionary = SceneRouter.launch_options.duplicate(true)
	options.merge(HostBridge.launch_options(), true)
	var child: String = str(options.get("childKey", "standalone"))
	return (child if not child.is_empty() else "standalone").sha256_text()


## Unbekannte oder beschädigte Werte fallen auf die Einstiegsstufe "Entdecken" zurück.
static func known_level(id: String) -> String:
	for entry in CATALOG.DIFFICULTIES:
		if str(entry.id) == id:
			return id
	return "gemuetlich"


func _save_preferences() -> void:
	var config := ConfigFile.new()
	# Vorhandene Datei behalten: darin stehen die Stufen der anderen Kinder.
	config.load(PREFERENCES)
	config.set_value("race", "reduced_motion", preferred_reduced_motion)
	config.set_value("race", "left_handed", left_handed)  # Hook kart-garage
	config.set_value("race", "lightweight", lightweight)
	config.set_value("race", "graphics_profile", graphics_profile)
	config.set_value("race", "muted", muted)
	config.set_value("race", "music_volume", music_volume)
	config.set_value("race", "effects_volume", effects_volume)
	config.set_value("race", "auto_gas", auto_gas)
	config.set_value("race", "difficulty", difficulty)
	config.set_value("levels", _level_key(), known_level(difficulty))
	config.save(PREFERENCES)
	_update_audio()
	for kart in opponents:
		kart.reduced_motion = reduced_motion


func _save_session() -> void:
	if abandoned or _session_handed_off or menu_active or not is_instance_valid(player):
		return
	var config := ConfigFile.new()
	config.set_value("race", "version", SESSION_VERSION)
	config.set_value("race", "prism_layout", 2)
	config.set_value("race", "rival_catalog_collected", rival_catalog_collected)
	config.set_value("race", "track_pass_owner", _track_pass_owner)
	if is_instance_valid(world):
		config.set_value("race", "track_revision", str(world.definition.get("track_revision", "")))
	for key in [
		"distance", "result_id", "checkpoint_index", "lane", "speed", "countdown", "elapsed",
		"lap_times", "lap_started_at",
		"boost_time", "boosts", "opponent_distances", "opponent_lanes", "collected", "difficulty",
		"mode", "track_id", "selected_driver", "selected_kart", "player_heading", "previous_road_distance",
		"cup_index", "cup_points", "cup_results", "pending_cup_next", "finished", "completed_race", "result_payload",
		"arena_scores", "arena_pickup_timers", "opponent_scores", "opponent_targets", "opponent_headings",
		"item", "shield_time", "reset_count", "setup_snapshot", "item_box_collected", "opponent_items",
		"item_charges", "catalog_box_collected", "item_roulette_time"
	]:
		config.set_value("race", key, get(key))
	for key in RIVAL_SESSION_TIMERS:
		config.set_value("race", key, get(key))
	if loop_state.active:
		# A interrupted loop resumes safely on its entry road, with no lap shortcut.
		config.set_value("race", "distance", loop_state.entry_progress)
		config.set_value("race", "previous_road_distance", float(world.loop_layout.start))
		config.set_value("race", "player_heading", _heading(float(world.loop_layout.start)))
		config.set_value("race", "player_position", world.reset_transform(float(world.loop_layout.start), float(world.loop_layout.lane)).origin)
		if bool(world.loop_layout.get("mandatory", false)):
			var approach: float = float(world.loop_layout.fail_distance)
			config.set_value("race", "distance", loop_state.entry_progress - float(world.loop_layout.start) + approach)
			config.set_value("race", "previous_road_distance", approach)
			config.set_value("race", "player_heading", _heading(approach))
			config.set_value("race", "player_position", world.reset_transform(approach).origin)
			config.set_value("race", "lane", 0.0)
			config.set_value("race", "speed", 35.0)
	elif not spatial_flight.is_empty():
		# Never restore an airborne position without its flight owner. Restart
		# the same attempt before the ramp, preserving elapsed time and gates.
		var kicker: Dictionary = spatial_flight.kicker
		var before_ramp: float = maxf(0.0, float(kicker.start) - 18.0)
		var lap_start: float = distance - fposmod(distance, track_length)
		config.set_value("race", "distance", lap_start + before_ramp)
		config.set_value("race", "previous_road_distance", before_ramp)
		config.set_value("race", "player_heading", _heading(before_ramp))
		config.set_value("race", "player_position", world.reset_transform(before_ramp).origin)
		config.set_value("race", "lane", 0.0)
		config.set_value("race", "speed", 0.0)
		config.set_value("race", "boost_time", 0.0)
	else:
		config.set_value("race", "player_position", player.position)
	RIVAL_STUNTS.save_positions(self, config)
	RIVAL_FLIGHT.save_positions(self, config)
	if is_instance_valid(item_ext):
		config.set_value("race", "item_ext", item_ext.save_state())
	if is_instance_valid(battle):
		config.set_value("race", "arena_shots", battle.save_shots())
	var tmp_path: String = SESSION + ".tmp"
	if config.save(tmp_path) != OK:
		push_warning("Race checkpoint tmp write failed")
		return
	var error: Error = DirAccess.rename_absolute(tmp_path, SESSION)
	if error != OK:
		push_warning("Race checkpoint could not be saved: %s" % error)


func _restore_session() -> bool:
	var config := ConfigFile.new()
	if config.load(SESSION) != OK:
		# Reuse the copy _ready / _resume_saved_race already parsed.
		if (
			saved_session_available
			and int(session_config.get_value("race", "version", 0)) in SESSION_VERSIONS
		):
			config = session_config
		else:
			return false
	if int(config.get_value("race", "version", 0)) not in SESSION_VERSIONS:
		return false
	var saved_distance: float = float(config.get_value("race", "distance", -1))
	if saved_distance < 0 or not is_finite(saved_distance):
		return false
	var saved_track: String = str(config.get_value("race", "track_id", ""))
	var tracks = preload("res://scripts/games/kart_tracks.gd")
	var revisions = preload("res://scripts/games/kart_record_revision.gd")
	var saved_revision: String = str(config.get_value("race", "track_revision", ""))
	var saved_complete: bool = bool(config.get_value("race", "finished", false)) or bool(config.get_value("race", "completed_race", false))
	# A changed road cannot inherit its old position. A handling-only revision
	# can resume the same road; ghost_valid below excludes mixed-version times.
	# Completed results retain their original identity and outstanding reward.
	if not revisions.can_resume(saved_revision, tracks.definition(saved_track), saved_complete):
		return false
	spatial_flight = {}
	precision_kicker = {}
	airborne = false
	vertical_speed = 0.0
	air_time = 0.0
	loop_state.active = false
	_track_pass_owner = str(config.get_value("race", "track_pass_owner", ""))
	RIVAL_FLIGHT.clear(self)
	_session_handed_off = false
	var keys: Array[String] = [
		"distance", "result_id", "checkpoint_index", "lane", "speed", "countdown", "elapsed", "boost_time", "boosts",
		"collected", "difficulty", "mode", "track_id", "selected_driver", "selected_kart",
		"player_heading", "previous_road_distance", "cup_index",
		"pending_cup_next", "finished", "completed_race", "result_payload", "arena_scores", "item", "shield_time",
		"reset_count", "setup_snapshot"
	]
	for key in keys:
		set(key, config.get_value("race", key, get(key)))
	if _track_pass_owner != track_pass.child_key.sha256_text():
		result_payload.erase("trackPass")
	# Explicit typed write: a generic set() must not leave the _ready identity.
	result_id = str(config.get_value("race", "result_id", result_id))
	for key in [
		"opponent_distances", "opponent_lanes", "cup_points", "cup_results",
		"arena_pickup_timers", "opponent_scores", "opponent_targets", "opponent_headings"
	]:
		var target: Array = get(key)
		target.assign(config.get_value("race", key, target))
	_restore_item_continuity(config)
	if int(config.get_value("race", "version", 0)) < 3:
		checkpoint_index = clampi(int(distance / (track_length / 8.0)), 0, TOTAL_LAPS * 8)
		player.transform = world.reset_transform(distance, lane)
		player_heading = _heading(distance)
		previous_road_distance = fposmod(distance, track_length)
	else:
		player.position = config.get_value("race", "player_position", player.position)
		var positions: Array = config.get_value("race", "opponent_positions", [])
		for i in range(mini(positions.size(), opponents.size())):
			opponents[i].position = positions[i]
	if is_instance_valid(battle):
		battle.restore_shots(config.get_value("race", "arena_shots", []))
	_restore_lap_timing(config)
	player.rotation.y = player_heading
	ghost_valid = false
	mode = _known_mode(mode)
	racing = countdown <= 0 and not completed_race
	# Sub-second restores still need their first active snapshot; later saves do not.
	save_timer = 0.0
	first_active_snapshot_pending = elapsed < 1.0 and not completed_race
	_update_vehicles(0)
	_update_camera(1, true)
	if finished:
		_show_result()
	return true


func _restore_lap_timing(config: ConfigFile) -> void:
	# -1 is an explicitly unmeasured current lap. It survives another save and
	# becomes known only at the next legitimate lap boundary. First-lap legacy
	# saves still have the known race start at zero.
	lap_times.clear()
	lap_started_at = 0.0 if checkpoint_index < 8 and not finished else -1.0
	if (
		not config.has_section_key("race", "lap_times")
		or not config.has_section_key("race", "lap_started_at")
	):
		return
	var saved_laps = config.get_value("race", "lap_times")
	var saved_start = config.get_value("race", "lap_started_at")
	if not saved_laps is Array or typeof(saved_start) not in [TYPE_INT, TYPE_FLOAT]:
		return
	var start: float = float(saved_start)
	if (
		not is_finite(elapsed)
		or elapsed < 0.0
		or not is_finite(start)
		or (start < 0.0 and start != -1.0)
		or start > elapsed
	):
		return
	var completed_laps: int = checkpoint_index / 8
	var partial_finish: bool = finished and mode in ["training", "arena"]
	if saved_laps.size() > completed_laps + int(partial_finish):
		return
	var restored: Array[float] = []
	var total: float = 0.0
	for interval in saved_laps:
		if (
			typeof(interval) not in [TYPE_INT, TYPE_FLOAT]
			or not is_finite(float(interval))
			or float(interval) <= 0.0
		):
			return
		var seconds: float = float(interval)
		total += seconds
		restored.append(seconds)
	var valid: bool = total <= elapsed + 0.001
	if start >= 0.0:
		valid = valid and (completed_laps == 0 or start > 0.0)
		if partial_finish and restored.size() == completed_laps + 1:
			valid = (
				valid
				and absf(total - elapsed) <= 0.001
				and absf(total - restored[-1] - start) <= 0.001
			)
		else:
			valid = valid and total <= start + 0.001
			if restored.size() == completed_laps:
				valid = valid and absf(total - start) <= 0.001
	if not valid:
		return
	lap_times.assign(restored)
	lap_started_at = start


func _sync_item_box_visibility() -> void:
	var lap: int = int(distance / track_length)
	for i in range(item_boxes.size()):
		item_boxes[i].visible = not item_box_collected.has(lap * item_boxes.size() + i)
	for i in range(catalog_boxes.size()):
		catalog_boxes[i].visible = not catalog_box_collected.has(lap * catalog_boxes.size() + i)


func _restore_item_continuity(config: ConfigFile) -> void:
	item_box_collected.clear()
	var saved_pickups = config.get_value("race", "item_box_collected", {})
	if saved_pickups is Dictionary:
		for key in saved_pickups:
			if (
				typeof(key) == TYPE_INT and key >= 0
				and typeof(saved_pickups[key]) == TYPE_BOOL and saved_pickups[key]
			):
				item_box_collected[key] = true
	catalog_box_collected.clear()
	var saved_boxes = config.get_value("race", "catalog_box_collected", {})
	if saved_boxes is Dictionary:
		for key in saved_boxes:
			if typeof(key) == TYPE_INT and key >= 0 and typeof(saved_boxes[key]) == TYPE_BOOL and saved_boxes[key]:
				var index: int = key
				if int(config.get_value("race", "prism_layout", 1)) == 1 and not previous_catalog_indices.is_empty():
					@warning_ignore("integer_division")
					var lap: int = index / previous_catalog_indices.size()
					index = lap * catalog_boxes.size() + previous_catalog_indices[index % previous_catalog_indices.size()]
				catalog_box_collected[index] = true
	rival_catalog_collected.clear()
	var rival_pickups = config.get_value("race", "rival_catalog_collected", {})
	if rival_pickups is Dictionary:
		rival_catalog_collected.assign(rival_pickups)
	_sync_item_box_visibility()
	var saved_items = config.get_value("race", "opponent_items", [])
	for i in range(opponents.size()):
		var saved_item: String = ""
		if saved_items is Array and i < saved_items.size() and saved_items[i] is String:
			saved_item = saved_items[i]
		opponent_items[i] = saved_item if ITEM_CATALOG.has(saved_item) else ""
	if not item.is_empty() and not ITEM_CATALOG.has(item):
		item = ""
	var saved_charges = config.get_value("race", "item_charges", 0)
	var max_charges: int = maxi(1, int(ITEM_CATALOG.entry(item).get("charges", 1)))
	item_charges = 0 if item.is_empty() else clampi(int(saved_charges) if typeof(saved_charges) in [TYPE_INT, TYPE_FLOAT] else 1, 1, max_charges)
	if is_instance_valid(item_ext):
		item_ext.restore_state(config.get_value("race", "item_ext", {}))
	# A resumed race never starts armed: pods unfold again and wait for the first tap.
	rocket_phase = ""
	item_roulette_time = 0.0
	star_compass.clear()
	# Eine laufende Ziehung läuft mit demselben Ergebnis weiter (nie neu gezogen).
	var saved_roulette = config.get_value("race", "item_roulette_time", 0.0)
	var roulette_saved: bool = typeof(saved_roulette) in [TYPE_INT, TYPE_FLOAT]
	if not item.is_empty() and roulette_saved and float(saved_roulette) > 0.0:
		star_compass.start(item, reduced_motion, Vector3.ZERO)
		item_roulette_time = clampf(float(saved_roulette), 0.0, star_compass.total)
	_sync_player_rocket_phase()
	for key in RIVAL_SESSION_TIMERS:
		var timers: Array = get(key)
		var saved_timers = config.get_value("race", key, [])
		for i in range(opponents.size()):
			var seconds: float = 0.0
			if saved_timers is Array and i < saved_timers.size():
				var value = saved_timers[i]
				if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)):
					seconds = clampf(float(value), 0.0, float(RIVAL_SESSION_TIMERS[key]))
			timers[i] = seconds
	for i in range(opponent_item_fx.size()):
		_sync_rival_item_fx(i)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not is_instance_valid(modal):
			return
		if is_instance_valid(intro):
			# Back stays owned by the opening through the final crossfade.
			# The same six playback seconds gate applies before leaving.
			if not intro.leaving:
				intro.leave()
			return
		if menu_active:
			_menu_back()
		elif finished or paused:
			_return_to_world()
		else:
			_pause()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if is_instance_valid(kart_audio):
			kart_audio.stop_motors()
		if is_instance_valid(modal) and not finished:
			_pause()


func _exit_tree() -> void:
	if MobileRuntime.safe_area_changed.is_connected(_on_viewport_size_changed):
		MobileRuntime.safe_area_changed.disconnect(_on_viewport_size_changed)
	if get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.disconnect(_on_viewport_size_changed)
	get_tree().auto_accept_quit = previous_auto_accept_quit
	get_tree().quit_on_go_back = previous_quit_on_go_back
	if is_instance_valid(kart_audio):
		kart_audio.stop_motors()
	_save_session()
	get_window().content_scale_size = previous_scale
	if OS.has_feature("android") or OS.has_feature("ios"):
		DisplayServer.screen_set_orientation(previous_orientation)
	elif DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		get_window().size = previous_size


func _material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = color.to_html() + str(metallic)
	if materials.has(key):
		return materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mat.metallic = metallic
	materials[key] = mat
	return mat


func _gem_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = [
		Vector3(0, 0.5, 0),
		Vector3(0, -0.5, 0),
		Vector3(0.35, 0, 0),
		Vector3(0, 0, 0.35),
		Vector3(-0.35, 0, 0),
		Vector3(0, 0, -0.35)
	]
	for ring in range(4):
		var a: int = 2 + ring
		var b: int = 2 + (ring + 1) % 4
		for index in [0, b, a, 1, a, b]:
			tool.add_vertex(points[index])
	tool.generate_normals()
	return tool.commit()


func _glow_material(color: Color, energy: float = 1.2) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.35
	return material


## Build one chevron arm from a track frame. The arm always converges toward
## local travel (-basis.z), so visual boost arrows cannot silently point backwards.
static func _chevron_arm_geometry(track_basis: Basis, side: float) -> Dictionary:
	var forward := (-track_basis.z).normalized()
	var right := track_basis.x.normalized()
	var up := track_basis.y.normalized()
	var tip := forward * 0.38
	var tail := -forward * 0.42 + right * side * 0.72
	var direction := (tip - tail).normalized()
	var local_z := direction.cross(up).normalized()
	return {
		"basis": Basis(direction, up, local_z),
		"offset": (tip + tail) * 0.5,
		"direction": direction,
		"forward": forward,
	}


## Turbo pad (reference k03): dark plate, three glowing chevrons, orange side lights.
## It covers exactly the boost zone checked in _track_events.
## Fraction-placed elements avoid LUMO passages and Strecken-2.0 jumps (ramps, gaps).
func _clear_at(distance_on_track: float) -> float:
	var at := THRILLS.clear_distance(world, PASSAGES.clear_distance(world, distance_on_track))
	if REFERENCE_RULES.applies(world):
		for zone: Dictionary in WORLD.REFERENCES.reserved_ranges(track_id):
			if at >= float(zone.start) and at <= float(zone.end):
				at = fposmod(float(zone.end) + 14.0, track_length)
	return WINDWERK_TRIALS.clear_distance(at, world.action.trials) if is_instance_valid(windwerk_trials) else at


func _turbo_pad(distance_on_track: float) -> void:
	var basis: Basis = world.frame(distance_on_track + 1.1)
	var centre: Vector3 = _track_position(distance_on_track + 1.1, 0) + basis.y * 0.035
	var plate := _box(race_root, centre, Vector3(4.4, 0.04, 2.6), Color("142a6e"))
	plate.basis = basis
	var cyan := _glow_material(Color("4fe6ff"), 1.6)
	var orange := _glow_material(Color("ff9a3c"), 1.4)
	for side in [-1.0, 1.0]:
		var bar_at: Vector3 = centre + basis.x * side * 2.15 + basis.y * 0.02
		var bar := _box(race_root, bar_at, Vector3(0.18, 0.05, 2.6), Color("ff9a3c"))
		bar.basis = basis
		bar.material_override = orange
	var travel := (-basis.z).normalized()
	for chevron in range(3):
		var anchor: Vector3 = centre + travel * (0.85 - chevron * 0.75) + basis.y * 0.03
		for arm in [-1.0, 1.0]:
			var geometry: Dictionary = _chevron_arm_geometry(basis, arm)
			var piece_at: Vector3 = anchor + geometry.offset
			var piece := _box(race_root, piece_at, Vector3(1.3, 0.04, 0.2), Color("4fe6ff"))
			piece.basis = geometry.basis
			piece.material_override = cyan


static func _item_pool_for_place(_place: int) -> Array[String]:
	# Historical API retained for save and test compatibility. Former rank-
	# dependent lottery cannot be invoked in the new skill-only race system.
	return ["boost"]


func _roll_item_for_place(_place: int) -> String:
	# Never infer an item from the race position. Real ring items are awarded
	# only by RESONANCE.award from line, speed and drift.
	return "boost"


## Surprise item boxes draw from the data-driven catalogue (assets/kart/items/kart_items.json).
## Skill resonance rings keep their deterministic award.
func _roll_catalog_item(place: int, progress: float = -INF, for_player: bool = true) -> String:
	# Data-driven odds from assets/kart/items/kart_items.json; the legacy three-item
	# pool stays as a safe fallback if the catalog cannot be read.
	var rolled: String = ITEM_CATALOG.roll(
		place, rng, _catch_up_amount(place, distance if progress == -INF else progress), for_player
	)
	if not rolled.is_empty():
		return rolled
	var pool: Array[String] = _item_pool_for_place(place)
	return pool[rng.randi_range(0, pool.size() - 1)]


func _item_box(distance_on_track: float, lateral: float) -> void:
	var basis: Basis = world.frame(distance_on_track)
	var transform := Transform3D(
		basis, _track_position(distance_on_track, lateral) + basis.y * 1.9
	)
	var node: Node3D = RESONANCE.build_ring(race_root, transform)
	item_boxes.append(node)
	item_box_distances.append(distance_on_track)
	item_box_laterals.append(lateral)


func _boost_ring(distance_on_track: float, lateral: float) -> void:
	var ring: Node3D = BOOST_RING_SCENE.instantiate()
	ring.name = "BoostRing"
	race_root.add_child(ring)
	ring.global_transform = Transform3D(world.frame(distance_on_track), _track_position(distance_on_track, lateral))


func _mesh(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = position
	node.material_override = _material(color)
	parent.add_child(node)
	return node


func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		boxes[size] = mesh
	var box: BoxMesh = boxes[size]
	return _mesh(parent, box, position, color)


func _ball(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if sphere_mesh == null:
		sphere_mesh = SphereMesh.new()
		sphere_mesh.radius = 1.0
		sphere_mesh.height = 2.0
		sphere_mesh.radial_segments = 24
		sphere_mesh.rings = 12
	var node := _mesh(parent, sphere_mesh, position, color)
	node.scale = size
	return node


func _build_engine_sound() -> void:
	kart_audio = KART_AUDIO.new()
	add_child(kart_audio)
	kart_audio.set_muted(muted or not host_sound_enabled)
	kart_audio.set_volumes(music_volume, effects_volume)
	engine_player = kart_audio.player_motor.body
	_update_audio()


func _update_audio() -> void:
	if is_instance_valid(kart_audio):
		kart_audio.set_muted(muted or not host_sound_enabled)
		kart_audio.set_paused(paused)
		kart_audio.update_motors(self, 0.0)


## Lautstärkezeile im Pausenmenü: große Schieberegler (10 %-Schritte), sofort hörbar.
func _volume_row(title: String, value: float, on_change: Callable) -> Control:
	# Untereinander statt nebeneinander: bleibt auch im schmalen Hochformat innerhalb der Pause.
	var row := VBoxContainer.new()
	row.name = "Volume" + title
	row.add_theme_constant_override("separation", 2)
	var label := _label(title, 20)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 10
	slider.value = roundf(value * 100.0)
	slider.custom_minimum_size = Vector2(0, 48)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.tooltip_text = title + "-Lautstärke"
	slider.value_changed.connect(func(v: float):
		on_change.call(v / 100.0)
		_save_preferences())
	row.add_child(slider)
	return row


func _apply_volumes() -> void:
	if is_instance_valid(kart_audio):
		kart_audio.set_volumes(music_volume, effects_volume)


func _sound_effect(kind: String, pitch: float = 1.0) -> void:
	if reduced_motion and kind in ["rocket_hit", "thunder_strike", "whirl_hit", "magnet_pull"]:
		return
	if is_instance_valid(kart_audio):
		kart_audio.effect(kind, pitch)


# --- Arcade gameplay layer (Lumo-Kart items, spins, slipstream, tricks, combos) ---

const RIVAL_DISPLAY_NAMES: Dictionary = {
	"otter": "Otter", "rabbit": "Hase", "badger": "Dachs", "cat": "Katze", "fox": "Fuchs",
	"lion": "Löwe", "owl": "Eule", "squirrel": "Eichhörnchen", "turtle": "Schildkröte", "frog": "Frosch",
}
var player_spin_total: float = 1.0
var opponent_spin_totals: Array[float] = []
var _player_base_basis := Basis.IDENTITY
var _player_spun_basis := Basis.IDENTITY
var _player_spin_applied: bool = false
var _flash_layer: CanvasLayer


func _build_gameplay_layer() -> void:
	item_runtime = ITEM_RUNTIME.new()
	item_runtime.name = "KartItemRuntime"
	item_runtime.reduced_motion = reduced_motion
	race_root.add_child(item_runtime)
	if mode != "arena" and is_instance_valid(world):
		item_runtime.setup(track_length, WORLD.WALL_LATERAL, _frame_at)
	item_ext = ITEM_EXT.new()  # Hook items-neu
	race_root.add_child(item_ext)
	item_ext.setup(self)
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "KartFlashLayer"
	_flash_layer.layer = 1
	race_root.add_child(_flash_layer)
	fx = FX_DIRECTOR.new()
	fx.name = "KartFxDirector"
	race_root.add_child(fx)
	fx.setup(_flash_layer, graphics_profile, reduced_motion)
	fx.sound_hook.connect(_on_fx_sound)
	rocket_flight = ROCKET_FLIGHT.new()
	race_root.add_child(rocket_flight)
	rocket_flight.setup(self, graphics_profile, reduced_motion)
	frame_smoother = FRAME_SMOOTHER.new()
	frame_smoother.nodes_provider = _smoothed_nodes
	frame_smoother.offset_provider = _display_offset  # Hook items-neu (vorher rocket_flight.offset_for)
	race_root.add_child(frame_smoother)
	item_status_fx = ITEM_STATUS_FX.new()
	item_status_fx.low_detail = graphics_profile == "low"
	player.add_child(item_status_fx)
	opponent_spin_totals.clear()
	for i in range(opponents.size()):
		opponent_spin_totals.append(1.0)
		opponent_previous_positions[i] = opponents[i].global_position
	player_previous_position = player.global_position
	# Track scenes may place their own LumoKartItemBox / BoostRing / BoostPad nodes.
	for node in get_tree().get_nodes_in_group(TRIGGER_GROUP):
		if not race_root.is_ancestor_of(node) or node in item_boxes:
			continue
		if node in catalog_boxes:
			continue
		if str(node.get("trigger_kind")) == "item_box" and mode != "arena":
			node.managed = true
			var sampled_box: Dictionary = world.sample_road(node.global_position, 0.0)
			previous_catalog_indices.append(catalog_boxes.size())
			catalog_boxes.append(node)
			catalog_box_distances.append(float(sampled_box.distance))
			catalog_box_laterals.append(float(sampled_box.lateral))
		else:
			track_triggers.append(node)
	_build_item_experience()


## Was der Bild-Glätter zwischen zwei Physiktakten weich zeigt: nur während des Rennens.
func _smoothed_nodes() -> Array:
	if menu_active or not racing or finished:
		return []
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return []
	var nodes: Array = [camera, player]
	nodes.append_array(opponents)
	if is_instance_valid(item_runtime):
		for entry in item_runtime.projectiles + item_runtime.traps:
			if is_instance_valid(entry.node):
				nodes.append(entry.node)
	return nodes


## Anzeige-Versatz für den Bild-Glätter: Raketen-Wirbel + Anhebung der Schwerkraft-Welle.
func _display_offset(node: Node3D) -> Variant:  # Hook items-neu
	var offset: Variant = rocket_flight.offset_for(node) if is_instance_valid(rocket_flight) else null
	if is_instance_valid(item_ext):
		var lift: Variant = item_ext.offset_for(node)
		if lift is Transform3D:
			offset = (offset as Transform3D) * lift if offset is Transform3D else lift
	return offset


func _frame_at(progress: float, lateral: float) -> Transform3D:
	return Transform3D(world.frame(progress), _track_position(progress, lateral))


func _reset_gameplay_layer() -> void:
	item_charges = 0
	player_spin_time = 0.0
	player_spin_total = 1.0
	magnet_time = 0.0
	aurora_time = 0.0
	slipstream_charge = 0.0
	slipstream_ready_leader = -1
	combo = 0
	last_boost_source_at = -100.0
	trigger_cooldowns.clear()
	_player_spin_applied = false
	for i in range(opponent_spin_times.size()):
		opponent_spin_times[i] = 0.0
		opponent_aurora_times[i] = 0.0
	if is_instance_valid(item_runtime):
		item_runtime.clear()
	if is_instance_valid(item_ext):
		item_ext.clear()
	if is_instance_valid(rocket_flight):
		rocket_flight.clear()
	_reset_item_experience()
	gameplay_stats = {
		"items_used": 0, "rival_items_used": 0, "player_hits_taken": 0, "player_hits_scored": 0,
		"blocked": 0, "intercepted": 0, "slipstreams": 0, "tricks": 0, "rings": 0, "max_combo": 0,
		"boost_sources": {},
	}


func _on_fx_sound(_event_id: String, fallback: String) -> void:
	_sound_effect(fallback)


func _fx(event_id: String, at: Vector3, strength: float = 1.0) -> void:
	if is_instance_valid(fx):
		if event_id == "rocket_hit" and is_instance_valid(world):
			var road: Dictionary = world.sample_road(at)
			var ground := Transform3D(road.basis, road.position + (road.basis as Basis).y * 0.09)
			fx.trigger(event_id, at, strength, ground)
		else:
			fx.trigger(event_id, at, strength)


func _stat(key: String, amount: int = 1) -> void:
	if gameplay_stats.is_empty():
		_reset_gameplay_layer()
	gameplay_stats[key] = int(gameplay_stats.get(key, 0)) + amount


func _rival_name(index: int) -> String:
	if index < 0 or index >= opponents.size():
		return "Ein Rivale"
	return str(RIVAL_DISPLAY_NAMES.get(str(opponents[index].animal), "Ein Rivale"))


func _leader_progress() -> float:
	var best: float = distance
	for value in opponent_distances.slice(0, opponents.size()):
		best = maxf(best, value)
	return best


func _catch_up_amount(place: int, progress: float) -> float:
	if place < 3 or opponents.is_empty():
		return 0.0
	return RACE_RULES.gap_ratio(_leader_progress() - progress)


func _gem_pickup_radius() -> float:
	return 6.0 if magnet_time > 0.0 else 1.75


## Player top-speed factor from spins, Nordlicht, magnet tow and the catch-up help.
func _gameplay_speed_factor() -> float:
	var factor: float = 1.0
	if player_spin_time > 0.0:
		factor *= 0.3
	if aurora_time > 0.0:
		factor *= 1.22
	elif magnet_time > 0.0:
		factor *= 1.06
	if mode in ["race", "cup"] and not opponents.is_empty():
		factor *= RACE_RULES.player_catch_up(_leader_progress() - distance, difficulty)
	if is_instance_valid(item_ext):
		factor *= item_ext.speed_factor(-1)
	return factor


func _rival_gameplay_factor(index: int) -> float:
	var factor: float = 1.0
	if index < opponent_spin_times.size() and opponent_spin_times[index] > 0.0:
		factor *= 0.25
	if index < opponent_aurora_times.size() and opponent_aurora_times[index] > 0.0:
		factor *= 1.2
	if mode in ["race", "cup"] and index < opponent_distances.size():
		factor *= RACE_RULES.rival_rubber_band(opponent_distances[index] - distance, difficulty)
	if is_instance_valid(item_ext):
		factor *= item_ext.speed_factor(index)
	return factor


func _racers() -> Array:
	var result: Array = [{
		"key": -1, "progress": distance, "lateral": lane,
		"protected": shield_time > 0.0 or aurora_time > 0.0,
	}]
	for i in range(opponents.size()):
		result.append({
			"key": i, "progress": opponent_distances[i], "lateral": opponent_lanes[i],
			"protected": opponent_shield_times[i] > 0.0 or opponent_aurora_times[i] > 0.0,
		})
	return result


## Closest racer ahead of / behind `key` in race progress.
func _neighbour(key: int, ahead: bool) -> Dictionary:
	var own: float = distance if key < 0 else opponent_distances[key]
	var own_lane: float = lane if key < 0 else opponent_lanes[key]
	var best := {"key": -99, "gap": INF, "lateral": 0.0}
	for racer in _racers():
		if int(racer.key) == key:
			continue
		var gap: float = (float(racer.progress) - own) * (1.0 if ahead else -1.0)
		if gap > 0.5 and gap < float(best.gap):
			best = {"key": int(racer.key), "gap": gap, "lateral": float(racer.lateral) - own_lane}
	return best


func _rival_threatened(index: int) -> bool:
	if not is_instance_valid(item_runtime) or index >= opponent_distances.size():
		return false
	return item_runtime.incoming_for(index, opponent_distances[index]) < 1.2 or (
		is_instance_valid(item_ext) and item_ext.incoming_for(index) < 1.2
	)


func _grant_item(id: String) -> void:
	# Ein direkt vergebenes Item beendet eine laufende Kompass-Darstellung (sonst würde der
	# nächste Tipp nur die alte Ziehung überspringen).
	item_roulette_time = 0.0
	star_compass.clear()
	item = id
	item_charges = maxi(1, int(ITEM_CATALOG.entry(id).get("charges", 1)))
	rocket_phase = ""
	_sync_player_rocket_phase()


func _consume_item() -> void:
	item_charges = maxi(1, item_charges) - 1
	if item_charges <= 0:
		item = ""
		item_charges = 0
	_stat("items_used")
	_sync_player_rocket_phase()


func _use_catalog_item() -> void:
	var id: String = item
	var row: Dictionary = ITEM_CATALOG.entry(id)
	if row.is_empty():
		item = ""
		item_charges = 0
		return
	var at: Vector3 = player.global_position + Vector3.UP * 0.8
	var behaviour: String = str(row.behaviour)
	if mode == "arena" and behaviour in ["homing_projectile", "bouncing_projectile", "dropped_trap"]:
		behaviour = "boost"
	match behaviour:
		"boost":
			boost_time = maxf(boost_time, _boost_for(float(row.get("seconds", 1.6))))
			var left: int = item_charges - 1
			message.text = "%s! Noch %d×" % [row.name, left] if left > 0 else "%s!" % row.name
			_award_boost("boost_pad", 0.0, "")
		"homing_projectile":
			var target: Dictionary = _neighbour(-1, true)
			item_runtime.fire_homing(id, -1, distance, lane, int(target.key))
			message.text = (
				"Sternrakete fliegt zu %s!" % _rival_name(int(target.key))
				if int(target.key) >= 0 else "Sternrakete fliegt voraus!"
			)
			_fx("rocket_launch", at)
		"bouncing_projectile":
			item_runtime.fire_bouncing(id, -1, distance, lane, clampf(steering, -1.0, 1.0) * 6.0)
			message.text = "Funkenkugel – sie prallt von den Banden ab!"
			_fx("rocket_launch", at, 0.6)
		"dropped_trap":
			item_runtime.drop_trap(id, -1, distance, lane)
			message.text = "Blubberblase liegt hinter dir – sie fängt auch Raketen!"
			_fx("bubble_drop", _track_position(distance - 2.2, lane) + Vector3.UP * 0.8, 0.7)
		"magnet":
			magnet_time = float(row.get("seconds", 4.0))
			item_ext.arm_magnet(-1, magnet_time)
			message.text = "Sternmagnet: Sterne fliegen zu dir, Windschatten zieht stärker!"
			_fx("magnet", at)
		"aurora":
			aurora_time = float(row.get("seconds", 4.5))
			shield_time = maxf(shield_time, aurora_time)
			boost_time = maxf(boost_time, _boost_for(aurora_time * 0.5))
			message.text = "Nordlicht-Lauf! Du leuchtest und bist geschützt."
			_fx("aurora", at)
		_:
			# Hook items-neu: neue Verhalten; false = Item bleibt (z. B. kein sicheres Ziel).
			if not ITEM_EXT.handles(behaviour) or not is_instance_valid(item_ext) or not item_ext.player_use(id, row):
				return
	_consume_item()


func _rival_use_catalog_item(index: int, local_gap: Vector3) -> void:
	var id: String = opponent_items[index]
	if not ITEM_CATALOG.has(id):
		opponent_items[index] = ""
		return
	if id == ROCKET_ID:
		# Sternraketen: hold, lock on (with a warning for the player), then fire pairs.
		return
	var behaviour: String = ITEM_CATALOG.behaviour(id)
	var ahead: Dictionary = _neighbour(index, true)
	var behind: Dictionary = _neighbour(index, false)
	var context := {
		"ahead_gap": ahead.gap, "ahead_lateral": ahead.lateral, "behind_gap": behind.gap,
		"threatened": _rival_threatened(index), "player_near": local_gap.length(),
		"place": _opponent_place(index),
	}
	if ITEM_EXT.handles(behaviour):  # Hook items-neu
		if not is_instance_valid(item_ext) or not item_ext.rival_use(index, id, context):
			return
	elif not RACE_RULES.rival_should_use(id, behaviour, context):
		return
	var progress: float = opponent_distances[index]
	var rival_lane: float = opponent_lanes[index]
	match behaviour:
		"boost":
			opponent_boost_times[index] = 2.2
		"homing_projectile":
			if not is_instance_valid(item_runtime) or not item_runtime.fire_homing(id, index, progress, rival_lane, int(ahead.key)):
				return
			if int(ahead.key) == -1:
				message.text = "Achtung: Sternrakete von %s! Schild oder Blubberblase hilft." % _rival_name(index)
			_fx("rocket_launch", opponents[index].global_position + Vector3.UP * 0.8, 0.5)
		"bouncing_projectile":
			if not is_instance_valid(item_runtime) or not item_runtime.fire_bouncing(id, index, progress, rival_lane, 0.0):
				return
		"dropped_trap":
			if not is_instance_valid(item_runtime):
				return
			item_runtime.drop_trap(id, index, progress, rival_lane)
		"magnet":
			ITEM_STATUS_FX.show_rival_magnet(opponents[index], graphics_profile, ITEM_CATALOG.number(id, "seconds", 4.0))
			opponent_boost_times[index] = 1.5
			item_ext.arm_magnet(index, ITEM_CATALOG.number(id, "seconds", 4.0))
		"aurora":
			var seconds: float = ITEM_CATALOG.number(id, "seconds", 4.5)
			opponent_aurora_times[index] = seconds
			opponent_shield_times[index] = maxf(opponent_shield_times[index], minf(seconds, 5.0))
		_:
			if not ITEM_EXT.handles(behaviour):
				return
	opponent_items[index] = ""
	opponent_item_cooldowns[index] = 1.8
	_stat("rival_items_used")


func _update_gameplay_layer(delta: float) -> void:
	player_spin_time = maxf(0.0, player_spin_time - delta)
	magnet_time = maxf(0.0, magnet_time - delta)
	aurora_time = maxf(0.0, aurora_time - delta)
	for i in range(opponent_spin_times.size()):
		opponent_spin_times[i] = maxf(0.0, opponent_spin_times[i] - delta)
		opponent_aurora_times[i] = maxf(0.0, opponent_aurora_times[i] - delta)
	if is_instance_valid(item_runtime) and item_runtime.placer.is_valid():
		for event in item_runtime.step(delta, _racers()):
			_apply_item_event(event)
	if is_instance_valid(item_ext):
		item_ext.tick(delta)
	if is_instance_valid(rocket_flight):
		rocket_flight.tick(delta)
	_update_item_feedback(delta)
	_update_slipstream(delta)
	_update_track_triggers()
	_update_aurora_contacts()
	_update_item_experience(delta)
	_apply_spin_visuals()
	player_previous_position = player.global_position
	for i in range(opponents.size()):
		opponent_previous_positions[i] = opponents[i].global_position


## Kleine Item-Rückmeldungen ohne Spielwirkung (Bande, Blase, Laufzeit-Ring, Ende).
func _update_item_feedback(delta: float) -> void:
	for rival in opponents:
		var field = rival.get_node_or_null("KartItemStatusFx")
		if field != null and (field.rival_seconds > 0.0 or field.magnet_ring.visible):
			field.reduced_motion = reduced_motion
			field.rival_seconds = maxf(0, field.rival_seconds - delta)
			field.advance(delta, field.rival_seconds, ITEM_CATALOG.number("star_magnet", "seconds", 4.0), 0.0, 1.0)
	if is_instance_valid(item_runtime):
		for cue in item_runtime.take_feedback():
			var at: Vector3 = cue.get("position", Vector3.ZERO)
			if at != Vector3.ZERO:
				_fx("spark_bounce" if str(cue.kind) == "wall_bounce" else "bubble_pop", at, 0.6)
	if is_instance_valid(item_status_fx):
		item_status_fx.reduced_motion = reduced_motion
		var magnet_before: bool = item_status_fx.magnet_ring.visible
		var aurora_before: bool = item_status_fx.aurora_ring.visible
		item_status_fx.advance(
			delta, magnet_time, ITEM_CATALOG.number("star_magnet", "seconds", 4.0),
			aurora_time, ITEM_CATALOG.number("aurora", "seconds", 4.5)
		)
		if (magnet_before and magnet_time <= 0.0) or (aurora_before and aurora_time <= 0.0):
			_fx("item_end", player.global_position + Vector3.UP * 0.7, 0.5)


func _spin_player(seconds: float, rocket: bool = false) -> void:
	player.set_meta("rocket_roll", rocket)
	player_spin_time = seconds
	player_spin_total = maxf(0.1, seconds)
	speed *= 0.6
	hit_timer = maxf(hit_timer, 0.3)
	_stat("player_hits_taken")


func _spin_rival(index: int, seconds: float, rocket: bool = false) -> void:
	opponents[index].set_meta("rocket_roll", rocket)
	opponent_spin_times[index] = seconds
	opponent_spin_totals[index] = maxf(0.1, seconds)


func _apply_item_event(event: Dictionary) -> void:
	var target: int = int(event.target)
	var source: int = int(event.get("source", -99))
	var at: Vector3 = event.get("position", Vector3.ZERO)
	var rocket: bool = str(event.get("item", "")) == ROCKET_ID
	if is_instance_valid(rocket_flight) and str(event.type) != "hit":
		rocket_flight.on_item_event(event, rocket)
	item_telemetry.note_event(str(event.type), event, elapsed)
	if str(event.type) == "intercepted":
		_stat("intercepted")
		_fx("blocked", at)
		if source == -1 or target == -1:
			message.text = "Die Blubberblase hat die Rakete gefangen!"
		return
	if str(event.type) == "expired":
		_fx("rocket_fizzle", at)
		if source == -1:
			message.text = "Daneben – die Sternraketen verpuffen."
		return
	if str(event.type) == "blocked":
		_stat("blocked")
		_fx("shield_deflect" if rocket else "blocked", at)
		if target == -1:
			if is_instance_valid(shield_visual) and shield_visual.has_method("impact"):
				shield_visual.impact(at)
			message.text = "Abgeprallt! Dein Sternenschild hält." if rocket else "Dein Schild hält – nichts passiert!"
			_popup("ABGEPRALLT!", player.global_position + Vector3.UP * 2.3, Color("1aa3c4"))
		elif target >= 0 and target < opponent_item_fx.size():
			opponent_item_fx[target].shield_impact(at)
			if source == -1:
				message.text = "%s hat einen Schild – abgeprallt!" % _rival_name(target)
				_popup("ABGEPRALLT!", opponents[target].global_position + Vector3.UP * 2.3, Color("1aa3c4"))
		return
	# Schonzeit: a racer who was just hit is not spun again straight away.
	var in_grace: bool = (
		player_grace_time > 0.0 if target == -1
		else (target >= 0 and target < opponent_grace_times.size() and opponent_grace_times[target] > 0.0)
	)
	if not in_grace and not rocket_fairness.hit_allowed(self, target):
		# Sturzstelle (Rampe, Brücke, offene Kante …): das Geschoss zerplatzt harmlos.
		in_grace = true
	if in_grace:
		item_telemetry.note_event("grace", event, elapsed)
		_fx("rocket_pop", at)
		return
	if rocket and is_instance_valid(rocket_flight):
		rocket_flight.on_item_event(event, true)
	var grace: float = float(_lock_rules().grace)
	if target == -1:
		_spin_player(minf(float(event.spin), 1.0) if rocket else float(event.spin), rocket)
		player_grace_time = grace
		# Das Kind selbst: milder Hüpfer, die Kamera bleibt ruhig (halbe Effektstärke).
		var hit_at: Vector3 = player.global_position + Vector3.UP * 0.8
		_fx("rocket_hit" if rocket else "hit_spin", hit_at, 0.45 if rocket else 1.0)
		if is_instance_valid(rocket_flight) and rocket:
			rocket_flight.start_tumble(-1, player_spin_total, true)
		message.text = "Huch, gedreht! Gleich geht's weiter."
		if source >= 0 and source < opponents.size():
			opponents[source].cheer_in_race(1.2)
	elif target >= 0 and target < opponents.size():
		_spin_rival(target, minf(float(event.spin), 1.1) if rocket else float(event.spin), rocket)
		if is_instance_valid(rocket_flight):
			rocket_flight.start_tumble(target, opponent_spin_totals[target], rocket)
		if target < opponent_grace_times.size():
			opponent_grace_times[target] = grace
		_fx("rocket_hit" if rocket else "hit_spin", opponents[target].global_position + Vector3.UP * 0.8, 0.6 if source != -1 else 1.0)
		if source == -1:
			_stat("player_hits_scored")
			var whirl: bool = rocket and not reduced_motion
			message.text = (
				"Treffer! %s wirbelt durch die Luft." if whirl else "Treffer! %s dreht sich im Kreis."
			) % _rival_name(target)
			_popup("TREFFER!", opponents[target].global_position + Vector3.UP * 2.4, Color("ff3b5c"))
			# Lumo cheers briefly (real rigged Lumo: its own celebrate clip).
			player.cheer_in_race(1.3)
			_cheer_timer = 1.3


func _update_slipstream(delta: float) -> void:
	if mode not in ["race", "cup"] or opponents.is_empty() or airborne:
		slipstream_charge = maxf(0.0, slipstream_charge - delta * 2.0)
		return
	var forward := Vector3(-sin(player_heading), 0.0, -cos(player_heading))
	var leader: int = -1
	for i in range(opponents.size()):
		if RACE_RULES.in_slipstream(player.global_position, forward, opponents[i].global_position, speed):
			leader = i
			break
	if leader < 0:
		slipstream_charge = maxf(0.0, slipstream_charge - delta * 2.0)
		slipstream_ready_leader = -1
		return
	slipstream_ready_leader = leader
	slipstream_charge += delta * (2.0 if magnet_time > 0.0 else 1.0)
	if slipstream_charge >= RACE_RULES.SLIPSTREAM_CHARGE_SECONDS:
		slipstream_charge = 0.0
		message.text = "Windschatten von %s – Schub!" % _rival_name(leader)
		_stat("slipstreams")
		_award_boost("slipstream", RACE_RULES.SLIPSTREAM_BOOST_SECONDS, "")


func _trigger_once(key: String, event_id: String, seconds: float = 0.0) -> bool:
	if float(trigger_cooldowns.get(key, -1.0)) > elapsed:
		return false
	trigger_cooldowns[key] = elapsed + 1.2
	_award_boost(event_id, seconds, "")
	return true


func _update_track_triggers() -> void:
	for trigger in track_triggers:
		if not is_instance_valid(trigger):
			continue
		var key: String = str(trigger.get_instance_id())
		match str(trigger.get("trigger_kind")):
			"boost_ring":
				# A jump of more than 6 m in one frame is a reset/restore teleport, not a pass.
				if player_previous_position.distance_to(player.global_position) < 6.0 and trigger.crossed(player_previous_position, player.global_position):
					if _trigger_once(key, "boost_ring", float(trigger.boost_seconds)):
						trigger.celebrate()
						_stat("rings")
						message.text = "Durch den Turbo-Ring!"
				for i in range(opponents.size()):
					if opponent_previous_positions[i].distance_to(opponents[i].global_position) < 6.0 and trigger.crossed(opponent_previous_positions[i], opponents[i].global_position):
						opponent_boost_times[i] = maxf(opponent_boost_times[i], 1.2)
			"boost_pad":
				if trigger.contains(player.global_position):
					_trigger_once(key, "boost_pad", float(trigger.boost_seconds))


func _award_boost(event_id: String, seconds: float, text: String) -> void:
	combo = RACE_RULES.next_combo(combo, elapsed - last_boost_source_at)
	last_boost_source_at = elapsed
	if seconds > 0.0:
		boost_time = maxf(boost_time, _boost_for(seconds))
	var sources: Dictionary = gameplay_stats.get("boost_sources", {})
	sources[event_id] = int(sources.get(event_id, 0)) + 1
	gameplay_stats["boost_sources"] = sources
	gameplay_stats["max_combo"] = maxi(int(gameplay_stats.get("max_combo", 0)), combo)
	var at: Vector3 = player.global_position + Vector3.UP * 0.6
	_fx(event_id, at)
	if combo >= 2:
		boost_time += RACE_RULES.combo_bonus(combo)
		message.text = "Turbo-Kette ×%d!" % combo
		_fx("combo", at, 0.6)
	elif not text.is_empty():
		message.text = text


func _update_aurora_contacts() -> void:
	if aurora_time <= 0.0:
		return
	for i in range(opponents.size()):
		var gap: Vector3 = opponents[i].global_position - player.global_position
		if gap.length() < 1.9 and opponent_spin_times[i] <= 0.0 and opponent_shield_times[i] <= 0.0:
			_spin_rival(i, ITEM_CATALOG.number("aurora", "spin_seconds", 1.0))
			_stat("player_hits_scored")
			_fx("hit_spin", opponents[i].global_position + Vector3.UP * 0.8, 0.6)


func _press_drift() -> void:
	# Holding DRIFT in the air starts the HEAD air-trick system (kart_air_trick.gd);
	# its landing reward feeds the combo chain.
	drifting = racing and not paused and not finished


## Friendly spin (two turns, easing out). Applied on top
## of the physics basis each physics frame, never accumulated.
func _apply_spin_visuals() -> void:
	if _player_spin_applied and player.basis.is_equal_approx(_player_spun_basis):
		player.basis = _player_base_basis
	_player_spin_applied = false
	var base: Basis = player.basis
	var spun: Basis = base
	if player_spin_time > 0.0 and not player.get_meta("rocket_roll", false):
		var t: float = 1.0 - player_spin_time / player_spin_total
		var turns: float = 0.25 if reduced_motion else 2.0
		var angle: float = TAU * turns * (1.0 - pow(1.0 - t, 2.0))
		spun = spun.rotated(base.y.normalized(), angle)
	if spun != base:
		_player_base_basis = base
		player.basis = spun.orthonormalized()
		_player_spun_basis = player.basis
		_player_spin_applied = true
	for i in range(opponents.size()):
		if opponent_spin_times[i] <= 0.0 or opponents[i].get_meta("rocket_roll", false):
			continue
		var rival_t: float = 1.0 - opponent_spin_times[i] / opponent_spin_totals[i]
		var rival_turns: float = 0.25 if reduced_motion else 2.0
		var rival_basis: Basis = opponents[i].basis
		opponents[i].basis = rival_basis.rotated(
			rival_basis.y.normalized(), TAU * rival_turns * (1.0 - pow(1.0 - rival_t, 2.0))
		).orthonormalized()


# --- Surprise item boxes (catalogue roll) beside the skill resonance rings ---


## Two calm lap fractions, as far as possible from rings, turbo fields, boost rings,
## story beats, jumps and the loop, so a box row never sits on a ramp.
func _catalog_box_fractions() -> Array[float]:
	var busy: Array[float] = []
	for entry in ADVENTURE_DRAMA.item_layout(track_id):
		busy.append(float(entry[0]))
	for fraction in ADVENTURE_DRAMA.turbo_fractions(track_id):
		busy.append(float(fraction))
	for entry in BOOST_RING_LAYOUT:
		busy.append(float(entry[0]))
	for beat in ADVENTURE_DRAMA.profile(track_id).get("beats", []):
		busy.append(float(beat[0]))
	var length: float = maxf(track_length, 1.0)
	for kicker in world.action.get("kickers", []) if world.action is Dictionary else []:
		for offset in [-30.0, 0.0, 30.0]:
			busy.append(fposmod(float(kicker.get("take_off", 0.0)) + offset, length) / length)
	if not world.loop_layout.is_empty():
		busy.append(fposmod(float(world.loop_layout.start), length) / length)
	var picks: Array[float] = []
	for _row in range(CATALOG_BOX_ROWS_PER_LAP):
		var best: float = -1.0
		var best_gap: float = -1.0
		for step in range(6, 95):
			var candidate: float = float(step) / 100.0
			var gap: float = 1.0
			for other in busy + picks:
				var d: float = absf(candidate - other)
				gap = minf(gap, minf(d, 1.0 - d))
			for other in picks:
				if absf(candidate - other) < 0.28:
					gap = -1.0
			if _road_width_at(candidate * length) < ROAD_WIDTH * 0.85:
				gap = -1.0
			if gap > best_gap:
				best_gap = gap
				best = candidate
		if best >= 0.0:
			picks.append(best)
	picks.sort()
	return picks


## Bereits platzierte Ringe und Turbofelder: Sammelzonen halten davon Abstand.
func _catalog_zone_occupied() -> Array:
	var occupied: Array = item_box_distances.duplicate()
	for entry in BOOST_RING_LAYOUT:
		occupied.append(_clear_at(float(entry[0]) * track_length))
	for fraction in ADVENTURE_DRAMA.turbo_fractions(track_id):
		occupied.append(_clear_at(float(fraction) * track_length))
	return occupied


func _catalog_box(distance_on_track: float, lateral: float) -> void:
	var basis: Basis = world.frame(distance_on_track)
	var node: Node3D = ITEM_BOX_SCENE.instantiate()
	node.name = "SurpriseItemBox"
	node.managed = true
	node.position = _track_position(distance_on_track, lateral) + basis.y * 1.05
	node.basis = basis
	race_root.add_child(node)
	node.set_presentation_profile(graphics_profile)
	catalog_boxes.append(node)
	catalog_box_distances.append(distance_on_track)
	catalog_box_laterals.append(lateral)


func _collect_catalog_boxes(lap: int) -> void:
	for i in range(catalog_boxes.size()):
		var key: int = lap * catalog_boxes.size() + i
		if catalog_box_collected.has(key) or not catalog_boxes[i].visible:
			continue
		if player.position.distance_to(catalog_boxes[i].position) > CATALOG_BOX_RADIUS:
			continue
		var box: Node3D = catalog_boxes[i]
		if not item.is_empty():
			# Like rivals, a child keeps the current item and may come back for the prism.
			if int(box.get_meta("last_full_lap", -1)) != lap:
				box.set_meta("last_full_lap", lap)
				item_telemetry.note_full(-1, lap, elapsed)
			continue
		catalog_box_collected[key] = true
		box.visible = false
		var prism_at := box.global_position
		_fx("item_box", prism_at)
		_grant_item_with_roulette(_roll_catalog_item(_place()), prism_at)
		MYSTERY_PRISM.shatter(race_root, prism_at, reduced_motion)
		item_telemetry.note_draw(-1, _place(), item, lap, elapsed)
		message.text = "Überraschung!"


func _rival_collect_catalog_box(index: int) -> void:
	var lap := floori(opponent_distances[index] / maxf(track_length, 1.0))
	for i in range(catalog_boxes.size()):
		if opponents[index].position.distance_to(catalog_boxes[i].position) <= CATALOG_BOX_RADIUS:
			var key := Vector3i(index, lap, i)
			if rival_catalog_collected.has(key):
				continue
			rival_catalog_collected[key] = true
			opponent_items[index] = _roll_catalog_item(_opponent_place(index), opponent_distances[index], false)
			item_telemetry.note_draw(
				index, _opponent_place(index), opponent_items[index],
				int(opponent_distances[index] / maxf(track_length, 1.0)), elapsed
			)
			opponent_item_cooldowns[index] = 1.8
			return


# --- Sternraketen, Zielerfassung und Sternenschild (item experience) ---------------------

## Lock-on per difficulty: cone half-angle (deg), range (m), seconds to a full lock.
## "Entdecken" (gemuetlich) is generous so a child locks on almost at once.
const LOCK_RULES: Dictionary = {
	"gemuetlich": {"cone": 38.0, "range": 85.0, "lock": 0.45, "rival_lock": 2.2, "rival_hold": 7.0, "rival_salvo_gap": 7.0, "grace": 3.5},
	"flott": {"cone": 28.0, "range": 65.0, "lock": 0.7, "rival_lock": 1.5, "rival_hold": 3.5, "rival_salvo_gap": 4.0, "grace": 2.6},
	"pro": {"cone": 22.0, "range": 55.0, "lock": 0.9, "rival_lock": 1.1, "rival_hold": 1.8, "rival_salvo_gap": 2.5, "grace": 2.0},
}
const ROCKET_ID := "star_rocket"
const ROULETTE_SECONDS: float = STAR_COMPASS.STANDARD_SECONDS
const ITEM_HINTS_PATH := "user://kart_item_hints.cfg"
## Lock counts as "good enough" for homing from this progress on.
const LOCK_HOMING_THRESHOLD: float = 0.5

var rocket_phase: String = ""
var lock_target: int = -99
var lock_progress: float = 0.0
var player_grace_time: float = 0.0
var opponent_grace_times: Array[float] = []
var opponent_lock_times: Array[float] = []
var opponent_lock_targets: Array[int] = []
var opponent_rocket_hold: Array[float] = []
var opponent_pods: Array = []
var item_roulette_time: float = 0.0
var item_hint: String = ""
var item_hint_time: float = 0.0
var item_hints_seen: Dictionary = {}
var player_pods: Node3D
var item_hud: Control
var item_slot: Control
var player_warning: float = 0.0
var _lock_beep_timer: float = 0.0
var _warning_tone_timer: float = 0.0
var _lock_announced: bool = false
var _cheer_timer: float = 0.0
## After a salvo the sight rests briefly, so the flight stays the centre of attention.
var lock_rearm_time: float = 0.0
## Short world-anchored HUD call-outs ("TREFFER!", "ABGEPRALLT!").
var item_popups: Array[Dictionary] = []


func _popup(text: String, world: Vector3, color: Color) -> void:
	item_popups.append({"text": text, "world": world, "age": 0.0, "color": color})
	if item_popups.size() > 3:
		item_popups.pop_front()


func _lock_rules() -> Dictionary:
	return LOCK_RULES.get(difficulty, LOCK_RULES.flott)


func _build_item_experience() -> void:
	_load_item_hints()
	opponent_grace_times.clear()
	opponent_lock_times.clear()
	opponent_lock_targets.clear()
	opponent_rocket_hold.clear()
	opponent_pods.clear()
	for _i in range(opponents.size()):
		opponent_grace_times.append(0.0)
		opponent_lock_times.append(0.0)
		opponent_lock_targets.append(-99)
		opponent_rocket_hold.append(0.0)
		opponent_pods.append(null)
	player_pods = _make_pods(player)
	if is_instance_valid(item_runtime):
		item_runtime.quality = graphics_profile
	if not is_instance_valid(item_hud) and is_instance_valid(safe_ui):
		item_hud = ITEM_HUD.new()
		safe_ui.add_child(item_hud)
		safe_ui.move_child(item_hud, 0)
		item_hud.compass_layout_changed.connect(_queue_minimap_layout)
		item_hud.item_rect_changed.connect(_queue_minimap_layout)
		item_hud.visibility_changed.connect(_queue_minimap_layout)
	if is_instance_valid(item_hud):
		item_hud.camera = camera
		item_hud.reduced_motion = reduced_motion
	if is_instance_valid(item_button) and not is_instance_valid(item_slot):
		item_slot = ITEM_HUD.new()
		item_slot.name = "ItemSlotOverlay"
		item_slot.mode = "slot"
		item_button.add_child(item_slot)


func _make_pods(kart: Node3D) -> Node3D:
	if not is_instance_valid(kart):
		return null
	var pods: Node3D = ROCKET_PODS.new()
	var body: String = "code"
	var production: Variant = kart.get("production_vehicle")
	if is_instance_valid(production):
		body = str(production.variant)
	pods.reduced_motion = reduced_motion
	kart.add_child(pods)
	if not pods.setup(body):
		pods.queue_free()
		return null
	return pods


func _reset_item_experience() -> void:
	rocket_phase = ""
	lock_target = -99
	lock_progress = 0.0
	player_grace_time = 0.0
	item_roulette_time = 0.0
	star_compass.clear()
	item_hint = ""
	player_warning = 0.0
	_lock_announced = false
	for i in range(opponent_grace_times.size()):
		opponent_grace_times[i] = 0.0
		opponent_lock_times[i] = 0.0
		opponent_lock_targets[i] = -99
		opponent_rocket_hold[i] = 0.0
	if is_instance_valid(player_pods):
		player_pods.deploy(0)
	for pods in opponent_pods:
		if is_instance_valid(pods):
			pods.deploy(0)


## Called whenever the player's held item changes (grant, restore, use up).
func _sync_player_rocket_phase() -> void:
	if item == ROCKET_ID and item_charges > 0:
		if rocket_phase.is_empty():
			rocket_phase = "ready"
		if is_instance_valid(player_pods):
			player_pods.deploy(item_charges)
			player_pods.arm(rocket_phase == "armed")
	else:
		rocket_phase = ""
		lock_target = -99
		lock_progress = 0.0
		if is_instance_valid(player_pods):
			player_pods.stow()


## Item box pickup: the slot wheel spins briefly, then the item is ready.
## Das Ergebnis steht schon fest (genau eine Ziehung); der Sternenkompass zeigt es nur.
func _grant_item_with_roulette(id: String, from_world: Vector3 = Vector3.ZERO) -> void:
	_grant_item(id)
	item_roulette_time = star_compass.start(id, reduced_motion, from_world)
	_sound_effect("roulette_tick")


## Ende der Darstellung: regulär oder per Tipp aufs Item-Feld übersprungen.
func _finish_item_roulette(skipped: bool) -> void:
	item_roulette_time = 0.0
	star_compass.finish(skipped)
	_sound_effect("roulette_done")
	message.text = "%s! Tippe ITEM." % str(ITEM_CATALOG.entry(item).get("name", "Überraschung"))
	_show_item_hint(item)


func _show_item_hint(id: String) -> void:
	if id not in [ROCKET_ID, "shield"] or bool(item_hints_seen.get(id, false)):
		return
	item_hint = id
	item_hint_time = 6.0


func _load_item_hints() -> void:
	var config := ConfigFile.new()
	if config.load(ITEM_HINTS_PATH) == OK:
		for key in [ROCKET_ID, "shield"]:
			item_hints_seen[key] = bool(config.get_value("seen", key, false))


func _mark_item_hint_seen(id: String) -> void:
	if item_hint == id:
		item_hint = ""
	if bool(item_hints_seen.get(id, false)):
		return
	item_hints_seen[id] = true
	var config := ConfigFile.new()
	for key in item_hints_seen:
		config.set_value("seen", key, item_hints_seen[key])
	config.save(ITEM_HINTS_PATH)


func _player_forward() -> Vector3:
	if is_instance_valid(reference_runtime) and is_instance_valid(player):
		return -player.global_basis.z.normalized()
	var forward := Vector3(-sin(player_heading), 0.0, -cos(player_heading))
	return forward.normalized()


## Nearest rival ahead inside the sight cone; keeps the current one unless another is
## clearly closer (no jitter between two rivals side by side).
func _pick_lock_target() -> int:
	var rules: Dictionary = _lock_rules()
	var origin: Vector3 = player.global_position
	var forward: Vector3 = _player_forward()
	var best: int = -99
	var best_distance: float = INF
	var current_distance: float = INF
	for i in range(opponents.size()):
		if i < opponent_grace_times.size() and opponent_grace_times[i] > 0.0:
			continue
		var offset: Vector3 = opponents[i].global_position - origin
		if absf(offset.dot(player.global_basis.y)) > 4.0:
			continue
		offset.y = 0.0
		var distance_m: float = offset.length()
		if distance_m < 2.0 or distance_m > float(rules.range):
			continue
		var cone: float = float(rules.cone) * (1.15 if i == lock_target else 1.0)
		if rad_to_deg(forward.angle_to(offset.normalized())) > cone:
			continue
		if i == lock_target:
			current_distance = distance_m
		if distance_m < best_distance:
			best_distance = distance_m
			best = i
	if lock_target >= 0 and current_distance < INF and best_distance > current_distance * 0.7:
		return lock_target
	return best


func _arm_rockets() -> void:
	rocket_phase = "armed"
	lock_target = -99
	lock_progress = 0.0
	_lock_announced = false
	if is_instance_valid(player_pods):
		player_pods.arm(true)
	_sound_effect("rocket_arm")
	_fx("rocket_fire", player.global_position + Vector3.UP * 0.6, 0.3)
	message.text = "Raketen scharf! Ziel suchen – nochmal tippen = FEUER!"
	_mark_item_hint_seen(ROCKET_ID)


func _fire_player_rockets() -> void:
	var target: int = lock_target if lock_progress >= LOCK_HOMING_THRESHOLD else -99
	var launches: Array = []
	if is_instance_valid(player_pods):
		launches = player_pods.take_pair()
	if is_instance_valid(item_runtime) and item_runtime.placer.is_valid():
		# Die Raketen erben das Kart-Tempo und sind schneller: man sieht sie wegfliegen.
		item_runtime.fire_pair(ROCKET_ID, -1, distance, lane, target, launches, maxf(0.0, speed))
		item_telemetry.note_salvo(-1, target, elapsed)
	_fx("rocket_fire", player.global_position + Vector3.UP * 0.7)
	_sound_effect("rocket_launch")
	camera_punch = maxf(camera_punch, 0.0 if reduced_motion else 0.42)
	message.text = (
		"FEUER! Sternraketen auf %s!" % _rival_name(target) if target >= 0
		else "FEUER! Sternraketen fliegen geradeaus!"
	)
	_consume_item()
	lock_progress = 0.0
	lock_target = -99
	lock_rearm_time = 0.9
	_lock_announced = false
	if item == ROCKET_ID:
		# Second salvo ready: stay armed and lock again.
		rocket_phase = "armed"
	_sync_player_rocket_phase()


func _update_player_lock(delta: float) -> void:
	if rocket_phase != "armed":
		return
	if lock_rearm_time > 0.0:
		lock_rearm_time = maxf(0.0, lock_rearm_time - delta)
		return
	var target: int = _pick_lock_target()
	if target != lock_target:
		# Switching springs the brackets back open; a quick re-lock is still easy.
		lock_progress = 0.0 if target < 0 else minf(lock_progress, 0.25)
		lock_target = target
		_lock_announced = false
	if lock_target < 0:
		return
	var before: float = lock_progress
	lock_progress = minf(1.0, lock_progress + delta / maxf(0.05, float(_lock_rules().lock)))
	_lock_beep_timer -= delta
	if lock_progress < 1.0 and _lock_beep_timer <= 0.0:
		_lock_beep_timer = lerpf(0.22, 0.09, lock_progress)
		_sound_effect("lock_beep", 1.0 + lock_progress * 0.6)
	if before < 1.0 and lock_progress >= 1.0 and not _lock_announced:
		_lock_announced = true
		_sound_effect("lock_on")
		message.text = "ZIEL ERFASST: %s – tippe FEUER!" % _rival_name(lock_target)


## Rival rocket logic: hold, lock (the player gets warned), then fire a pair.
func _update_rival_rockets(index: int, delta: float) -> bool:
	if index >= opponent_lock_times.size() or opponent_items[index] != ROCKET_ID:
		if index < opponent_lock_times.size():
			opponent_lock_times[index] = 0.0
			opponent_lock_targets[index] = -99
			opponent_rocket_hold[index] = 0.0
		_sync_rival_pods(index, 0, false)
		return false
	var rules: Dictionary = _lock_rules()
	opponent_rocket_hold[index] += delta
	var pairs: int = maxi(1, int(opponent_rival_charges(index)))
	_sync_rival_pods(index, pairs, opponent_lock_times[index] > 0.0)
	if opponent_rocket_hold[index] < float(rules.rival_hold) or opponent_item_cooldowns[index] > 0.0:
		return true
	var ahead: Dictionary = _neighbour(index, true)
	var target: int = int(ahead.key)
	var valid: bool = target != -99 and float(ahead.gap) < float(rules.range) * 0.8
	if target == -1 and player_grace_time > 0.0:
		valid = false
	if target == -1 and not rocket_fairness.child_targetable(self, index):
		valid = false
	if target >= 0 and not rocket_fairness.hit_allowed(self, target):
		valid = false
	if target >= 0 and opponent_grace_times[target] > 0.0:
		valid = false
	if not valid:
		opponent_lock_times[index] = 0.0
		opponent_lock_targets[index] = -99
		return true
	if opponent_lock_targets[index] != target:
		opponent_lock_targets[index] = target
		opponent_lock_times[index] = 0.0
	opponent_lock_times[index] += delta
	if opponent_lock_times[index] < float(rules.rival_lock):
		return true
	# Fire one pair from the rival's pods.
	var launches: Array = []
	var pods: Variant = opponent_pods[index]
	if is_instance_valid(pods):
		launches = pods.take_pair()
	if is_instance_valid(item_runtime) and item_runtime.placer.is_valid():
		item_runtime.fire_pair(ROCKET_ID, index, opponent_distances[index], opponent_lanes[index], target, launches)
		item_telemetry.note_salvo(index, target, elapsed)
	_fx("rocket_fire", opponents[index].global_position + Vector3.UP * 0.8, 0.5)
	if target == -1:
		message.text = "%s feuert Sternraketen auf dich – Schild!" % _rival_name(index)
		_sound_effect("rocket_launch")
	_stat("rival_items_used")
	opponent_lock_times[index] = 0.0
	opponent_lock_targets[index] = -99
	opponent_rocket_hold[index] = float(rules.rival_hold) - float(rules.rival_salvo_gap)
	var left: int = int(opponent_item_charges.get(index, 2)) - 1
	opponent_item_charges[index] = left
	if left <= 0:
		opponent_items[index] = ""
		opponent_item_charges.erase(index)
		opponent_item_cooldowns[index] = 3.0
	return true


var opponent_item_charges: Dictionary = {}


func opponent_rival_charges(index: int) -> int:
	if not opponent_item_charges.has(index):
		opponent_item_charges[index] = maxi(1, int(ITEM_CATALOG.entry(ROCKET_ID).get("charges", 2)))
	return int(opponent_item_charges[index])


func _sync_rival_pods(index: int, pairs: int, armed: bool) -> void:
	if index >= opponent_pods.size():
		return
	var pods: Variant = opponent_pods[index]
	if pairs <= 0:
		if is_instance_valid(pods):
			pods.stow()
		return
	if not is_instance_valid(pods):
		pods = _make_pods(opponents[index])
		opponent_pods[index] = pods
		if not is_instance_valid(pods):
			return
	if pods.pairs_left() != pairs:
		pods.deploy(pairs)
	pods.arm(armed)


func _update_item_experience(delta: float) -> void:
	rocket_fairness.observe(reset_count, elapsed, player_spin_time)
	player_grace_time = maxf(0.0, player_grace_time - delta)
	for i in range(opponent_grace_times.size()):
		opponent_grace_times[i] = maxf(0.0, opponent_grace_times[i] - delta)
	var roulette_before: float = item_roulette_time
	item_roulette_time = maxf(0.0, item_roulette_time - delta)
	var tick_pitch: float = star_compass.advance(delta, roulette_before, item_roulette_time)
	if tick_pitch > 0.0:
		_sound_effect("roulette_tick", tick_pitch)
	if roulette_before > 0.0 and item_roulette_time <= 0.0:
		_finish_item_roulette(false)
	if item_hint_time > 0.0:
		item_hint_time = maxf(0.0, item_hint_time - delta)
		if item_hint_time <= 0.0:
			item_hint = ""
	_update_player_lock(delta)
	for i in range(opponents.size()):
		_update_rival_rockets_safe(i, delta)
	# Warning: a rival is locking on, or rockets are on their way to the player.
	var locked_on: float = 0.0
	for i in range(opponent_lock_targets.size()):
		if opponent_lock_targets[i] == -1:
			locked_on = maxf(locked_on, clampf(opponent_lock_times[i] / maxf(0.1, float(_lock_rules().rival_lock)), 0.25, 1.0))
	var incoming: bool = is_instance_valid(item_runtime) and item_runtime.incoming_for(-1, distance) < INF
	player_warning = 1.0 if incoming else locked_on
	if is_instance_valid(item_ext):
		player_warning = maxf(player_warning, item_ext.player_warning())
	if player_warning > 0.0:
		_warning_tone_timer -= delta
		if _warning_tone_timer <= 0.0:
			_warning_tone_timer = 0.62
			_sound_effect("missile_warning", 1.12 if incoming else 1.0)
	else:
		_warning_tone_timer = 0.0
	if is_instance_valid(player_pods):
		player_pods.reduced_motion = reduced_motion
		player_pods.advance(delta)
	for pods in opponent_pods:
		if is_instance_valid(pods):
			pods.reduced_motion = reduced_motion
			pods.advance(delta)
	if is_instance_valid(item_runtime):
		for at in item_runtime.popped_debris():
			_fx("rocket_pop", at)
	if _cheer_timer > 0.0:
		_cheer_timer = maxf(0.0, _cheer_timer - delta)
		if _cheer_timer <= 0.0 and not finished and is_instance_valid(player):
			player.end_in_race_cheer()


func _update_rival_rockets_safe(index: int, delta: float) -> void:
	if index < opponent_items.size():
		_update_rival_rockets(index, delta)


func _update_item_hud(delta: float) -> void:
	if not is_instance_valid(item_hud):
		return
	for popup in item_popups:
		popup.age = float(popup.age) + delta
	item_popups = item_popups.filter(func(popup: Dictionary) -> bool: return float(popup.age) < 1.1)
	var shown_item: String = item
	var target_world := Vector3.ZERO
	var has_target: bool = rocket_phase == "armed" and lock_target >= 0 and lock_target < opponents.size()
	if has_target:
		target_world = opponents[lock_target].global_position + Vector3.UP * 1.0
	var shield_ready: bool = item == "shield" and item_roulette_time <= 0.0
	item_hud.reduced_motion = reduced_motion
	item_hud.camera = camera
	item_hud.visible = racing and not finished and not menu_active
	item_hud.push_state({
		"phase": rocket_phase if item_roulette_time <= 0.0 else "",
		"item": shown_item, "charges": item_charges,
		"item_color": ITEM_CATALOG.color(shown_item).to_html() if not shown_item.is_empty() else "#ffffff",
		"roulette": (
			item_roulette_time / maxf(0.01, star_compass.total) if item_roulette_time > 0.0 else 0.0
		),
		"compass": star_compass.hud_state(
			item_roulette_time, camera, player.global_position + Vector3.UP * 0.9
		),
		"has_target": has_target, "target": lock_target, "target_world": target_world,
		"target_name": _rival_name(lock_target) if has_target else "", "lock": lock_progress,
		# Hook kart-garage: echte Entfernung zum Ziel und Reichweite für den Entfernungsbalken.
		"target_distance": player.global_position.distance_to(opponents[lock_target].global_position) if has_target and is_instance_valid(player) else -1.0,
		"lock_range": float(_lock_rules().range),
		"rearm": lock_rearm_time,
		"popups": item_popups,
		"warning": player_warning, "incoming": is_instance_valid(item_runtime) and item_runtime.incoming_for(-1, distance) < INF,
		"shield_ready": shield_ready,
		"shield_left": shield_time, "shield_total": item_ext.shield_total(-1) if is_instance_valid(item_ext) else 6.0,
		"hint": item_hint if item_roulette_time <= 0.0 else "",
		"item_rect": item_button.get_global_rect() if is_instance_valid(item_button) and item_button.is_visible_in_tree() else Rect2(),
	}, delta)
	if is_instance_valid(item_slot):
		item_slot.reduced_motion = reduced_motion
		item_slot.push_state(item_hud.state, delta)


func _sync_rival_item_fx_all() -> void:
	for i in range(opponent_item_fx.size()):
		_sync_rival_item_fx(i)
