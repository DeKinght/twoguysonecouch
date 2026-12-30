class_name SpeedMeter
extends Node
## Czy to gra jest ciężka, czy komputer zwolnił (F3). Laptop przegrzany albo na słabym zasilaniu zbija zegary procesora i karty kilka
## razy, i wtedy każda liczba w F3 rośnie naraz, choć gra robi to samo. Procesor: stała, krótka pętla porównana z najszybszą na tym
## komputerze. Karta: to, co mówi o sobie sterownik NVIDII (nvidia-smi, tylko w wersji deweloperskiej); przy innych kartach tej linii nie ma.
## Mierzy tylko przy włączonym F3 i chwilę po starcie gry, żeby znać prędkość na zimno.

const EVERY: float = 0.5             ## [s] między pomiarami procesora
const CARD_EVERY: float = 3.0
const LOOPS: int = 10000
const CARD_FULL: float = 0.9         ## zajęta w tylu: Windows trzyma resztę w zwykłej pamięci, a karta czeka na nią przy każdym rysowaniu
const KEEP: int = 4                  ## najlepszy z tylu ostatnich: pojedynczy pomiar może trafić na przerwę systemu
const ASK: PackedStringArray = ["--query-gpu=clocks.gr,clocks.max.gr,temperature.gpu,power.draw,memory.used,memory.total,clocks_throttle_reasons.active",
	"--format=csv,noheader,nounits"]
## Powody zwolnienia karty: bit z nvidia-smi -> opis.
const WHY: Dictionary = {0x20: "heat", 0x40: "heat", 0x04: "power limit", 0x80: "weak power supply", 0x08: "hardware slowdown"}

signal best_changed(ms: float)

var watching: bool = false
var best_ms: float = 0.0             ## najszybsza pętla w historii tego komputera (Settings ją zapisuje), 0 = jeszcze nieznana
var card: String = ""
var _recent: Array[float] = []
var _wait: float = 2.0
var _card_wait: float = 0.0
var _start_left: int = KEEP
var _asking: int = -1
var _no_card: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_no_card = not OS.is_debug_build() or not RenderingServer.get_video_adapter_vendor().containsn("nvidia")


func _process(delta: float) -> void:
	if not watching and _start_left <= 0:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_start_left -= 1
		_note(minf(loop_ms(), loop_ms()))
	if not watching or _no_card:
		return
	_card_wait -= delta
	if _asking >= 0:
		if WorkerThreadPool.is_task_completed(_asking):
			WorkerThreadPool.wait_for_task_completion(_asking)
			_asking = -1
	elif _card_wait <= 0.0:
		_card_wait = CARD_EVERY
		_asking = WorkerThreadPool.add_task(_ask_card, false, "nvidia-smi")


func _exit_tree() -> void:
	if _asking >= 0:
		WorkerThreadPool.wait_for_task_completion(_asking)
		_asking = -1


## Stała porcja liczenia [ms].
static func loop_ms() -> float:
	var t0: int = Time.get_ticks_usec()
	var x: float = 1.0
	for i in LOOPS:
		x = x * 1.0000001 + float(i & 7) * 0.5
	return (Time.get_ticks_usec() - t0) / 1000.0 if x > 0.0 else 0.0


func _note(ms: float) -> void:
	_recent.append(ms)
	if _recent.size() > KEEP:
		_recent.pop_front()
	if ms > 0.0 and (best_ms <= 0.0 or ms < best_ms * 0.97):
		best_ms = ms
		best_changed.emit(ms)


## Prędkość procesora teraz: 1.0 = tyle, co w najlepszej chwili na tym komputerze.
func cpu_speed() -> float:
	return minf(best_ms / float(_recent.min()), 1.0) if not _recent.is_empty() and best_ms > 0.0 else 1.0


func _ask_card() -> void:
	var out: Array = []
	var code: int = OS.execute("nvidia-smi", ASK, out)
	_got_card.call_deferred(card_text(String(out[0])) if code == 0 and not out.is_empty() else "")


func _got_card(text: String) -> void:
	card = text
	_no_card = text == ""


## Wiersz z nvidia-smi na tekst do F3. Laptopy często nie podają części pól („[N/A]”).
static func card_text(line: String) -> String:
	var f: PackedStringArray = line.strip_edges().get_slice("\n", 0).split(",")
	if f.size() < 7:
		return ""
	for i in f.size():
		f[i] = f[i].strip_edges()
	if not f[0].is_valid_float():
		return ""
	var parts := PackedStringArray()
	parts.append("%s of %s MHz" % [f[0], f[1]] if f[1].is_valid_float() else "%s MHz" % f[0])
	if f[2].is_valid_float():
		parts.append("%s°C" % f[2])
	if f[3].is_valid_float():
		parts.append("%.0f W" % f[3].to_float())
	if f[4].is_valid_float() and f[5].is_valid_float():
		parts.append("memory of all programs %.1f of %.1f GB" % [f[4].to_float() / 1024.0, f[5].to_float() / 1024.0])
	var bits: int = f[6].hex_to_int() if f[6].begins_with("0x") else 0
	var why := PackedStringArray()
	for bit: int in WHY:
		if bits & bit and not why.has(WHY[bit]):
			why.append(WHY[bit])
	if not why.is_empty():
		parts.append("slowed down by: " + ", ".join(why))
	var full: bool = f[4].is_valid_float() and f[5].is_valid_float() and f[4].to_float() > f[5].to_float() * CARD_FULL
	return ", ".join(parts) + ("\nCARD MEMORY IS FULL: Windows may keep part of the picture in slow RAM. Close other programs, the Godot editor too" if full else "")


func text() -> String:
	var s: String = "CPU speed: %d%% of its best on this PC (test loop %.2f ms)" % [roundi(cpu_speed() * 100.0), float(_recent.min()) if not _recent.is_empty() else 0.0]
	if card != "":
		s += "\nCard now: " + card
	return s
