extends Node2D

const GAME_ID := "flappy-meca"

@export var pipe_pair_scene: PackedScene
@export var spawn_interval: float = 1.6
@export var gap_size: float = 180.0
@export var pipe_min_y: float = 160.0
@export var pipe_max_y: float = 480.0

@onready var player: CharacterBody2D = $Player
@onready var pipes_container: Node2D = $Pipes
@onready var spawn_timer: Timer = $SpawnTimer
@onready var score_label: Label = $UI/ScoreLabel
@onready var game_over_label: Label = $UI/GameOverLabel
@onready var hint_label: Label = $UI/HintLabel
@onready var score_sfx: AudioStreamPlayer = $ScoreSFX
@onready var hit_sfx: AudioStreamPlayer = $HitSFX
@onready var ground_visual: Node2D = $Ground/GroundVisual
@onready var clouds: Node2D = $Clouds
@onready var menu: Control = $UI/Menu
@onready var menu_title: Label = $UI/Menu/Panel/VBox/TitleLabel
@onready var menu_subtitle: Label = $UI/Menu/Panel/VBox/SubtitleLabel
@onready var start_button: Button = $UI/Menu/Panel/VBox/StartButton
@onready var quit_button: Button = $UI/Menu/Panel/VBox/QuitButton
@onready var highscores_rows: VBoxContainer = $UI/Menu/HighScoresPanel/MarginContainer/VBox/Rows

var score: int = 0
var game_over: bool = false
var started: bool = false
var in_menu: bool = true
var _first_flight_awarded: bool = false
var highscores: Array[int] = []
var pipes_spawned: int = 0
var _idle_time: float = 0.0
var _idle_base_y: float = 0.0
const HIGHSCORES_PATH := "user://highscores.json"
const MAX_HIGHSCORES := 10
const GROUND_SCROLL_SPEED: float = 220.0
const GROUND_TILE_WIDTH: float = 1536.0
const CLOUD_BASE_SPEED: float = 14.0
const CLOUD_WRAP_LEFT: float = -120.0
const CLOUD_WRAP_RIGHT: float = 1320.0
const IDLE_FLOAT_AMPLITUDE: float = 10.0
const IDLE_FLOAT_SPEED: float = 3.0

func _ready() -> void:
	randomize()
	score = 0
	_load_highscores()
	_update_score()
	game_over_label.visible = false
	hint_label.visible = false
	player.died.connect(_on_player_died)
	spawn_timer.wait_time = spawn_interval
	spawn_timer.timeout.connect(_on_spawn_timeout)
	_setup_cloud_parallax()
	_idle_base_y = player.position.y
	_setup_menu()
	_show_main_menu()
	# Don't spawn until menu selection
	player.set_physics_process(false)
	set_process_input(true)

func _process(delta: float) -> void:
	# Idle preview state (main menu / before first flap): scroll world and float the bird.
	if not started and not game_over:
		_scroll_ground(delta)
		_scroll_clouds(delta)
		_update_idle_bird(delta)
		return

	# During gameplay, keep world moving.
	if not game_over and started:
		_scroll_ground(delta)
		_scroll_clouds(delta)
		return

	# Game over: freeze world/bird motion.

func _scroll_ground(delta: float) -> void:
	if ground_visual == null:
		return
	ground_visual.position.x -= GROUND_SCROLL_SPEED * delta
	if ground_visual.position.x <= -GROUND_TILE_WIDTH:
		ground_visual.position.x += GROUND_TILE_WIDTH

func _setup_cloud_parallax() -> void:
	if clouds == null:
		return
	# Factors ordered by node order (Cloud1..Cloud5). Smaller = farther/slower.
	var factors := [0.75, 0.6, 1.0, 0.45, 0.8]
	var i := 0
	for cloud in clouds.get_children():
		var factor: float = float(cloud.scale.x) / 4.5
		if i < factors.size():
			factor = factors[i]
		cloud.set_meta("parallax_factor", factor)
		# Subtle depth cue: farther clouds are slightly more transparent.
		var alpha := lerpf(0.6, 1.0, factor)
		cloud.modulate = Color(1, 1, 1, alpha)
		i += 1

func _setup_menu() -> void:
	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	# Ensure menu is navigable with arrows/dpad/left stick (ui_* actions).
	start_button.focus_mode = Control.FOCUS_ALL
	quit_button.focus_mode = Control.FOCUS_ALL

