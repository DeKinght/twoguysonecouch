class_name VoiceCodec
extends RefCounted
## Ściskanie głosu na czas podróży po sieci: IMA ADPCM, 4 bity na próbkę (24 kHz = 96 kb/s na mówiącego). Czysty GDScript, bez dodatków.
## Każda paczka ma w nagłówku stan dekodera, więc zgubiona nie psuje następnych.
##
## Paczka: numer (2 bajty), flagi (1), przewidywana próbka (2), indeks kroku (1), a dalej po dwie próbki w bajcie.

const HEADER: int = 6
const START: int = 1                 ## pierwsza paczka wypowiedzi
const END: int = 2                   ## ostatnia: po niej cisza

const STEPS: Array[int] = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143,
	157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272,
	2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385,
	24623, 27086, 29794, 32767]
const SHIFTS: Array[int] = [-1, -1, -1, -1, 2, 4, 6, 8]

## Policzone z góry dla każdej pary (krok, 4 bity): o ile zmienia się próbka i jaki jest następny krok (już razy 16).
static var _change: PackedInt32Array = _table(true)
static var _next: PackedInt32Array = _table(false)

## Stan nadajnika (odbiornik bierze swój z nagłówka).
var _guess: int = 0
var _row: int = 0


static func _table(change: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in STEPS.size():
		for code in 16:
			var size: int = code & 7
			var by: int = (STEPS[k] * (2 * size + 1)) >> 3
			out.append((-by if code & 8 else by) if change else clampi(k + SHIFTS[size], 0, STEPS.size() - 1) * 16)
	return out


func reset() -> void:
	_guess = 0
	_row = 0


## Próbki -1..1 (parzysta liczba) na gotową paczkę.
func pack(samples: PackedFloat32Array, number: int, flags: int) -> PackedByteArray:
	var out := PackedByteArray()
	var half: int = samples.size() >> 1
	out.resize(HEADER + half)
	out.encode_u16(0, number & 0xFFFF)
	out[2] = flags
	out.encode_s16(3, _guess)
	out[5] = _row >> 4
	var change: PackedInt32Array = _change
	var next: PackedInt32Array = _next
	var guess: int = _guess
	var row: int = _row
	var at: int = 0
	for i in half:
		var both: int = 0
		for part in 2:
			var off: int = clampi(int(samples[at] * 32767.0), -32768, 32767) - guess
			var code: int = 0
			if off < 0:
				code = 8
				off = -off
			code |= mini((off << 2) / STEPS[row >> 4], 7)
			guess = clampi(guess + change[row + code], -32768, 32767)
			row = next[row + code]
			both |= code << (part * 4)
			at += 1
		out[HEADER + i] = both
	_guess = guess
	_row = row
	return out


## Czy to w ogóle wygląda jak nasza paczka (przyszła od kogoś z sieci).
static func valid(packet: PackedByteArray, most: int) -> bool:
	return packet.size() > HEADER and (packet.size() - HEADER) * 2 <= most and packet[5] < STEPS.size()


static func number(packet: PackedByteArray) -> int:
	return packet.decode_u16(0)


static func flags(packet: PackedByteArray) -> int:
	return packet[2]


static func length(packet: PackedByteArray) -> int:
	return (packet.size() - HEADER) * 2


## Paczka z powrotem na klatki stereo dla AudioStreamGeneratora.
static func unpack(packet: PackedByteArray) -> PackedVector2Array:
	var half: int = packet.size() - HEADER
	var out := PackedVector2Array()
	out.resize(half * 2)
	var change: PackedInt32Array = _change
	var next: PackedInt32Array = _next
	var guess: int = packet.decode_s16(3)
	var row: int = packet[5] * 16
	var at: int = 0
	for i in range(HEADER, HEADER + half):
		var both: int = packet[i]
		var code: int = row + (both & 15)
		guess = clampi(guess + change[code], -32768, 32767)
		row = next[code]
		out[at] = Vector2.ONE * (guess / 32768.0)
		code = row + (both >> 4)
		guess = clampi(guess + change[code], -32768, 32767)
		row = next[code]
		out[at + 1] = Vector2.ONE * (guess / 32768.0)
		at += 2
	return out
