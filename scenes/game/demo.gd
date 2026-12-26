class_name Demo
extends Control

# Attract mode, opened by the title screen when nobody plays: a random song in AUTO PLAY.
# main.gd puts this over the game: a black screen while the chart loads, PRESS START BUTTON near the bottom,
# and the way back to the title screen (START, a white key, Enter, Esc or a click, or the end of the song).

const TITLE_FONT = preload("res://assets/font/04B_20__.TTF")
const TITLE_SCENE = "res://scenes/menu/title_screen.tscn"
const YELLOW = Color(1, 0.82, 0.1)
const FADE_TIME = 0.6
# The text fits between the playfields, just above their plates (their place does not follow the window)
const TEXT_SIZE = 18
const TEXT_CENTER = Vector2(640, 490)

# Opacity of the black screen
var black = 1.0
var leaving = false

# Choose a random song of the cache in Loader, false when there is no cache or no song.
# Each song has the same chance whatever its number of difficulties. No modcharts: their script needs an agreement
static func choose_song() -> bool:
	var songs = {}
	for chart in Loader.catalog_songs(Loader.load_song_cache().get("files", {})):
		if chart["Style"] == "SP" and chart["Notes"] > 0 and not Modchart.is_modchart(chart["path"]) and FileAccess.file_exists(chart["path"]):
			songs.get_or_add(Arcade.song_key(chart["path"]), []).append(chart)
	if songs.is_empty():
		return false
	var chart = songs.values().pick_random().pick_random()
	Loader.file_path = chart["path"]
	Loader.chart_difficulty = chart["DifficultyName"]
	return true

func _ready() -> void:
	# The parent is a CanvasLayer, the anchors have no rect to follow
	size = get_viewport_rect().size
	mouse_filter = MOUSE_FILTER_IGNORE

# The chart is loaded, show the game
func reveal() -> void:
	if not leaving:
		create_tween().tween_property(self, "black", 0.0, FADE_TIME)

func leave() -> void:
	if leaving:
		return
	leaving = true
	var tween = create_tween()
	tween.tween_property(self, "black", 1.0, FADE_TIME)
	await tween.finished
	get_tree().change_scene_to_file(TITLE_SCENE)

func _process(_delta: float) -> void:
	queue_redraw()
	for player in [1, 2]:
		for action in ["start", "key1", "key3", "key5", "key7"]:
			if Input.is_action_just_pressed("p%d_%s" % [player, action]):
				leave()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		leave()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
		leave()

func _draw() -> void:
	if Time.get_ticks_msec() % 1000 < 650:
		var text = "PRESS START BUTTON"
		var width = TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		var at = TEXT_CENTER - Vector2(width / 2, 0)
		draw_string_outline(TITLE_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 6, Color.BLACK)
		draw_string(TITLE_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, YELLOW)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, black))