func _show_main_menu() -> void:
	in_menu = true
	menu.visible = true
	menu_title.text = "FLAPPY MECA"
	menu_subtitle.text = "Menu Principal"
	start_button.text = "Iniciar"
	quit_button.text = "Sair"
	game_over_label.visible = false
	hint_label.visible = false
	_refresh_highscores_label()
	await get_tree().process_frame
	start_button.grab_focus()

func _show_game_over_menu() -> void:
	in_menu = true
	menu.visible = true
	menu_title.text = "FIM DE JOGO"
	menu_subtitle.text = "Pontuação: %d" % score
	start_button.text = "Reiniciar"
	quit_button.text = "Sair"
	hint_label.visible = false
	_refresh_highscores_label()
	await get_tree().process_frame
	start_button.grab_focus()

func _hide_menu() -> void:
	in_menu = false
	menu.visible = false

func _on_start_pressed() -> void:
	if game_over:
		_restart_game()
		return
	_start_new_game()

func _start_new_game() -> void:
	_hide_menu()
	game_over = false
	started = false
	score = 0
	pipes_spawned = 0
	_first_flight_awarded = false
	_update_score()
	game_over_label.visible = false
	hint_label.visible = true
	hint_label.text = "Pressione Espaço / A / Clique / Toque para voar"
	_clear_pipes()
	_reset_player()
	spawn_timer.stop()
	player.set_physics_process(false)

func _restart_game() -> void:
	_start_new_game()

func _on_quit_pressed() -> void:
	get_tree().quit()


func _scroll_clouds(delta: float) -> void:
	if clouds == null:
		return
	for cloud in clouds.get_children():
		var factor := float(cloud.get_meta("parallax_factor", 0.6))
		cloud.position.x -= CLOUD_BASE_SPEED * factor * delta
		if cloud.position.x < CLOUD_WRAP_LEFT:
			cloud.position.x = CLOUD_WRAP_RIGHT + randf_range(0.0, 160.0)
			cloud.position.y = randf_range(70.0, 220.0)

func _update_idle_bird(delta: float) -> void:
	_idle_time += delta
	if player == null:
		return
	player.velocity = Vector2.ZERO
	player.rotation = 0.0
	player.position.y = _idle_base_y + sin(_idle_time * IDLE_FLOAT_SPEED) * IDLE_FLOAT_AMPLITUDE

func _unhandled_input(event: InputEvent) -> void:
	if in_menu:
		# Let focused buttons handle ui_* actions (arrows/dpad/left stick + accept).
		return
	
	var is_jump_input: bool = event.is_action_pressed("jump") or event.is_action_pressed("ui_accept")
	
	# Mouse click (left button)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		is_jump_input = true
	
	# Touchscreen tap
	if event is InputEventScreenTouch and event.pressed:
		is_jump_input = true
	
	if is_jump_input:
		if game_over:
			_restart()
			return
		if not started:
			started = true
			hint_label.visible = false
			player.set_physics_process(true)
			spawn_timer.start()
			_spawn_pipe_pair()
		if player.alive:
			player.flap()
			_award_first_flight()

func _on_spawn_timeout() -> void:
	if game_over or not started:
		return
	_spawn_pipe_pair()

func _spawn_pipe_pair() -> void:
	if pipe_pair_scene == null:
		return
	pipes_spawned += 1
	var pair = pipe_pair_scene.instantiate()
	pair.position = Vector2(1300, randf_range(pipe_min_y, pipe_max_y))
	# Configure gap by moving child pipes if present
	var top = pair.get_node_or_null("TopPipe")
	var bottom = pair.get_node_or_null("BottomPipe")
	if top and bottom:
		# Place pipe nodes at the gap edges; pipe visuals/colliders extend outward.
		top.position.y = -(gap_size / 2.0)
		bottom.position.y = (gap_size / 2.0)
		# Size the score area to match the gap
		var score_area = pair.get_node_or_null("ScoreArea")
		if score_area:
			var col = score_area.get_node_or_null("CollisionShape2D")
			if col and col.shape is RectangleShape2D:
				col.shape = col.shape.duplicate()
				col.shape.size = Vector2(20, gap_size)
	pair.scored.connect(_on_pipe_scored)
	pair.hit.connect(_on_pipe_hit)
	pipes_container.add_child(pair)
	# After 25 pipes spawned in this run, switch to Pipe-2 visuals.
	# Must be called AFTER add_child so @onready vars are initialized.
	if pipes_spawned > 25 and pair.has_method("set_pipe_variant"):
		pair.set_pipe_variant(2)

