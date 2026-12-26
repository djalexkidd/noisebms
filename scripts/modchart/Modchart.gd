extends RefCounted
class_name Modchart

# Base class of a modchart, inspired by NotITG: a .gd file of user://songs that plays a chart of its folder with visual effects.
# The file starts with comments read without running it: "#CHART song.bme", and if needed "#TITLE ...",
# "#DIFFICULTY Another" (chart generated from a module) and "#WARNING ..." (shown before the play, flashing lights...). Then "extends Modchart" and a build() that places the mods.
# A mod is a name and a value, 1.0 is the full effect and the angles are in degrees. The judgement never changes.

const EXTENSION : String = "gd"
# Scripts the player accepted to run, by path with their md5
const TRUST_PATH : String = "user://modcharts.cfg"
# Values of the mods at rest, 0 for the others
const DEFAULTS : Dictionary = {"zoom": 1.0, "zoomx": 1.0, "zoomy": 1.0, "zoomz": 1.0, "xmod": 1.0}
# Mods of the whole field
const FIELD_MODS : Array = ["center", "movex", "movey", "movez", "rotationx", "rotationy", "rotationz",
	"zoom", "zoomx", "zoomy", "zoomz", "skewx", "hide",
	"flip", "invert", "split", "alternate", "cross", "drunk", "tipsy", "beat", "bumpy",
	"xmod", "brake", "boost", "wave", "randomspeed", "dizzy", "hidden", "sudden",
	"white", "thick", "trail", "nodeck", "glitch", "chroma", "tint", "negative"]
# Mods of the whole field, or of one lane with its number after the name: 1~7 for the keys, 8 for the scratch
const LANE_MODS : Array = ["reverse", "centered", "tiny", "stealth", "dark", "confusion", "nolanes"]
# Mods that only exist for one lane (movex3), without a number they move the field
const LANE_MOVES : Array = ["movex", "movey", "movez"]

# Beat 0 is the start of this measure of the chart, set it in build() (1 for a BMS with an offset in the measure 000)
var firstMeasure : int = 0
# Behind the playfields, for the sprites and drawings of the modchart
var stage : Node2D = null
# Time of the music (seconds, without the lead-in), for update()
var time : float = 0.0
# Values of the mods that are not at rest, at the current beat
var values : Dictionary = {}
# Mods made by the modchart: name -> Callable(value, point)
var customMods : Dictionary = {}

# Names of the copies of the field
var copies : Array = []

# Changes of each mod in order: [beat, length, easing, target, relative, order], then [beat, length, easing, from, to]
var changes : Dictionary = {}
# Hits of each mod, which fade out over the changes: [beat, length, easing, amount]
var kicks : Dictionary = {}
var kickLengths : Dictionary = {}
var tempos : Array = []
var measureTimes : Array = []
var origin : float = 0.0
var ready : bool = false

# --- To write in a modchart ---

# Places the mods, called once when the chart is loaded
func build() -> void:
	pass

# Called at each frame, for the drawings of the stage
func update(_beat : float) -> void:
	pass

# Sets mods at a beat
func setMod(beat : float, mods : Dictionary) -> void:
	easeMod(beat, 0.0, linear, mods)

# Moves mods to values, from what they are at this beat
func easeMod(beat : float, length : float, easing : Callable, mods : Dictionary) -> void:
	addChange(beat, length, easing, mods, false)

# Moves mods by an amount, from what they are at this beat
func addMod(beat : float, length : float, easing : Callable, mods : Dictionary) -> void:
	addChange(beat, length, easing, mods, true)

# A hit: adds an amount at once, which fades out. It goes over the changes of the same mod
func kickMod(beat : float, length : float, easing : Callable, mods : Dictionary) -> void:
	for mod in mods:
		if checkMod(mod):
			kicks.get_or_add(mod, []).append([beat, maxf(length, 0.001), easing, float(mods[mod])])

# A new mod: effect(value, point) moves point.x, point.y and point.z (px) from point.lane, point.distance (px before
# the judge line) and point.beat. It bends the lanes as well as the notes. Define it before using it
func defineMod(name : String, effect : Callable) -> void:
	customMods[name] = effect

