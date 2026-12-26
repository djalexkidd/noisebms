extends RefCounted
class_name ModPoint

# A point of a lane given to the mods made by a modchart (Modchart.defineMod()), which move x, y and z

# Lane (0~6 for the keys, 7 for the scratch) and its place from the left of the field (0~7)
var lane : int = 0
var place : int = 0
# Distance before the judge line (px) and current beat
var distance : float = 0.0
var beat : float = 0.0
# Position from the centre of the field (px), z goes toward the player
var x : float = 0.0
var y : float = 0.0
var z : float = 0.0
