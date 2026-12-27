class_name PokerGame
extends CasinoGame


func _init() -> void:
	super("poker")


## Które karty warto zostawić: gotowy układ, cztery do koloru albo strita, pary, a jak nic nie ma - do dwóch figur.
static func advice(hand: Array) -> Array:
	var h: int = CasinoCatalog.poker_hand(hand)
	if h >= 3:
		return hand.duplicate()
	var rank: Dictionary = {}
	var suit: Dictionary = {}
	for c: int in hand:
		rank[c / 4] = int(rank.get(c / 4, 0)) + 1
		suit[c % 4] = int(suit.get(c % 4, 0)) + 1
	if h < 0:
		for s: int in suit:
			if suit[s] == 4:
				return hand.filter(func(c: int) -> bool: return c % 4 == s)
	var pairs: Array = hand.filter(func(c: int) -> bool: return rank[c / 4] >= 2)
	if not pairs.is_empty():
		return pairs
	var r: Array = rank.keys()
	r.sort()
	for i in 2:
		if r[i + 3] - r[i] == 3:
			return hand.filter(func(c: int) -> bool: return c / 4 >= r[i] and c / 4 <= r[i + 3])
	return hand.filter(func(c: int) -> bool: return c / 4 >= 9).slice(0, 2)