func _on_pipe_scored() -> void:
	if game_over:
		return
	score += 1
	_update_score()
	if score_sfx:
		score_sfx.play()
	_check_pipe_achievements()

func _on_pipe_hit() -> void:
	if game_over:
		return
	player.die()

func _on_player_died() -> void:
	if game_over:
		return
	game_over = true
	if hit_sfx:
		hit_sfx.play()
	game_over_label.visible = false
	hint_label.visible = false
	spawn_timer.stop()
	# Stop existing pipes
	for c in pipes_container.get_children():
		if c.has_method("set_physics_process"):
			c.set_physics_process(false)
	_record_highscore(score)
	_show_game_over_menu()

func _update_score() -> void:
	score_label.text = str(score)

func _clear_pipes() -> void:
	for c in pipes_container.get_children():
		c.queue_free()

func _reset_player() -> void:
	player.position = Vector2(220, 320)
	player.velocity = Vector2.ZERO
	player.rotation = 0.0
	player.alive = true
	_idle_base_y = player.position.y
	_idle_time = 0.0

func _restart() -> void:
	_restart_game()

func _award_first_flight() -> void:
	if _first_flight_awarded:
		return
	_first_flight_awarded = true
	_unlock_achievements(["first-flight"])

func _check_pipe_achievements() -> void:
	# Single-run achievements (score resets on restart).
	var to_unlock: Array[String] = []
	match score:
		1:
			to_unlock.append("pipe-novice")
		10:
			to_unlock.append("pipe-pro")
		25:
			to_unlock.append("pipe-master")
		100:
			to_unlock.append("pipe-legend")
	if to_unlock.is_empty():
		return
	_unlock_achievements(to_unlock)

func _unlock_achievements(ids: Array) -> void:
	if ids.is_empty():
		return
	if not IFSCstation or not IFSCstation.achievements:
		return
	if not IFSCstation.achievements.is_available():
		return
	var res: Dictionary = await IFSCstation.achievements.unlock(GAME_ID, ids)
	if res.get("ok") != true:
		# Not fatal (daemon missing / game not registered yet). Keep gameplay running.
		push_warning("IFSCstation unlock failed: %s" % JSON.stringify(res))

func _load_highscores() -> void:
	highscores.clear()
	if not FileAccess.file_exists(HIGHSCORES_PATH):
		return
	var file := FileAccess.open(HIGHSCORES_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var scores = parsed.get("scores", [])
		if scores is Array:
			for s in scores:
				if s is int or s is float:
					highscores.append(int(s))
	elif parsed is Array:
		for s in parsed:
			if s is int or s is float:
				highscores.append(int(s))
	highscores.sort()
	highscores.reverse()
	if highscores.size() > MAX_HIGHSCORES:
		highscores.resize(MAX_HIGHSCORES)

func _save_highscores() -> void:
	var file := FileAccess.open(HIGHSCORES_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save highscores to %s" % HIGHSCORES_PATH)
		return
	var data := {"scores": highscores}
	file.store_string(JSON.stringify(data))

func _record_highscore(value: int) -> void:
	highscores.append(value)
	highscores.sort()
	highscores.reverse()
	if highscores.size() > MAX_HIGHSCORES:
		highscores.resize(MAX_HIGHSCORES)
	_save_highscores()

func _refresh_highscores_label() -> void:
	if highscores_rows == null:
		return
	# Clear old rows
	for child in highscores_rows.get_children():
		child.queue_free()

	if highscores.is_empty():
		var empty := Label.new()
		empty.text = "(sem pontuações ainda)"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		highscores_rows.add_child(empty)
		return

	for i in range(highscores.size()):
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var rank := Label.new()
		rank.text = "%d." % (i + 1)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rank.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var value := Label.new()
		value.text = str(highscores[i])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		row.add_child(rank)
		row.add_child(value)
		highscores_rows.add_child(row)
