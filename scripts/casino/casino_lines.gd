class_name CasinoLines
extends RefCounted
## Co mówią ludzie w kasynie. PEOPLE: węzeł -> [ksywka, kolor, własne kwestie na E]; TALKS: krótkie rozmowy dwóch osób;
## reszta to wspólne komentarze do tego, co się dzieje. {kto} = nick gracza, {gra} = nazwa gry, {kwota} = kwota w zł.

const PEOPLE: Dictionary = {
	"Ochroniarz": ["Randall", "4a7fd6", [
		"House rules are short. We don't cry on the carpet.", "Pianos come in sideways. They don't often... come out.", "I've heard \"last one\" three times today. From the same guy.", "Hard hats stay on. You never know, around the chute.",
		"I don't gamble. I've seen other people do it.", "Are you here with a couch or for a couch?", "Quiet today. One gentleman lost a refrigerator, but with dignity."]],
	"Kasjerka": ["Miss Gladys", "c0476b", [
		"I exchange chips. I don't exchange memories.", "We take furniture, we don't take mothers-in-law. People have asked.", "There's no refunds, honey. There is a sign that says there's no refunds.", "The daily limit isn't a punishment, it's care. They told me to say that.",
		"If you win, I'll smile. If you lose, I'll smile too, it's just my face.", "Please hand in your bills without tears, the counter jams.", "Please don't lean the wardrobe on the counter."]],
	"Barman": ["Old Mitch", "3f9d5a", [
		"What'll it be? I've got water, water with lemon, and sympathy.", "You can tip in chips. Not in nightstands, not anymore.", "This glass is clean. I'm polishing it so I don't have to watch the baccarat.", "It's called \"The Last Drop.\" It's usually the last drop of patience.",
		"I've heard three hundred systems for roulette in here. All of them from people who walked home.", "The gentleman by the window's been waiting for his chance since Tuesday.", "Lenny drinks his tea here. He says the elevator won't break itself."]],
	"Pianista": ["Maestro", "8a5fc0", [
		"I know three pieces. This is the fourth.", "The piano belongs to the house. Somebody put the last one on red.", "I play sad songs when the house wins. So, I play sad songs.", "I take requests. I do a lovely march. A funeral one, for the couch.", "Shh... there's a nice bit coming up. Oh, that was it."]],
	"Przy barze A": ["Wes", "c79a12", [
		"I'm just sitting here. My wife thinks I'm fishing.", "I bet on seven today. Seven didn't bet on me.", "Low stool, high stakes. That's how you live.", "I used to have a couch. Now I have a story about a couch.", "Don't drink the one with the green label. It's floor cleaner, it's there for the color."]],
	"Przy barze B": ["Eddie the Angle", "e07a1f", [
		"I've got a system. First I lose, then I tell people about the system.", "The house always wins? Then I'll bet on the house. They won't let me.", "Can you count cards? I can. There's fifty-two.", "I won here once. I've got a witness, but he lost his phone."]],
	"Przy stoliku A": ["Bart the Brain", "4a7fd6", [
		"I ran the numbers. Statistically, I should be at home right now.", "A ninety-seven percent return sounds great until you've played thirty times.", "Miss Doris is beating me at war. At WAR!", "Entropy always goes up. My chips, on the other hand."]],
	"Przy stoliku B": ["Mrs. Kowalski", "c0476b", [
		"I only came in to use the bathroom, dear. In ninety-eight.", "That young man's bluffing. His ears are moving.", "Cards are like a stew. You have to know how to wait.", "I bet my grandson once. They gave him back. They paid me.", "Sit up, you're slouching. And don't hit on seventeen."]],
	"Karciarz A": ["Rick the Cabbie", "e07a1f", [
		"It's an honest game down here. Everybody cheats the same.", "My cab's right outside. Since Wednesday.", "The barrel's empty. We checked. Twice.", "Cups? Watch the hands, not the cups. Or the other way around, I've lost both ways."]],
	"Karciarz B": ["Shaun", "d5382f", [
		"Relax, we're just playing crazy eights.", "Dice against the wall, that's a sport. I warmed up for it.", "You see that rat? That's Richard. He's been here longer than the bartender.", "Want to have a counting contest? Arm wrestling's too easy."]],
	"Sam przy beczce": ["Hank", "7a6a58", [
		"Waiter! Oh, right. It's the basement.", "I'm waiting for the cage to open. My armchair's in there.", "That's my refrigerator in there with the little light on. It knows I'm looking.", "A cement mixer lottery. It's the only cement mixer that ever gave me anything. Once."]],
	"Turysta": ["Tom the Tourist", "2f9aa8", [
		"The guide said it's a furniture museum. He's not wrong!", "I took a hundred pictures of the couch. In every one of them it's rotating!", "There's a street in the basement. Is it on the map?", "We have casinos back home too, but nobody yells at a wardrobe.", "I bought a fridge magnet. Then I lost the fridge."]],
	"Brzuchaty": ["Stefan", "c79a12", [
		"That couch understands me.", "It looks soft. I asked if I could sit on it. I can't.", "I came in shoes, I'll leave in slippers. If it goes well.", "I play by gut. My gut says get a burrito."]],
	"Wazniak": ["Chairman Norton", "8a5fc0", [
		"I didn't \"lose.\" I invested in emotions.", "My assistant knows I'm in a meeting. With the roulette table.", "Business is about risk. And receipts. Can I get a receipt?", "I'd buy this casino, but first I'll win it all back on the race."]],
	"Ziomek": ["Blade", "d5382f", [
		"Put it on the fridge, man, that thing's got pull!", "I saw a piano win by one key. I cried.", "This machine's hot. Literally, touch it, it's warm.", "It's my day today. Yesterday was my day too, but a worse one."]],
	"Boss": ["Don Couchone", "3a3c44", [
		"They made me an offer I couldn't refuse. Three to two on blackjack.", "I respect people who bet furniture. That's honor.", "Don't ask where I got the change.", "Family comes first. Red's a close second."]],
	"Tonya": ["Tonya", "c0476b", [
		"The wheel of fortune's looking at me funny. I'm looking right back.", "These are my lucky slides. It's more comfortable losing in them.", "Who puts a couch on a pedestal? And who vacuums it?!", "Honey, don't stand there, you're blocking my luck."]],
	"Pechowiec": ["Bad Luck Mike", "7a6a58", [
		"I put it on red. It came up go home.", "The chute gave me half my bet back. That's my record.", "A black cat crossed my path, and then it turned around.", "I won once. The fire alarm interrupted the round.", "Don't stand close, it's contagious."]],
	"Nerd": ["Paul the Statistician", "4a7fd6", [
		"The ball has no memory. Unfortunately, I do.", "Blackjack has the best return in the house. I'd point out that it's still not a hundred.", "I write down my results. So far it's a bill.", "If you play for infinitely long, you lose with infinite precision."]],
	"Influ": ["Jessica", "ff6aa8", [
		"Hiii, today we're finding out if a couch gets likes!", "Wait, film me when I win. Okay, film me when I almost win.", "The neon does such things for my skin that I'm allowed to lose.", "Promo code COUCH gets you a hundred percent off your wallet."]],
	"Janusz": ["Gary", "e07a1f", [
		"In my day we played for bottle caps, and you could still lose everything.", "Boxes? I know boxes. I keep a box in a box.", "Twenty bucks?! That's my dinner, and leftovers for tomorrow!", "My brother-in-law says that die's crooked. So's my brother-in-law."]],
	"Babcia": ["Grandma Edna", "8a5fc0", [
		"They have a whole street in the basement, and not one decent crosswalk.", "Did you eat something, dear? On an empty stomach you only ever lose.", "The man in the painting crossed once. Then he wanted to do it again.", "My pension comes on the first. There's a lot of fun to be had until the first."]],
	"Kark": ["Shiny Pete", "d5382f", [
		"I'll raise any bet. And any wardrobe.", "They asked if I can bluff. I said yes. I was lying.", "That lever's too light. I've torn off two.", "I play carefully. I once won a machine, because it came off."]],
	"Pimp": ["Silky", "9a4fd0", [
		"Chips match the chain. That's the only reason I'm holding them.", "I'm on a date with Lady Luck. She's late. They're always late.", "Leopard never loses, baby. The man inside does.", "My ladies gave me twenty bucks and a curfew.", "Velvet ropes, gold lamps, no mirrors. Who designed this, a vampire?"]],
}

