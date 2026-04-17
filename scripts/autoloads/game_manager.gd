
extends Node

signal level_completed(level_index: int, stars: int)
signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal gravity_switched(direction: Vector2)
signal golden_ticket_collected
signal game_completed

# --- Constants ---
const MAX_LEVELS := 10
const MAX_LIVES := 5
const MAX_STARS_PER_LEVEL := 3
const SAVE_PATH := "user://hydrodrift_save.json"

# --- Game State ---
var current_level: int = 0
var total_score: int = 0
var current_level_score: int = 0
var lives: int = MAX_LIVES
var gravity_direction: Vector2 = Vector2.DOWN
var is_paused: bool = false
var has_golden_ticket: bool = false
var game_started: bool = false

# --- Level Data ---
# Each level stores: unlocked, completed, best_stars, best_time, best_score, orbs_collected
var level_data: Array[Dictionary] = []

# --- Settings ---
var settings: Dictionary = {
	"master_volume": 0.8,
	"music_volume": 0.6,
	"sfx_volume": 0.8,
	"fullscreen": false,
	"screenshake": true,
	"particles": true,
	"show_tutorial": true,
	"vsync": true
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_initialize_level_data()
	load_game()

func _initialize_level_data() -> void:
	level_data.clear()
	for i in range(MAX_LEVELS):
		level_data.append({
			"unlocked": i == 0,
			"completed": false,
			"best_stars": 0,
			"best_time": 999.0,
			"best_score": 0,
			"orbs_collected": 0,
			"orbs_total": 0,
			"golden_ticket_found": false
		})

func start_level(level_index: int) -> void:
	current_level = level_index
	current_level_score = 0
	gravity_direction = Vector2.DOWN
	is_paused = false
	lives = MAX_LIVES
	lives_changed.emit(lives)
	score_changed.emit(current_level_score)

func add_score(points: int) -> void:
	current_level_score += points
	total_score += points
	score_changed.emit(current_level_score)

func lose_life() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		# Game over for this level - handled by level script
		pass

func switch_gravity() -> void:
	if gravity_direction == Vector2.DOWN:
		gravity_direction = Vector2.UP
	else:
		gravity_direction = Vector2.DOWN
	gravity_switched.emit(gravity_direction)

func complete_level(time_taken: float, orbs_collected: int, orbs_total: int) -> void:
	var stars := _calculate_stars(time_taken, orbs_collected, orbs_total)
	var data := level_data[current_level]

	data["completed"] = true
	if stars > data["best_stars"]:
		data["best_stars"] = stars
	if time_taken < data["best_time"]:
		data["best_time"] = time_taken
	if current_level_score > data["best_score"]:
		data["best_score"] = current_level_score
	data["orbs_collected"] = max(data["orbs_collected"], orbs_collected)
	data["orbs_total"] = orbs_total

	# Unlock next level
	if current_level + 1 < MAX_LEVELS:
		level_data[current_level + 1]["unlocked"] = true

	level_completed.emit(current_level, stars)
	save_game()

	# Check if all levels completed for golden ticket
	var all_done := true
	for ld in level_data:
		if not ld["completed"]:
			all_done = false
			break
	if all_done and not has_golden_ticket:
		_check_golden_ticket()

func _calculate_stars(time_taken: float, orbs_collected: int, orbs_total: int) -> int:
	var stars := 1  # Completing gives 1 star
	# Star 2: Collect all orbs
	if orbs_total > 0 and orbs_collected >= orbs_total:
		stars += 1
	# Star 3: Complete under par time (varies per level)
	var par_times := [30.0, 35.0, 40.0, 40.0, 45.0, 45.0, 50.0, 50.0, 55.0, 60.0]
	var par: float = par_times[current_level] if current_level < par_times.size() else 60.0
	if time_taken <= par:
		stars += 1
	return stars

func _check_golden_ticket() -> void:
	var total_stars := 0
	for ld in level_data:
		total_stars += ld["best_stars"]
	# Golden ticket: complete all levels with at least 2 stars each
	var qualifies := true
	for ld in level_data:
		if ld["best_stars"] < 2:
			qualifies = false
			break
	if qualifies:
		has_golden_ticket = true
		golden_ticket_collected.emit()

func collect_golden_ticket() -> void:
	has_golden_ticket = true
	golden_ticket_collected.emit()
	save_game()

func get_total_stars() -> int:
	var total := 0
	for ld in level_data:
		total += ld["best_stars"]
	return total

func get_completion_percentage() -> float:
	var completed_count := 0
	for ld in level_data:
		if ld["completed"]:
			completed_count += 1
	return (float(completed_count) / float(MAX_LEVELS)) * 100.0

# --- Save / Load ---
func save_game() -> void:
	var save_data := {
		"total_score": total_score,
		"has_golden_ticket": has_golden_ticket,
		"level_data": level_data,
		"settings": settings
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_data, "\t"))
		file.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var json := JSON.new()
	var result := json.parse(file.get_as_text())
	file.close()
	if result != OK:
		return
	var data: Dictionary = json.data
	total_score = data.get("total_score", 0)
	has_golden_ticket = data.get("has_golden_ticket", false)
	settings = data.get("settings", settings)

	var loaded_levels: Array = data.get("level_data", [])
	for i in range(min(loaded_levels.size(), MAX_LEVELS)):
		for key in loaded_levels[i]:
			level_data[i][key] = loaded_levels[i][key]
	# Always keep level 0 unlocked
	level_data[0]["unlocked"] = true

func reset_all_data() -> void:
	total_score = 0
	has_golden_ticket = false
	_initialize_level_data()
	save_game()
