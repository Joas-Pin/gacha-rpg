extends RefCounted
# Offline progression. UTC day; never move the reward day backwards.
const RELICS = [
	["Lâmina do Alvorecer","R",0,4,0,2],
	["Broche Lunar","R",18,0,2,3],
	["Escudo do Arconte","SR",30,0,4,4],
	["Orbe das Estrelas","SR",0,7,0,6],
	["Coração Lunar","SR",36,0,3,8],
	["Coroa do Eclipse","SSR",45,8,4,12]
]
const DAILY = [
	["wins","Vencer 3 batalhas",3,60,0],
	["pulls","Invocar 1 herói",1,30,0],
	["upgrades","Melhorar 1 herói",1,40,0]
]
const ACHIEVEMENTS = [
	["chapter1","Vencer o Arconte Solar",4,100,50],
	["chapter2","Vencer o Guardião Lunar",8,150,50],
	["chapter3","Vencer o Senhor do Eclipse",12,250,100],
	["collection","Obter 8 heróis",8,100,50]
]
static func day() -> int:
	return floori(Time.get_unix_time_from_system()/86400.0)