## Rozmowy: [kto, kto, [kwestie na zmianę]].
const TALKS: Array = [
	["Przy barze A", "Przy barze B", ["Eddie, does that system of yours work?", "It works. There's just no money in it."]], ["Przy barze A", "Przy barze B", ["Lend me a hundred.", "I lent you one yesterday.", "Yesterday was a sure thing."]],
	["Przy barze B", "Barman", ["Mitch, same again.", "Same again, meaning on the tab?"]], ["Barman", "Przy barze A", ["Your wife called.", "Tell her they're biting."]],
	["Przy stoliku A", "Przy stoliku B", ["Impossible, another queen?", "It's possible, child. I have five of them."]], ["Przy stoliku B", "Przy stoliku A", ["What are you counting?", "Probability.", "Don't count on it."]],
	["Przy stoliku A", "Przy stoliku B", ["Mrs. Kowalski, there's no joker of hearts in a deck.", "There is in mine."]],
	["Karciarz A", "Karciarz B", ["Last card!", "You're supposed to say that before.", "Then I'll say it after."]], ["Karciarz B", "Karciarz A", ["Rick, what's on your meter?", "Three thousand. It's parked, and it's running."]], ["Karciarz A", "Karciarz B", ["I hear they've got carpet upstairs.", "Carpet's where the real losing happens."]],
]

