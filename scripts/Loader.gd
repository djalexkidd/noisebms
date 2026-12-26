extends Node

var file_path = ""
# Difficulty of the chart generated from a module
var chart_difficulty = ""
# Place of chart_difficulty among the difficulties of its song, for the songs without that name
var difficulty_slot = 0
# The chart is tested from the BMS editor: the game goes back to the editor
var editor_test = false
# Attract mode of the title screen: the game plays alone (see Demo), nothing is saved
var demo = false

const EDITOR_SCENE = "res://scenes/editor/editor.tscn"
const MUSIC_SELECT_SCENE = "res://scenes/menu/music_select.tscn"

const SONG_CACHE_PATH = "user://song_catalog.json"
# Bump when selection metadata or module chart generation changes.
const SONG_CACHE_VERSION = 8

# Chart files of the music select
const SONG_EXTENSIONS = ["qua", Modchart.EXTENSION] + ModModule.EXTENSIONS + BmsChart.EXTENSIONS

# Cache only selection metadata, never chart notes or module audio.
# "files": chart file -> {"stamp", "charts"}, only the new and changed files are analysed again.
# The best scores do not depend on it, they are kept by path and difficulty name.
func get_song_catalog(force_refresh: bool = false) -> Array:
	var cache = load_song_cache()
	var known: Dictionary = cache.get("files", {})
	if not force_refresh and not cache.get("stale", false):
		var cached_songs = catalog_songs(known)
		if not cached_songs.is_empty():
			return cached_songs

	var files := {}
	DirAccess.make_dir_recursive_absolute("user://songs")
	await get_tree().process_frame
	var batch_start = Time.get_ticks_msec()
	for song_path in get_all_files("user://songs"):
		if song_path.get_extension().to_lower() not in SONG_EXTENSIONS:
			continue
		# Let the loading message render and keep the menu responsive.
		if Time.get_ticks_msec() - batch_start >= 8:
			await get_tree().process_frame
			batch_start = Time.get_ticks_msec()
		# A modchart gives the chart it plays, its script is not run here
		var chart_path = song_path
		var header = {}
		var stamp = file_stamp(song_path)
		if Modchart.is_modchart(song_path):
			header = Modchart.read_header(song_path)
			if header.is_empty():
				continue
			chart_path = header["chart"]
			stamp += "/" + file_stamp(chart_path)
		var entry = known.get(song_path)
		if not is_cache_entry(entry) or entry["stamp"] != stamp:
			entry = {"stamp": stamp, "charts": analyse_song(song_path, chart_path, header)}
		files[song_path] = entry

	save_song_cache({"version": SONG_CACHE_VERSION, "stale": false, "files": files})
	return catalog_songs(files)

# The next music select looks for the new and changed songs (a song was downloaded or edited)
func clear_song_catalog() -> void:
	var cache = load_song_cache()
	if not cache.is_empty():
		cache["stale"] = true
		save_song_cache(cache)

# Empty when the cache is missing, broken or from another version
func load_song_cache() -> Dictionary:
	if not FileAccess.file_exists(SONG_CACHE_PATH):
		return {}
	var cache = load_json_file(SONG_CACHE_PATH)
	return cache if cache.get("version") == SONG_CACHE_VERSION and cache.get("files") is Dictionary else {}

func save_song_cache(cache: Dictionary) -> void:
	var file = FileAccess.open(SONG_CACHE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(cache))
		file.close()
	else:
		push_warning("Could not save song catalog: %s" % FileAccess.get_open_error())

# All the charts of the cached files, empty when an entry is broken
func catalog_songs(files: Dictionary) -> Array:
	var songs: Array = []
	for entry in files.values():
		if not is_cache_entry(entry):
			return []
		songs.append_array(entry["charts"])
	return songs

# A file without a playable chart is kept with no charts, it is not read again
func is_cache_entry(entry: Variant) -> bool:
	return entry is Dictionary and entry.get("stamp") is String \
		and entry.get("charts") is Array and entry["charts"].all(is_song_metadata)

# Changes with the content of a file, without reading it
func file_stamp(path: String) -> String:
	return "%d:%d" % [FileAccess.get_modified_time(path), FileAccess.get_size(path)]

