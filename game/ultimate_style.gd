extends RefCounted
# Visual signatures only; gameplay stays in battle.gd.
const SIGNATURES = {
	"astra":["lance", "#FFE2A1", 7, 1.2],
	"kael":["barrier", "#F4C66B", 6, 0.6],
	"lyra":["bloom", "#8FE6D9", 8, 0.7],
	"rune":["eclipse", "#B39AF3", 9, -0.8],
	"nyx":["slash", "#CA9CFF", 5, -1.3],
	"sol":["bloom", "#FFDF8C", 12, 0.8],
	"iris":["rain", "#F9D875", 15, 0.4],
	"orion":["barrier", "#A6C8F5", 8, -0.5],
	"vesta":["flame", "#F18A55", 14, 1.1],
	"selene":["wave", "#9FC9FF", 9, -0.9],
	"helios":["corona", "#FFE7A3", 16, 0.8],
	"umbra":["eclipse", "#DDA0FF", 14, -1.2],
	"aurel":["slash","#FFB65E",11,1.4],
	"seraphine":["wave","#C5B5FF",15,-1.2],
	"sentinel":["barrier", "#D9B575", 5, 0.5],
	"specter":["slash", "#BEA0FF", 7, -1.0],
	"watcher":["bloom", "#9DDDDC", 6, 0.6],
	"herald":["rain", "#F6CB81", 10, 0.5],
	"boss_solar":["corona", "#FFBF65", 20, 1.1],
	"boss_lunar":["barrier", "#C6B7FF", 14, -0.6],
	"boss_eclipse":["eclipse", "#E278AC", 20, -1.1]
}
static func for_id(id: String) -> Array:
	return SIGNATURES.get(id,["corona","#F4C66B",8,0.8])