## Gdy sami obstawiają.
const BET: Dictionary = {
	"bandyta": ["Come on, baby, show me three couches!", "Last one. Seriously. Today.", "I pull it gently, it gets offended.", "Duckies, come to papa!"],
	"kolo": ["Green. Always green. Well, almost.", "Spin, spin, just not to the left!", "Gold. You only live once.", "Pink, it goes with my shoes."],
	"ruletka": ["Red!", "Black, I've got a feeling.", "Everybody's on even, so I'm with them.", "Seventeen. That's how old I am inside."],
	"gonitwa": ["Run, armchair, you lazy bum!", "I'm on the wardrobe. Long stride.", "The fridge keeps a cool head. I'm in.", "Come on, couch, one more carpet!"],
	"bakarat": ["Banker. Bankers always have it.", "I'm on the player, out of solidarity.", "A tie. Like in marriage."],
	"kosci": ["Daddy needs a new pair of shoes!", "Seven, I'm begging you!", "Blow on it. Not on me, on the dice.", "Against the wall, and have faith!"]}
const WIN: Array = ["Yes! Yes! Did you see that?!", "I won ${kwota}! I'm calling my mom!", "I told you! Nobody listened, but I told you!", "There's going to be dessert tonight!", "That's not luck, that's talent.", "Up ${kwota}. Quick, before it changes its mind!"]
const WIN_BIG: Array = ["${kwota}?! Hold me back, or I'll buy a couch!", "OH MY GOD. OH MY GOD. OH MY COUCH!", "I'm quitting my job! At least until Monday!"]
const LOSE: Array = ["And there it goes.", "Almost. Again, almost.", "That was a warm-up.", "Who bumped me?", "Okay, one more and I'm leaving. Really.", "Come on, that's rigged.", "Money can't buy happiness. Neither can having none."]
## Gdy gracz obok coś wygra albo przegra.
const CHEER: Array = ["Bravo, {kto}! You're buying!", "Look at them go!", "Look at {kto}! What a day!", "I was standing right here, so that was me!", "Wow, {kto}, will you teach me?"]
const PITY: Array = ["Ooh. I felt that from here.", "Don't worry, {kto}, I lost more.", "There's still room in the basement cage.", "A shame. That was a nice number.", "{kto}, breathe. Through your nose."]
const FURNITURE_WON: Array = ["The furniture's going home! I'm all choked up!", "They saved it! Respect!"]
const FURNITURE_LOST: Array = ["Uh-oh, another one for the cage.", "The client's going to love that. No, they won't."]
## Kasjerka przy wadze: {mebel}, {kwota}.
const SCALE_PUT: Array = ["One {mebel}. ${kwota} and not a dollar more.", "One {mebel}, ${kwota}. A nice one. It'd be a shame.", "Accepted, one {mebel}, ${kwota}. There's no receipt.", "Oh, a {mebel}. Worth ${kwota}, the sighing's free."]
const SCALE_BACK: Array = ["Taking it back? Smart.", "And in one piece! You don't see that often.", "Goodbye, {mebel}. It was nice."]
const SCALE_LOST: Array = ["The {mebel} went to the basement.", "Watch out, trapdoor! Well, too late.", "Tell the client it got lost in transit."]
## Kasjerka: {kwota}.
const DESK_IN: Array = ["Here you go, ${kwota} in chips. Don't eat them.", "${kwota} in chips. Use them well, however briefly.", "I don't give change, it always comes back anyway."]
const DESK_OUT: Array = ["${kwota} to the company account. Well, well.", "Paying out ${kwota} and pretending it doesn't hurt.", "${kwota}. Go, while you're ahead."]
const DESK_BUST: Array = ["Empty? Then I'm calling Randall.", "No chips means you're just touring, and the tour's over.", "Randall! These folks are just leaving!"]
const DESK_BROKEN: Array = ["The safe's empty... BOSS!", "They broke the bank! I just clean here!"]
const SCALE_DEAR: Array = ["A {mebel} for ${kwota}? Too rich, we go up to ${max}.", "Nice piece, but that expensive? Up to ${max}, honey.", "A {mebel}? Our safe couldn't lift that. The limit's ${max}."]
const BOUNCER_OUT: Array = ["Closed is closed. There you go, sidewalk.", "Hup! See you tomorrow, {kto}.", "The couch is going to sleep, and so is {kto}."]
## Do spłukanych: na początku odliczania i przy wyrzucaniu.
const BOUNCER_BUST: Array = ["Empty pockets? I'm counting to fifteen.", "I'm coming for you. Slowly, but I'm coming.", "{kto}, the door's over there. Fifteen seconds."]
const BOUNCER_KICK: Array = ["Hup! The sidewalk's free, {kto}.", "I said fifteen.", "{kto}. Empty pockets, but nice form in the air."]
const BOUNCER: Array = ["Serious companies only past this point. Come back with a rank.", "The rope's there for a reason.", "You see the rope? The rope sees you."]
## Ustępuje miejsca przy automacie; ktoś stoi mu na drodze.
const YIELD: Array = ["Sit, sit, I warmed it up for you.", "Your turn, it doesn't like me anyway.", "All yours. I leave it with regret and debt."]
const EXCUSE: Array = ["Excuse me, coming through to happiness.", "Watch out, pocketful of dreams coming through!", "May I? Thank you.", "Hey, don't stand in the middle of a casino."]
## Gdy przystanie, żeby popatrzeć: gra albo rzecz.
const WATCHING: Array = ["It's nice here. The only quiet thing's my wallet.", "I'll just watch, watching's free.", "One look around and I'm back in the game.", "Did somebody win something? Just curious.", "Tonight's featured game is {wieczor}. The first wins pay extra!"]


static func who(id: String) -> String:
	return PEOPLE[id][0] if PEOPLE.has(id) else id


static func tint(id: String) -> Color:
	return Color(PEOPLE[id][1]) if PEOPLE.has(id) else Color("7a6a58")
