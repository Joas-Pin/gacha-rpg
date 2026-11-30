extends RefCounted
# Idle frequency, breathing amplitude, lift, attack intensity, anticipation tilt, sigil points.
# Only presentation: no RNG or battle timing.
const PROFILES = {
	"astra":[2.4,0.018,1.5,1.0,4.0,6],
	"kael":[1.6,0.010,0.6,0.75,2.0,4],
	"lyra":[2.0,0.014,2.0,0.65,1.0,5],
	"rune":[1.9,0.012,2.8,0.9,2.0,7],
	"nyx":[3.0,0.012,1.2,1.1,6.0,3],
	"sol":[1.8,0.015,2.4,0.7,1.0,8],
	"iris":[2.2,0.016,2.8,0.9,2.0,9],
	"orion":[1.5,0.009,0.5,0.8,2.5,6],
	"vesta":[2.8,0.019,1.6,1.1,5.0,5],
	"selene":[1.7,0.014,3.0,0.7,1.0,7],
	"helios":[1.4,0.012,0.8,0.85,3.0,8],
	"umbra":[1.6,0.013,3.4,0.95,2.0,10],
	"aurel":[3.2,0.014,1.3,1.15,7.0,4],
	"seraphine":[2.5,0.017,1.8,1.05,5.5,9]
}
static func for_id(id: String) -> Array:
	return PROFILES.get(id,[2.0,0.012,1.0,1.0,3.0,6])

static func idle(id: String,time: float,slot: int) -> Vector3:
	var p: Array = for_id(id)
	var wave: float = sin(time*float(p[0])+float(slot)*0.8)
	return Vector3(1.0,1.0+float(p[1])*wave,-float(p[2])*(1.0+wave))

static func action_duration(speed: int) -> float:
	return 0.28/float(clampi(speed,1,4))
