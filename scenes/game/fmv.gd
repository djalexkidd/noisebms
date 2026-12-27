extends Node2D
class_name Fmv

# Video (FMV) between the playfields like in IIDX, in sync with the song.
# A BMS gives its videos (BmsChart.videos), any chart can have a video file with its name, or the name of its music.

# Tried in this order when the extension given by the chart is missing
const EXTENSIONS : Array = ["mp4", "webm", "mkv", "avi", "wmv", "mpg", "mpeg", "m4v", "mov", "flv", "ogv"]
# The only format Godot plays without ffmpeg (web, Android)
const NATIVE_EXTENSION : String = "ogv"
const SHADER : Shader = preload("res://scripts/fmv/fmv.gdshader")
# A video is opened this long before its start (seconds)
const PRELOAD : float = 3.0

# Playfield giving the song time, and the room for the video
var field : Playfield
var area : Rect2
# Videos of the song in time order: {time, path}, seconds with the lead-in
var videos : Array = []

# Next video to open, the one opened ahead and the one on screen: {time, decoder} or {time, native}
var next : int = 0
var waiting : Dictionary = {}
var shown : Dictionary = {}
var picture : TextureRect
var planes : Array[ImageTexture] = []

# Videos of a chart, empty if there are none that can be played here
static func find(chartPath : String, chart : BmsChart) -> Array:
	var dir : String = chartPath.get_base_dir()
	var found : Array = []
	if chart and not chart.videos.is_empty():
		var files : Dictionary = {}
		BmsPlayer.indexFiles(dir, "", files)
		for video in chart.videos:
			var path : String = pick(dir, video["file"], files)
			if path != "":
				found.append({"time": video["time"], "path": path})
	if not found.is_empty():
		return found
	# Without a video in the chart: a file with the same name, in the same folder
	var names : Array = [chartPath.get_file()]
	if chartPath.get_extension().to_lower() == "qua":
		# All the difficulties of a song have the same music
		var qua : QuaChart = QuaChart.load_file(chartPath)
		if qua and qua.audioFile != "":
			names.append(qua.audioFile)
	var siblings : Dictionary = {}
	for file in DirAccess.get_files_at(dir):
		siblings.get_or_add(file.get_basename().to_lower(), []).append(file)
	for file in names:
		var path : String = pick(dir, file, siblings)
		if path != "":
			return [{"time": QuaChart.LEAD_IN, "path": path}]
	return []

# Video file with this name in the files of the folder (BmsPlayer.indexFiles()), whatever its case and its extension
static func pick(dir : String, file : String, files : Dictionary) -> String:
	file = file.replace("\\", "/").trim_prefix("./")
	var extensions : Array = EXTENSIONS.duplicate()
	var wanted : String = file.get_extension().to_lower()
	if wanted in extensions:
		extensions.erase(wanted)
		extensions.push_front(wanted)
	if FmvDecoder.find_program() == "":
		extensions = [NATIVE_EXTENSION]
	for extension in extensions:
		for candidate in files.get(file.get_basename().to_lower(), []):
			if candidate.get_extension().to_lower() == extension:
				return dir.path_join(candidate)
	return ""

func _ready() -> void:
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.hide()
	add_child(picture)

func _exit_tree() -> void:
	closeVideo(waiting)
	closeVideo(shown)

func _process(_delta : float) -> void:
	var pos : float = field.currentSongPos
	if waiting.is_empty() and next < videos.size() and pos >= videos[next]["time"] - PRELOAD:
		waiting = openVideo(videos[next])
		next += 1
	if not waiting.is_empty() and pos >= waiting["time"]:
		closeVideo(shown)
		shown = waiting
		waiting = {}
		planes.clear()
		picture.hide()
		if shown.has("native"):
			shown["native"].play()
	if shown.is_empty():
		return
	if shown.has("native"):
		showNative(shown["native"])
	else:
		showFrame(shown["decoder"], pos - shown["time"])

func openVideo(video : Dictionary) -> Dictionary:
	if FmvDecoder.find_program() != "":
		var decoder : FmvDecoder = FmvDecoder.new()
		decoder.open(video["path"])
		return {"time": video["time"], "decoder": decoder}
	var stream : VideoStreamTheora = VideoStreamTheora.new()
	stream.file = video["path"]
	var player : VideoStreamPlayer = VideoStreamPlayer.new()
	player.stream = stream
	player.volume = 0.0
	# Only its texture is used
	player.modulate.a = 0.0
	add_child(player)
	return {"time": video["time"], "native": player}

func closeVideo(video : Dictionary) -> void:
	if video.has("decoder"):
		video["decoder"].close()
	elif video.has("native"):
		video["native"].queue_free()
	video.clear()

func showFrame(decoder : FmvDecoder, time : float) -> void:
	var frame : PackedByteArray = decoder.takeFrame(time)
	if frame.is_empty():
		if decoder.isOver(time):
			picture.hide()
			closeVideo(shown)
		return
	var size : Vector2i = decoder.size
	var half : Vector2i = size / 2
	var start : int = FmvDecoder.FRAME_HEADER
	var first : bool = planes.is_empty()
	for k in 3:
		var plane : Vector2i = size if k == 0 else half
		var length : int = plane.x * plane.y
		var image : Image = Image.create_from_data(plane.x, plane.y, false, Image.FORMAT_R8, frame.slice(start, start + length))
		start += length
		if first:
			planes.append(ImageTexture.create_from_image(image))
		else:
			planes[k].update(image)
	if first:
		var shader : ShaderMaterial = ShaderMaterial.new()
		shader.shader = SHADER
		for k in 3:
			shader.set_shader_parameter(["plane_y", "plane_u", "plane_v"][k], planes[k])
		picture.material = shader
		picture.texture = planes[0]
		fit(size)

func showNative(player : VideoStreamPlayer) -> void:
	if not player.is_playing():
		picture.hide()
		closeVideo(shown)
		return
	var texture : Texture2D = player.get_video_texture()
	if not picture.visible and texture and texture.get_width() > 0:
		picture.material = null
		picture.texture = texture
		fit(texture.get_size())

# As big as possible in the area, with its proportions
func fit(size : Vector2) -> void:
	picture.size = size * minf(area.size.x / size.x, area.size.y / size.y)
	picture.position = area.get_center() - picture.size / 2.0
	picture.show()
