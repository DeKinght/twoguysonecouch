class_name BaccaratGame
extends CasinoTable
## Bakarat: obstawiasz gracza, bankiera albo remis. Kto bliżej dziewiątki, ten wygrywa; dobieranie trzeciej karty idzie samo (CasinoCatalog.bac_deal).

const TOP: float = 0.7815
const FIELDS: Array[Vector3] = [Vector3(-0.47, TOP, 0.19), Vector3(0, TOP, 0.19), Vector3(0.47, TOP, 0.19)]
const TIMES: Array = [[0.3, 1.1, 2.7], [0.7, 1.5, 3.6]]

var _table: CasinoCards
var _nums: Array[Label3D] = []


func _init() -> void:
	super("bakarat")


func _ready() -> void:
	super()
	thing("stol_karciany")
	art("bakarat_sukno", Vector2(1.80, 0.94), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, TOP - 0.0005, 0)), 0.0, true)
	_table = CasinoCards.make(self)
	for i in 2:
		_nums.append(label(Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.25), Vector3(-0.13 if i == 0 else 0.13, TOP + 0.02, -0.22)), 120, Color.WHITE, 30))
	MiniSeat.make(self, Vector3(0, 0.42, 0), Vector3(2.1, 0.86, 1.2), -1, true)
	CasinoDealer.make(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.92)), CasinoDealer.CROUPIER, _deal)


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, [0.0, -0.35, 0.35][seat]), Vector3([0.0, -0.78, 0.78][seat], 0, [1.0, 1.0, 1.0][seat]))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.80, 0.94)).looking_at(Vector3(0, 0.78, 0.01), Vector3.UP)


func options() -> Dictionary:
	var out: Dictionary = {}
	for i in 3:
		var k: String = ["gracz", "remis", "bankier"][i]
		out[k] = {"at": FIELDS[i] + Vector3(0.14, 0, -0.05), "mid": FIELDS[i], "size": Vector2(0.426, 0.206), "r": 135.0, "name": ["Player", "Tie", "Banker"][i], "mult": CasinoCatalog.BAC_PAY[k]}
	return out


func server_roll() -> Variant:
	return CasinoCatalog.bac_deal(CasinoCatalog.shoe(rng, 8))


func pays(option: String, out: Variant) -> float:
	return CasinoCatalog.bac_pay(option, out)


func play_time(out: Variant) -> float:
	return 4.6 if out[1].size() == 3 else (3.8 if out[0].size() == 3 else 2.6)


func on_play() -> void:
	play("tasowanie", Vector3(0.7, 0.9, -0.2), -6.0)
	for s in 2:
		for i in outcome[s].size():
			_table.lay("%d_%d" % [s, i], outcome[s][i], Vector3((-0.40 if s == 0 else 0.40) + (i - 1) * 0.125, TOP + 0.002, -0.22), TIMES[s][i])


func on_show() -> void:
	var a: int = CasinoCatalog.bac_value(outcome[0])
	var b: int = CasinoCatalog.bac_value(outcome[1])
	if me >= 0 and int(wins.get(seats[me], 0)) == 0:
		hud.pop("TIE" if a == b else ("PLAYER" if a > b else "BANKER"))


func on_bets() -> void:
	if phase_t < 0.05:
		_table.clear()


func frame(delta: float) -> void:
	super(delta)
	for s in 2:
		var seen: Array = []
		if phase != BET and outcome != null:
			for i in outcome[s].size():
				if phase == SHOW or phase_t > TIMES[s][i] + CasinoCards.FLY:
					seen.append(outcome[s][i])
		_nums[s].text = str(CasinoCatalog.bac_value(seen)) if not seen.is_empty() else ""


func _deal(m: WorkerMotion, t: float) -> void:
	croupier(m, t, phase == PLAY)


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	table_pose(m, t, seat, 0.86)
