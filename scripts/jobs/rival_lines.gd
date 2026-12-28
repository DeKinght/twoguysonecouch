class_name RivalLines
extends RefCounted
## Co gada ekipa konkurencji (RivalCrew). {firma} - ich firma, {rzecz} - to, co niosą albo co im zabrano.
## Kwestie wspólne są bez końcówek rodzaju (mówi je i kark, i pani Tonya); swoje ma część postaci (BY_VARIANT).

const LINES: Dictionary = {
	"arrive": [
		"Good morning, {firma} here! We came for that junk too!",
		"Quick, quick! Before these amateurs catch on!",
		"This is the address! If it's not nailed down, we take it!",
		"The client changed their mind! They just don't know it yet!",
		"Relax, we're only helping! Into OUR van!",
		"{firma}, express transport! Your furniture, our van!",
	],
	"take": [
		"The {rzecz}? I'm on it! First come, first served!",
		"Oh, a {rzecz}! That'll sell nicely!",
		"Nobody's watching it, so it's nobody's!",
		"Shh, act like it's ours!",
		"The {rzecz} rides with us! No invoice!",
		"The client won't mind. The client's not looking.",
	],
	"duo": [
		"Grab the other end! On three! Three!",
		"Your left! YOUR left, damn it! Your other your left!",
		"I'm walking backwards, so tell me if something's coming! Not now, earlier!",
		"This is heavy as hell! So, it's expensive!",
		"Watch the door frame! Ah, screw the door frame, it's not ours!",
	],
	"loaded": [
		"Got it! Next!",
		"The {rzecz}'s already in the van. This job does itself!",
		"There's still tons of room, keep it coming!",
		"And that's what you call logistics!",
	],
	"grabbed": [
		"Hey! Give that back, it's already ours!",
		"Leave it! We stole that first!",
		"Hands off, you thief! You're stealing our stolen goods!",
		"Hello! That {rzecz}'s our merchandise now!",
	],
	"shove": [
		"Get the hell away from our van!",
		"There! With compliments from {firma}!",
		"Damn, moving is a contact sport!",
		"And that's for poaching our client!",
	],
	"knocked": [
		"Ow! That's a workplace accident! I took the safety course!",
		"Ow, my back! I need that for work!",
		"That wasn't in the contract! There isn't a contract!",
		"Touch me one more time and you'll be sorry!",
	],
	"partner": [
		"Hey! What are you doing to my guy?!",
		"Great, now who's going to take the other end?!",
		"Get up, get up! We're paid by the piece!",
		"You'd hit a mover? A MOVER?! You've got no heart!",
	],
	"beaten": [
		"Okay, okay! We're leaving! They don't pay me enough for this!",
		"Screw it, I'm going back to the warehouse!",
		"Not another step without a hard hat and hazard pay!",
		"These guys are insane! To the van!",
	],
	"inside": [
		"Get the hell out of our van!",
		"Hey, this isn't a cab! Out!",
		"We don't take passengers!",
	],
	"leave": [
		"That's enough! We're packing up!",
		"To the van! Before they call the cops!",
		"Shift's over! Thanks for your cooperation, suckers!",
	],
	"give_up": [
		"Take your junk and choke on it!",
		"Here! It was garbage anyway!",
		"Okay, we're giving it back! Just stop hitting us!",
	],
	"escape": [
		"See you on the job board, losers!",
		"Thanks for loading us up! Tell your friends!",
		"{firma} says hi! Bye!",
	],
	"rammed": [
		"Hey! This van's a lease!",
		"Are you out of your mind?! There's furniture back there!",
		"The tailgate's open! Shit, the TAILGATE!",
	],
	"empty": [
		"There's nothing here, they took it all already!",
		"We're late, damn it. Turn around!",
	],
	"talk": [
		"We just work here. Papers? What papers?",
		"I don't talk to the competition. The boss said so.",
		"This is, uh... furniture service. We're taking it to be washed.",
		"You carry, I carry, we all carry. What's with the nerves?",
	],
}

## Swoje kwestie: rodzaj postaci (Pedestrian.VARIANTS) -> klucz -> linijki.
const BY_VARIANT: Dictionary = {
	"ziomek": {
		"take": ["Yo, the {rzecz}'s coming with me, no hard feelings!"],
		"knocked": ["Bro, you don't do that, come on!"],
		"beaten": ["Okay, homie, peace, I'm out!"],
	},
	"kark": {
		"take": ["I'll do this with one hand. Watch."],
		"grabbed": ["Give it back, or I'll rip out your mustache! You don't have one? You'll grow one, and I'll rip it out!"],
		"beaten": ["I've got a shoulder injury! From the gym, not from you!"],
	},
	"grubas": {
		"take": ["I'm taking the {rzecz}. And then I'm taking a break."],
		"knocked": ["My sandwich! I was lying on it!"],
		"beaten": ["I'm done! I've run enough for the whole year!"],
	},
	"nerd": {
		"take": ["According to the spreadsheet, the {rzecz} has no owner. I made the spreadsheet."],
		"knocked": ["My glasses! That's an attack on medical equipment!"],
		"beaten": ["Probability of success has dropped to zero. Running!"],
	},
	"tonya": {
		"take": ["Uh-huh, the {rzecz}'s riding with me, don't look at me like that!"],
		"knocked": ["Oh, HELL no! Do you know what this hair costs?!"],
		"beaten": ["Whatever! I'm only filling in here anyway!"],
	},
	"boss": {
		"take": ["Easy. The boss is taking that. No rush."],
		"knocked": ["Yo... you got dirt on my work suit. That was a mistake."],
		"beaten": ["Okay. A boss knows when to leave the stage."],
	},
	"taryfiarz": {
		"take": ["Amigo, that {rzecz} already ordered a cab!"],
		"knocked": ["¡Ay, caramba! The meter's running, and you're hitting me?!"],
		"beaten": ["¡Basta! This ride's not worth it! ¡Vámonos!"],
	},
	"wazniak": {
		"take": ["The {rzecz} is now under my supervision. By official letter. The letter's in the mail."],
		"knocked": ["You have struck a member of the board! I'm the board!"],
		"beaten": ["I am strategically withdrawing! Please note that in the minutes!"],
	},
	"mafiozo": {
		"take": ["The {rzecz} comes with me. It's not theft, it's an offer."],
		"grabbed": ["Let go. Slowly. The suspenders are new, my patience is old."],
		"knocked": ["My hat! Now it's personal!"],
		"beaten": ["I'm withdrawing. Nobody saw me here, you follow me?"],
	},
}


static func pick(rng: RandomNumberGenerator, key: String, variant: int, firm: String, item: String, last: String) -> String:
	var pool: Array = LINES.get(key, [])
	var own: Array = (BY_VARIANT.get(Pedestrian.VARIANTS[variant]["name"], {}) as Dictionary).get(key, [])
	if not own.is_empty() and rng.randf() < 0.5:
		pool = own
	if pool.is_empty():
		return ""
	var line: String = pool[rng.randi_range(0, pool.size() - 1)]
	if line == last and pool.size() > 1:
		line = pool[(pool.find(line) + 1) % pool.size()]
	line = line.replace("{firma}", firm)
	if item == "":
		for art: String in ["the", "that", "a", "our"]:                 # bez nazwy rzeczy: "the {rzecz}" -> "that"
			line = line.replace(art + " {rzecz}", "that").replace(art.capitalize() + " {rzecz}", "That")
	line = ClientLines.fill(line.replace("{rzecz}", "{item}"), item if item != "" else "that")
	return line.left(1).to_upper() + line.substr(1)