# A copy of the field with the same notes, hidden until its "hide" mod goes back to 0. A mod with the name of a field
# before it ("b.zoomy") is only for this field, added to the mod of all the fields ("zoomy"). The played field is "a"
func addField(name : String) -> void:
	copies.append(name)
	setMod(-1000.0, {name + ".hide": 1.0})

# Beat of a time of the music (seconds, without the lead-in), to follow a song that does not keep its tempo.
# firstMeasure must be set before
func at(seconds : float) -> float:
	return rawBeat(seconds + QuaChart.LEAD_IN) - firstBeat()

# Easings, to give to the functions above
static func linear(p : float) -> float: return p
static func inQuad(p : float) -> float: return p * p
static func outQuad(p : float) -> float: return 1.0 - (1.0 - p) * (1.0 - p)
static func inOutQuad(p : float) -> float: return tween(p, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)
static func inCubic(p : float) -> float: return p * p * p
static func outCubic(p : float) -> float: return 1.0 - pow(1.0 - p, 3.0)
static func inOutCubic(p : float) -> float: return tween(p, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
static func inOutSine(p : float) -> float: return tween(p, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
static func inExpo(p : float) -> float: return tween(p, Tween.TRANS_EXPO, Tween.EASE_IN)
static func outExpo(p : float) -> float: return tween(p, Tween.TRANS_EXPO, Tween.EASE_OUT)
static func inOutExpo(p : float) -> float: return tween(p, Tween.TRANS_EXPO, Tween.EASE_IN_OUT)
static func outBack(p : float) -> float: return tween(p, Tween.TRANS_BACK, Tween.EASE_OUT)
static func outElastic(p : float) -> float: return tween(p, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
static func outBounce(p : float) -> float: return tween(p, Tween.TRANS_BOUNCE, Tween.EASE_OUT)

static func tween(p : float, transition : Tween.TransitionType, side : Tween.EaseType) -> float:
	return Tween.interpolate_value(0.0, 1.0, p, 1.0, transition, side)

# --- Timeline ---

func addChange(beat : float, length : float, easing : Callable, mods : Dictionary, relative : bool) -> void:
	for mod in mods:
		if checkMod(mod):
			var list : Array = changes.get_or_add(mod, [])
			list.append([beat, maxf(length, 0.0), easing, float(mods[mod]), relative, list.size()])

# A typo in a mod name is reported instead of doing nothing
func checkMod(mod : String) -> bool:
	if mod.contains(".") and (mod.get_slice(".", 0) == "a" or mod.get_slice(".", 0) in copies):
		return checkMod(mod.get_slice(".", 1))
	if mod in FIELD_MODS or mod in LANE_MODS or customMods.has(mod):
		return true
	if mod.right(1) in ["1", "2", "3", "4", "5", "6", "7", "8"] and mod.left(-1) in LANE_MODS + LANE_MOVES:
		return true
	push_error("Modchart: unknown mod \"%s\"" % mod)
	return false

# Builds the timeline once the chart is known: tempo changes [time, bpm] and start of the measures (seconds)
func prepare(bpms : Array, measures : Array) -> void:
	if ready:
		return
	ready = true
	measureTimes = measures
	var raw : float = 0.0
	for k in bpms.size():
		if k > 0:
			raw += (bpms[k][0] - bpms[k - 1][0]) * bpms[k - 1][1] / 60.0
		tempos.append([bpms[k][0], bpms[k][1], raw])
	build()
	origin = firstBeat()
	for mod in changes:
		var list : Array = changes[mod]
		list.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[5] < b[5]))
		var done : Array = []
		for change in list:
			# Each change starts from the value at its beat, even if the one before is not over
			var from : float = changeValue(done[-1], change[0]) if done else restValue(mod)
			done.append([change[0], change[1], change[2], from, from + change[3] if change[4] else change[3]])
		changes[mod] = done
	for mod in kicks:
		kicks[mod].sort_custom(func(a, b): return a[0] < b[0])
		kickLengths[mod] = kicks[mod].map(func(kick): return kick[1]).max()

func firstBeat() -> float:
	return rawBeat(measureTimes[clampi(firstMeasure, 0, measureTimes.size() - 1)]) if measureTimes else 0.0

static func restValue(mod : String) -> float:
	return DEFAULTS.get(mod.get_slice(".", 1) if mod.contains(".") else mod, 0.0)

func rawBeat(time : float) -> float:
	if tempos.is_empty():
		return time * 2.0
	var k : int = tempos.size() - 1
	while k > 0 and tempos[k][0] > time:
		k -= 1
	return tempos[k][2] + (time - tempos[k][0]) * tempos[k][1] / 60.0

# Beat of the modchart at a time of the song (seconds), a STOP of a BMS does not stop it
func beatAt(time : float) -> float:
	return rawBeat(time) - origin

static func changeValue(change : Array, beat : float) -> float:
	if beat >= change[0] + change[1]:
		return change[4]
	return lerpf(change[3], change[4], change[2].call((beat - change[0]) / change[1]))

# Index of the last event started at a beat, -1 before the first one
static func lastStarted(list : Array, beat : float) -> int:
	var low : int = 0
	var high : int = list.size()
	while low < high:
		var middle : int = (low + high) / 2
		if list[middle][0] <= beat:
			low = middle + 1
		else:
			high = middle
	return low - 1

# Value of a mod, it only depends on the beat
func valueAt(mod : String, beat : float) -> float:
	var value : float = restValue(mod)
	if changes.has(mod):
		var k : int = lastStarted(changes[mod], beat)
		if k >= 0:
			value = changeValue(changes[mod][k], beat)
	if kicks.has(mod):
		var k : int = lastStarted(kicks[mod], beat)
		while k >= 0 and beat - kicks[mod][k][0] < kickLengths[mod]:
			var kick : Array = kicks[mod][k]
			var progress : float = (beat - kick[0]) / kick[1]
			if progress < 1.0:
				value += kick[3] * (1.0 - kick[2].call(progress))
			k -= 1
	return value

# Fills values for a beat
func compute(beat : float) -> void:
	values.clear()
	for list in [changes, kicks]:
		for mod in list:
			if not values.has(mod):
				var value : float = valueAt(mod, beat)
				if value != restValue(mod):
					values[mod] = value

func value(mod : String) -> float:
	return values.get(mod, restValue(mod))

# --- Files ---

static func is_modchart(path : String) -> bool:
	return path.get_extension().to_lower() == EXTENSION

# Comments at the top of a modchart, {"chart": path, "title", "difficulty", "warning"}, empty for another script. The script is not run
static func read_header(path : String) -> Dictionary:
	var file : FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var header : Dictionary = {"title": "", "difficulty": "", "warning": ""}
	while not file.eof_reached():
		var line : String = file.get_line().strip_edges()
		if line != "" and not line.begins_with("#"):
			break
		for field in ["CHART", "TITLE", "DIFFICULTY", "WARNING"]:
			if line.begins_with("#" + field + " "):
				header[field.to_lower()] = line.substr(field.length() + 2).strip_edges()
	# The chart is a file of the same folder
	var chart : String = header.get("chart", "")
	if chart == "" or chart != chart.get_file() or is_modchart(chart):
		return {}
	header["chart"] = path.get_base_dir().path_join(chart)
	return header if FileAccess.file_exists(header["chart"]) else {}

# The chart file played: the one of a modchart, else the file itself
static func chart_path(path : String) -> String:
	return read_header(path).get("chart", "") if is_modchart(path) else path

# A script can do anything on this machine: it only runs once the player accepted this version of it
static func is_trusted(path : String) -> bool:
	var config : ConfigFile = ConfigFile.new()
	return config.load(TRUST_PATH) == OK and config.get_value("trusted", path.md5_text(), "") == FileAccess.get_md5(path)

static func trust(path : String) -> void:
	var config : ConfigFile = ConfigFile.new()
	config.load(TRUST_PATH)
	config.set_value("trusted", path.md5_text(), FileAccess.get_md5(path))
	config.save(TRUST_PATH)

# Runs the script of a modchart, null when it was not accepted or has an error (written in the console)
static func load_file(path : String) -> Modchart:
	if not is_trusted(path):
		return null
	# Compiled again each time, a modchart can be changed while the game is open
	var script : GDScript = GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path)
	if script.reload() != OK or not script.can_instantiate():
		return null
	var modchart = script.new()
	return modchart if modchart is Modchart else null