# Selection metadata of each chart of a file, empty when it is not playable
func analyse_song(song_path: String, chart_path: String, header: Dictionary) -> Array:
	var songs: Array = []
	if chart_path.get_extension().to_lower() == "qua":
		var chart = QuaChart.load_file(chart_path)
		if chart == null:
			return []
		songs.append({
			"path": song_path,
			"Title": chart.title if chart.title != "" else chart_path.get_file().get_basename(),
			"Artist": chart.artist,
			"Difficulty": chart.level,
			"DifficultyName": chart.difficultyName,
			"Notes": note_count(chart.noteArray), "Style": "SP",
		})
	elif BmsChart.is_bms(chart_path):
		# The first #RANDOM branches, the play takes random ones
		var bms = BmsChart.load_file(chart_path, false)
		if bms == null:
			return []
		songs.append({
			"path": song_path,
			"Title": bms.title if bms.title != "" else chart_path.get_file().get_basename(),
			"Artist": bms.artist,
			"Difficulty": bms.level,
			"DifficultyName": bms.difficultyName,
			"Notes": note_count(bms.noteArray), "Style": "DP" if bms.double else "SP",
		})
	else:
		var module = ModModule.load_file(chart_path, false)
		if module == null:
			return []
		var title = module.title if module.title != "" else chart_path.get_file().get_basename()
		# A module makes its single play and double play charts
		for style in ["SP", "DP"]:
			for difficulty_name in ModChart.DIFFICULTIES:
				var chart = ModChart.new(module, difficulty_name, 7, style == "DP")
				songs.append({
					"path": song_path, "Title": title, "Artist": module.formatName,
					"Difficulty": chart.level, "DifficultyName": difficulty_name,
					"Notes": note_count(chart.noteArray), "Style": style,
				})
	if not header.is_empty():
		# A modchart of a module plays one of its single play difficulties
		if ModModule.is_module(chart_path):
			var difficulty_name = header["difficulty"] if header["difficulty"] in ModChart.DIFFICULTIES else "Another"
			songs = songs.filter(func(song): return song["Style"] == "SP" and song["DifficultyName"] == difficulty_name)
		if header["title"] != "":
			for song in songs:
				song["Title"] = header["title"]
	return songs.filter(is_song_metadata)

# Scene after a game that could not start
func back_scene() -> String:
	if demo:
		return Demo.TITLE_SCENE
	return EDITOR_SCENE if editor_test else MUSIC_SELECT_SCENE

# Error of a game that could not start, the attract mode has nobody to close a dialog
func alert(message: String) -> void:
	if demo:
		push_warning(message)
	else:
		OS.alert(message)

# Orders the difficulties of a song when their levels are equal
func note_count(lanes: Array) -> int:
	var count = 0
	for notes in lanes:
		count += notes.size()
	return count

func is_song_metadata(entry: Variant) -> bool:
	if not entry is Dictionary:
		return false
	for field in ["path", "Title", "Artist", "DifficultyName"]:
		if not entry.get(field) is String:
			return false
	# Single play or double play chart
	if not entry.get("Style") in ["SP", "DP"]:
		return false
	var difficulty = entry.get("Difficulty")
	if not (difficulty is float or difficulty is int):
		return false
	var notes = entry.get("Notes")
	if not (notes is float or notes is int):
		return false
	return difficulty >= 1 and difficulty <= 8 and difficulty == int(difficulty) \
		and entry["path"].begins_with("user://songs/") \
		and entry["path"].get_extension().to_lower() in SONG_EXTENSIONS

# Analyse files recursively by extention
func get_all_files(path: String, file_ext := "", files := []):
	var dir = DirAccess.open(path)

	if DirAccess.get_open_error() == OK:
		dir.list_dir_begin()

		var file_name = dir.get_next()

		while file_name != "":
			if dir.current_is_dir():
				files = get_all_files(dir.get_current_dir() +"/"+ file_name, file_ext, files)
			else:
				if file_ext and file_name.get_extension() != file_ext:
					file_name = dir.get_next()
					continue
				
				files.append(dir.get_current_dir() +"/"+ file_name)

			file_name = dir.get_next()
	else:
		print("An error occurred when trying to access %s." % path)

	return files

# Load and parse JSON files
func load_json_file(file_path: String) -> Dictionary:
	var file = FileAccess.open(file_path, FileAccess.READ)
	
	if file:
		var file_contents = file.get_as_text()
		file.close()
		
		# Create an instance of JSON to parse the content
		var json_parser = JSON.new()
		var json_result = json_parser.parse(file_contents)
		
		if json_result == OK and json_parser.data is Dictionary:
			return json_parser.data  # The parsed data is stored in 'data'
		else:
			print("Error parsing JSON in", file_path, ":", json_result)
	else:
		print("Failed to open file:", file_path)
	
	return {}
