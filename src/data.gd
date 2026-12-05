class_name Data
## Static game data, ported 1:1 from the HTML prototype.

const RAR := ["", "일반", "희귀", "영웅", "전설"]
const RCOL := ["", "#b8c1d9", "#4da3ff", "#c46bff", "#ffb627"]

const TAG := {
	"proj": {"n": "투사체", "c": "#cfc6ff", "t": [3, 7], "d": ["탄속·탄 크기 +30%", "탄환이 적 사이를 2회 튕김"]},
	"fire": {"n": "화염", "c": "#ff6a3d", "t": [3, 7], "d": ["화상 피해 +60%", "폭발 범위 +40%, 폭발이 화상을 남김"]},
	"bolt": {"n": "번개", "c": "#ffe14d", "t": [3, 7], "d": ["연쇄 대상 +2", "번개 피해 +80%, 낙뢰 주기 절반"]},
	"frost": {"n": "서리", "c": "#7fd8ff", "t": [3, 7], "d": ["둔화 +15%, 오라 범위 +25%", "적중 시 12% 빙결, 빙결된 적 받는 피해 +50%"]},
	"orbit": {"n": "궤도", "c": "#ff5fb4", "t": [3, 7], "d": ["칼날 +1개", "칼날 크기 2배, 회전 속도 +50%"]},
	"core": {"n": "기본", "c": "#a9b0cc", "t": [], "d": []},
}

const AUG := [
	{"id": "multi", "n": "다중 시전", "tag": "proj", "max": 6},
	{"id": "pierce", "n": "관통 탄두", "tag": "proj", "max": 6},
	{"id": "haste", "n": "속사", "tag": "proj", "max": 6},
	{"id": "ignite", "n": "점화", "tag": "fire", "max": 6},
	{"id": "blast", "n": "폭발 탄두", "tag": "fire", "max": 6},
	{"id": "pyre", "n": "연쇄 화장", "tag": "fire", "max": 6},
	{"id": "chain", "n": "연쇄 번개", "tag": "bolt", "max": 6},
	{"id": "storm", "n": "뇌우", "tag": "bolt", "max": 6},
	{"id": "aura", "n": "서리 오라", "tag": "frost", "max": 6},
	{"id": "shard", "n": "빙결 파편", "tag": "frost", "max": 6},
	{"id": "orbit", "n": "궤도 칼날", "tag": "orbit", "max": 6},
	{"id": "saw", "n": "회전 톱날", "tag": "orbit", "max": 6},
	{"id": "power", "n": "마력 증폭", "tag": "core", "max": 6},
	{"id": "crit", "n": "급소 간파", "tag": "core", "max": 6},
	{"id": "vamp", "n": "흡혈", "tag": "core", "max": 6},
	{"id": "vital", "n": "강철 심장", "tag": "core", "max": 6},
	{"id": "swift", "n": "질풍", "tag": "core", "max": 6},
	{"id": "greed", "n": "탐욕", "tag": "core", "max": 6},
	{"id": "nova", "n": "초신성", "tag": "core", "max": 1, "leg": true},
	{"id": "split", "n": "분열탄", "tag": "proj", "max": 1, "leg": true},
	{"id": "hole", "n": "사건의 지평선", "tag": "core", "max": 1, "leg": true},
	{"id": "overload", "n": "과부하", "tag": "bolt", "max": 1, "leg": true},
	{"id": "phoenix", "n": "불사조", "tag": "fire", "max": 1, "leg": true},
	{"id": "frenzy", "n": "광란", "tag": "core", "max": 1, "leg": true},
	{"id": "insight", "n": "선견", "tag": "core", "max": 2},
	{"id": "akasha", "n": "아카식 레코드", "tag": "core", "max": 1, "leg": true},
	{"id": "glacier", "n": "절대영도", "tag": "frost", "max": 1, "leg": true},
]
const HEAL_CARD := {"id": "heal", "n": "재정비", "tag": "core", "max": 99}

const ET := {
	"grunt": {"r": 11.0, "hp": 14.0, "spd": 64.0, "dmg": 8.0, "xp": 1, "col": "#6d5ae6", "sh": 0},
	"runner": {"r": 8.0, "hp": 8.0, "spd": 128.0, "dmg": 6.0, "xp": 1, "col": "#e0457b", "sh": 1},
	"tank": {"r": 19.0, "hp": 75.0, "spd": 42.0, "dmg": 15.0, "xp": 4, "col": "#2fa39a", "sh": 2},
	"elite": {"r": 26.0, "hp": 600.0, "spd": 72.0, "dmg": 20.0, "xp": 40, "col": "#ff9f1c", "sh": 3, "big": true},
	"boss": {"r": 54.0, "hp": 5000.0, "spd": 56.0, "dmg": 30.0, "xp": 250, "col": "#ff3b5c", "sh": 4, "big": true},
}

const BOSSES := [
	{"t": 150.0, "n": "파수꾼 가르", "hp": 4500.0},
	{"t": 300.0, "n": "쌍두 포식자", "hp": 16000.0},
	{"t": 480.0, "n": "심연의 군주", "hp": 45000.0, "final": true},
]

