class_name CallCatalog
extends RefCounted
## Telefony w trakcie zlecenia (JobCalls): kto dzwoni, czego chce i co mówi na koniec.
##
## KIND: rodzaj zadania. part - nagroda jako część pełnej zapłaty za zlecenie, fine - ile się traci po przegranej
## (też część zapłaty; tylko zakłady), time - czas [s] (w JobCalls dochodzi dojazd), goal - ile trzeba.
## Kwestie są w OFFERS; {item} = rzecz ze zlecenia, {n} = ile, {m} = metry, {rival} = firma konkurencji.

const KINDS: Dictionary = {
	"pilne": {"part": 0.07, "time": 75.0, "goal": 1, "task": "Deliver this first: {item}"},
	"paczka": {"part": 0.07, "time": 100.0, "goal": 1, "task": "Take the package to the marked address"},
	"podwozka": {"part": 0.08, "time": 90.0, "goal": 1, "task": "Give {who} a ride"},
	"klakson": {"part": 0.05, "time": 60.0, "goal": 3, "task": "Honk {n} times under the window"},
	"taniec": {"part": 0.04, "time": 60.0, "goal": 5, "task": "All dance together for {n} seconds"},
	"numery": {"part": 0.06, "time": 80.0, "goal": 3, "task": "Pull off {n} stunts: throw, dunk or pass"},
	"zaklad": {"part": 0.08, "fine": 0.04, "time": 50.0, "goal": 3, "task": "Load {n} things into the van"},
	"gladko": {"part": 0.06, "time": 70.0, "goal": 300, "task": "{m} m with cargo, no crashes"},
}

## Dzwoniący: podpis na ekranie, portret (assets/ui/telefon) i głos (tel_gada_*).
const PEOPLE: Dictionary = {
	"szef": {"name": "The Boss"},
	"szwagier": {"name": "Brother-in-Law"},
	"halinka": {"name": "Miss Doris", "looks": 2},
	"jadwiga": {"name": "Miss Agnes", "looks": 20},
	"zenek": {"name": "Lenny From Number Six"},
	"gwiazda": {"name": "Vanessa (500K followers)"},
	"rywal": {"name": "{rival}"},
	"klient": {"name": "Client"},   # zdjęcie i ksywka z karty zlecenia
}

## rodzaj -> [[kto, czego chce, co mówi po udanej robocie, co mówi po wpadce], ...]
const OFFERS: Dictionary = {
	"pilne": [
		["klient", "Listen, I need this YESTERDAY: {item}. Make it, and I'll throw in something out of my own pocket!",
				"You made it! I love you guys. Don't tell anybody.", "Well, there it goes. Okay, carry on as normal."],
		["klient", "My mother-in-law's on her way. If she doesn't see this in place, she'll eat me: {item}. Hurry!",
				"She walked in, she looked, she nodded. I live!", "She saw an empty spot. Pray for me."],
		["szef", "The client's screaming down the phone. This has to be there first: {item}. Move!",
				"Beautiful. There's a bonus coming, before I change my mind.", "Too late. The client's calling my mom."],
	],
	"paczka": [
		["halinka", "Sweethearts, take a little package down the road for me. Just don't shake it and don't sniff it!",
				"Thank you! That's my husband in the urn. He loved going for a drive.", "Oh well. Harold can wait till tomorrow, he's in no hurry."],
		["halinka", "Dears, there's a box of pie by the curb, for my sister. Will you take it?",
				"My sister says three slices are missing. I hope you enjoyed them!", "It got cold. My sister's offended. Again."],
		["szwagier", "Grab the package and take it where I show you. Don't ask what's inside. No, seriously, don't ask.",
				"Great. And the ticking's normal, don't worry about it.", "Uh, okay. That might actually be better for you."],
		["zenek", "The courier left my package at the wrong house. Help, there's a TURTLE in there!",
				"Stanley's safe and sound! A little green, but that's normal.", "Stanley left on foot. He'll be here in a month."],
	],
	"podwozka": [
		["halinka", "Sweethearts, I missed my bus, and my knees aren't what they were. Give me a lift, I'll pay you out of my handkerchief!",
				"Thank you, dears! You drive like my Harold. Harold drove a tank.", "I walked. It was faster."],
		["halinka", "Dears, the sale on sugar ends in fifteen minutes! Will you take a grandma?",
				"I made it! Ninety pounds. Will you carry it up to the third floor?", "The sugar's sold out. Edna got there first. It's always Edna."],
		["jadwiga", "I'm following a man in a hat, and my feet hurt. Pick me up! And act natural!",
				"Thank you. He only went to the bakery. I've written it down anyway.", "He got away. In a hat. I hope you can live with that."],
		["jadwiga", "There's a fire truck on the next street, and I'm not there! Come and get me, quick!",
				"I made it! A cat in a tree! I've got the best spot!", "The cat's already down. I'll have to ask OTHER PEOPLE what happened."],
	],
	"klakson": [
		["szwagier", "Some guy owes me two hundred and he's pretending to be asleep. Go honk at his window, {n} times!",
				"HA! He ran out in his underwear! Thanks, guys.", "He slept like a baby. So did my two hundred bucks."],
		["zenek", "I overslept! I mean, I'm still asleep, I'm calling you in my sleep. Honk {n} times outside my house!",
				"JESUS! I'm up! I'm standing! Thank you!", "Zzzz... what? What time? Oh no."],
		["halinka", "My neighbor's been drilling since morning. Honk at him {n} times, let him see how it feels!",
				"He stopped! There's silence. I'm baking cinnamon rolls.", "He's still drilling. He must be in China by now."],
	],
	"taniec": [
		["gwiazda", "Hiii! I'm doing a video about working people. Everybody dance at once for {n} seconds, I'm paying!",
				"Amazing! People are saying you're a meme.", "Fine, I filmed some pigeons. They've got moves too."],
		["szef", "I bet the accountant that you guys can dance. {n} seconds, the whole crew. Don't embarrass me!",
				"The accountant's crying. With laughter, but she's paying.", "I lost a coffee. You're buying."],
	],
	"numery": [
		["gwiazda", "I need content! Do {n} stunts before my phone runs out of storage!",
				"It's going on my main! I'll tag you when I remember your name.", "Boring. I'm posting makeup."],
		["szwagier", "I'm watching you from my balcony. {n} proper stunts and there's ten bucks in it. Okay, a little more.",
				"The neighbors are applauding! One of them even stood up.", "I've seen better at my cousin's wedding."],
	],
	"zaklad": [
		["rywal", "{rival} here, I see you dragging your feet. Bet you can't load {n} things in this time?",
				"Luck. Pure luck. The money's under the doormat.", "Ha! Thanks for the cash, amateurs."],
		["rywal", "Hello, {rival} speaking. Over here {n} things in the van's a warm-up. Can you do it, or are you chickening out?",
				"Okay, okay. I was having a bad day.", "That's what I thought. Say hi to your boss!"],
	],
	"gladko": [
		["szef", "The insurance guy's watching the van's tracker. {m} meters with cargo and not one crash. I'm begging you.",
				"Our premium went down! First time since 2009.", "I heard that from the office. So did our premium."],
		["halinka", "Dears, I bet my prayer group that you can drive. {m} meters with cargo and no accidents!",
				"I won a doily! God bless, and drive safely.", "Edna's laughing. Edna never laughs."],
	],
}
