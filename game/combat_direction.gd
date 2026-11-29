extends RefCounted
# Presentation only: distance, lift, scale, tilt, trail.
const MOTION = {
	"Atacante":[34.0,-3.0,Vector2(1.12,1.04),5.0,"slash"],
	"Assassino":[48.0,-12.0,Vector2(1.16,0.95),8.0,"dash"],
	"Guardião":[12.0,1.0,Vector2(1.14,0.94),2.0,"guard"],
	"Mago":[2.0,-12.0,Vector2(1.06,1.14),0.0,"cast"],
	"Suporte":[0.0,-7.0,Vector2(1.04,1.12),0.0,"support"]
}
static func for_role(role: String) -> Array:
	return MOTION.get(role,MOTION["Atacante"])

static func camera_zoom(ultimate: bool, critical: bool) -> float:
	return 1.065 if ultimate else (1.035 if critical else 1.018)
