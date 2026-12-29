extends Node
# Stands in for the player while fixed views are photographed.
var game: Node
var at := Transform3D()
var hidden_in := {}
var swim := false
var busy := false
var on := false
var zone := "none"
var x := 0.0
var y := 0.0
var h := 0.0
var yaw := 0.0
func tick(_dt: float) -> void: pass
func view(_dt: float) -> Transform3D: return at
func marks() -> void: pass

func fov() -> float: return Settings.saved.fov