const MILES := [[25, "좋아!", "#cfc6ff"], [50, "학살 시작", "#7ef0ff"], [100, "폭주!", "#ffe14d"], [200, "대재앙!!", "#ff9f1c"], [400, "신의 영역", "#ff5fb4"], [800, "증강 초월", "#ffffff"]]


static func desc(id: String, l: int) -> String:
	match id:
		"multi": return "마력탄을 한 번에 %d발 발사" % (1 + l)
		"pierce": return "마력탄이 적 %d명을 더 관통" % l
		"haste": return "공격 속도 +%d%%" % (18 * l)
		"ignite": return "적중한 적을 3초간 태움 (초당 %d)" % (7 * l)
		"blast": return "적중 시 반경 %d 폭발" % (38 + 8 * l)
		"pyre": return "처치 시 %d%% 확률로 시체 폭발. 폭발이 또 폭발을 부릅니다" % (20 + 10 * l)
		"chain": return "적중 시 번개가 %d명에게 튐" % (l + 1)
		"storm": return "%.1f초마다 낙뢰 %d개" % [3.2 - 0.3 * l, l + 1]
		"aura": return "반경 %d 안의 적 둔화, 초당 %d 피해" % [70 + 16 * l, 6 * l]
		"shard": return "처치 시 얼음 파편 %d개 폭산" % (l + 2)
		"orbit": return "주위를 도는 칼날 %d개" % (l + 1)
		"saw": return "바깥 궤도에 큰 톱날 %d개, 칼날 피해 +%d%%" % [ceili(l / 2.0), 15 * l]
		"power": return "모든 피해 +%d%%" % (18 * l)
		"crit": return "치명타 %d%%, 치명 피해 ×%.1f" % [5 + 8 * l, 2 + 0.2 * l]
		"vamp": return "처치마다 체력 %.1f 회복" % (0.4 * l)
		"vital": return "최대 체력 +%d, 즉시 회복" % (25 * l)
		"swift": return "이동 속도 +%d%%, 흡수 범위 +%d%%" % [10 * l, 40 * l]
		"greed": return "경험치 획득 +%d%%" % (15 * l)
		"nova": return "7초마다 화면 전체를 휩쓰는 충격파"
		"split": return "마력탄이 첫 적중 시 3갈래로 분열"
		"hole": return "치명타의 12%가 적을 빨아들이는 블랙홀을 만듦"
		"overload": return "모든 폭발이 번개 3줄기를 방출"
		"phoenix": return "쓰러지면 부활하며 대폭발 (60초 재충전)"
		"frenzy": return "콤보 25마다 공격 속도 +10% (최대 +150%)"
		"insight": return "증강 선택지 +%d장" % l
		"akasha": return "증강 선택지 +1장, 전설 증강이 더 자주 등장"
		"glacier": return "5초마다 화면의 적 전부를 1.2초 빙결"
		"heal": return "체력 완전 회복"
	return ""


## Permanent upgrades bought between runs with shards (plan B).
const UPG := [
	{"id": "vit", "n": "생명력", "d": "최대 체력 +10", "max": 10, "base": 60},
	{"id": "might", "n": "위력", "d": "모든 피해 +5%", "max": 10, "base": 80},
	{"id": "wis", "n": "지혜", "d": "경험치 +6%", "max": 10, "base": 70},
	{"id": "armor", "n": "방어", "d": "받는 피해 -4%", "max": 5, "base": 90},
	{"id": "magnet", "n": "인력", "d": "흡수 범위 +15%", "max": 5, "base": 50},
	{"id": "luck", "n": "행운", "d": "전설 증강 등장 +20%", "max": 5, "base": 120},
	{"id": "reroll", "n": "재고", "d": "다시 뽑기 +1", "max": 3, "base": 150},
	{"id": "start", "n": "선물", "d": "시작할 때 희귀 이상 증강 1장", "max": 1, "base": 300},
	{"id": "slot", "n": "각인", "d": "각인 칸 +1", "max": 3, "base": 250},
]


static func upg_cost(u: Dictionary, lvl: int) -> int:
	return roundi(u.base * pow(1.6, lvl))


## Idle (main screen) upgrades bought with gold. No cap unless "max" is set.
## Reset on prestige. Cost = base * grow^level.
const GUP := [
	{"id": "atk", "n": "공격력", "d": "피해 +10%", "base": 10, "grow": 1.15},
	{"id": "rate", "n": "공격 속도", "d": "공격 속도 +4%", "base": 15, "grow": 1.17},
	{"id": "hp", "n": "체력", "d": "최대 체력 +15", "base": 10, "grow": 1.15},
	{"id": "crit", "n": "치명", "d": "치명타 +1%", "base": 40, "grow": 1.2, "max": 60},
	{"id": "multi", "n": "다중 발사", "d": "마력탄 +1발", "base": 300, "grow": 4.0, "max": 8},
	{"id": "pierce", "n": "관통", "d": "관통 +1", "base": 500, "grow": 4.0, "max": 6},
]


static func gup_cost(u: Dictionary, lvl: int) -> float:
	return roundf(u.base * pow(u.grow, lvl))
