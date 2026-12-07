extends RefCounted
## One enemy. Sim owns the gameplay fields; the fields under "Presentation" are
## smoothing state the view writes so the sim stays render-free.

var kind: String
var pos: Vector2
var hp: float
var max_hp: float
var speed: float
var contact: float
var threat: int
var radius: float
var armored: bool
var flying: bool
var tutorial := false
var dead := false
var lit := false # centre inside any beam this frame

# Presentation
var reveal := 0.0
var flash_left := 0.0
var flash_cooldown := 0.0
var anim := 0.0
