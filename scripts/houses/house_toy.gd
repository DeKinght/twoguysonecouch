class_name HouseToy
extends StaticBody3D
## Rzecz do zabawy w domu ze zlecenia (na E): worek do bicia, koło fortuny, jednoręki bandyta, organy, drzwi sąsiada, włącznik
## światła... Nie da się jej wynieść i nic od niej nie zależy - jest po to, żeby było śmiesznie.
##
## Stawia je generator (Walk.toy() w tools/buildings/walkin.py, wystrój domów w dressing.py). Host losuje wynik, a każdy gracz
## odgrywa go u siebie, więc wszyscy słyszą i widzą to samo.
##   text  - podpis przy celowniku      sound - dźwięk [plik, głośność dB, zasięg m]
##   hold  - na ile sekund zajęte       say   - co przeczyta ten, kto użył (i stojący obok)
##   move  - ruch modelu: swing (dynda), spin (kręci się wokół Z), turn (wokół Y), slide (wysuwa po Z), press (wciska), flip (wajcha)
##   fx    - dodatek: confetti, paper, flash, snow, alarm, dart, clock

const NEAR: float = 7.0       ## tak blisko trzeba stać, żeby przeczytać cudzy wynik [m]

const KINDS: Dictionary = {
	"swiatlo": {"text": "Turn off the light", "off": "Turn on the light", "hold": 0.25, "sound": ["domy/pstryk", -4.0, 14.0]},
	"sasiad": {"text": "Knock on the neighbor's door", "hold": 3.2, "sound": ["domy/pukanie", 0.0, 24.0], "wait": 1.1, "say": [
			"\"I'm not buying anything!\"", "\"Keep it down with that couch!\"", "\"Sir, did you not see the elevator?\"", "\"Leave it by the door.\"", "\"Nobody's home.\"",
			"\"Have you got any sugar?\"", "\"I'm calling the super. Again.\"", "\"My brother-in-law could've carried that in by himself.\"", "(somebody is very loudly pretending not to be home)", "\"So it's you two banging around since morning?\"",
			"\"The door code? 1234, but don't tell anybody.\"", "(a dog barks. or the neighbor does)"]},
	"spluczka": {"text": "Flush", "hold": 4.5, "sound": ["hq/spluczka", -3.0, 18.0]},
	"prysznic": {"text": "Turn on the shower", "hold": 8.0, "sound": ["hq/prysznic", -4.0, 20.0], "fx": "water", "say": ["Cold.", "Very cold.", "Hot water was in the premium plan."]},
	"pies": {"text": "Pet the Very Bad Dog", "hold": 2.5, "sound": ["ambient/dog_a", -2.0, 26.0], "say": ["The Very Bad Dog wagged his tail. Don't tell the boss.", "The dog opened one eye. He closed it. Work's done.", "He's snoring. In harmony.", "He likes you more than the client."]},
	"klakson": {"text": "Honk the wreck", "hold": 1.4, "sound": ["workshop/horn_clown", 0.0, 40.0], "say": ["The horn works. Everything else was an optional extra.", "Odometer, 9 miles. This week, 0.", "The radio works too, but it only knows one note."]},
	"suszarka": {"text": "Dry your paws", "hold": 3.0, "sound": ["hq/suszarka", -4.0, 18.0]},
	"domofon": {"text": "Answer the intercom", "hold": 3.0, "sound": ["domy/domofon", -4.0, 20.0], "wait": 0.8, "say": [
			"\"Pizza!\" (nobody ordered any)", "\"It's me.\" (nobody knows who)", "\"Is that the plumber?\" \"No, movers.\" \"That'll do.\"", "Somebody's breathing. Then, \"Wrong number.\"", "\"Flyers!\""]},
	"telefon": {"text": "Answer the phone", "hold": 3.5, "sound": ["ui/tel_odbierz", 0.0, 18.0], "say": [
			"\"Hello? The couch left already? Then why's it still there?\"", "\"Good morning, have you thought about solar panels?\" Click.", "A busy signal. It's soothing.", "\"Am I speaking to the decision-maker?\" No.", "\"It's the boss. Your backs called, they say hi.\""]},
	"telefon_zaswiaty": {"text": "Call the great beyond", "hold": 4.0, "sound": ["domy/krysztal", -4.0, 22.0], "say": [
			"\"All of our spirits are busy. Estimated wait time, eternity.\"", "Great-grandma wants to know if you're eating.", "\"Jerome says to tell you the chair used to be further left.\"", "\"To speak to your uncle, press the cross.\""]},
	"radio": {"text": "Turn the radio dial", "hold": 5.0, "sound": ["radio/strojenie", -4.0, 20.0], "say": ["\"...and now a message for anyone moving today. Keep your back straight.\"", "Static, static, polka, static.", "\"Traffic's backed up on Main Street. We're told it's a couch.\""]},
	"worek": {"text": "Punch the bag", "hold": 0.7, "sound": ["domy/worek", 0.0, 24.0], "move": ["swing", 0.62, 2.6], "say": [
			"Force, 25 pounds. A mosquito would've hit back harder.", "Force, 190 pounds. The bag's impressed.", "Force, 750 pounds! (the machine's lying)", "Force, 90 pounds. Your wrist, also 90, in pieces.", "Force, yes.", "Force, 140 pounds and one finger."]},
	"lokator": {"text": "Knock on the pod", "hold": 3.0, "sound": ["emotes/snore", 0.0, 20.0], "wait": 0.9, "say": [
		"\"Five more minutes, Mom.\"", "\"I've lived here six months. I'm stretching my legs on Tuesday.\"", "Snoring to a disco beat.", "\"Occupied! We sleep in shifts!\"",
		"\"I'm paying for quiet. Eighty dollars for quiet.\"", "He turned over. It took him fifteen minutes."]},
	"rybka": {"text": "Wave to the fish", "hold": 1.6, "sound": ["emotes/gulp", -4.0, 10.0], "say": ["The fish has more square footage per head than you do.", "Gary said \"blub.\" That was a no.",
		"Gary's watching his show. You're in the way.", "The fish is pretending not to know you. In three seconds it'll be true.", "He pays rent up front. Nobody asks where he gets it."]},
	"kapcie": {"text": "Tickle the foot", "hold": 2.0, "sound": ["sprzet/pisk_gumy", -2.0, 18.0], "say": ["From behind the curtain, \"I'm on a video call!\"", "The slipper moved. Then it went back to work.",
		"\"HR's going to hear about this.\"", "That wasn't a foot. That was the other tenant."]},
	"silka": {"text": "Do a set", "hold": 1.6, "sound": ["domy/worek", -2.0, 18.0], "say": ["One. That'll do for this year.", "The membership expired mid-rep.", "The mirror says you're huge. The mirror lies for a living.",
		"Back day, done. Now part two, the futon.", "The kettlebell's giving you a look. You're giving the floor one."]},
	"ksiazka": {"text": "Borrow a book", "hold": 1.8, "sound": ["ui/notebook_open", 0.0, 12.0], "say": ["\"How to Live in 90 Square Feet.\" Ninety pages.", "The chain's eight inches long. You read it standing up.",
		"People on the waiting list, 214.", "The last page is torn out. Somebody knows how it ends, and they're not telling.", "The dedication says, \"To my wife. She moved out to 110 square feet.\""]},
	"widok": {"text": "Put in a quarter for the view", "hold": 3.2, "sound": ["domy/bandyta", -4.0, 16.0], "wait": 0.8, "say": ["The sea is murmuring. It's the radiator.", "The palm tree's peeling. Still better than the parking lot.",
		"Your minute's up. Sunset costs extra.", "There's a wall behind the wallpaper. Behind the wall, another wall.", "The seagull comes with premium.", "Your change is one button and a seashell."]},
	"zszywacz": {"text": "Staple something", "hold": 0.9, "sound": ["items/wieko_trzask", 0.0, 24.0], "move": ["bite", 0.24, 0.5], "say": ["SNAP. You stapled the air.", "SNAP. The app charged you $14.99.",
		"The paper's stapled to the counter. The counter's stapled to the paper. Synergy.", "SNAP. All fingers accounted for. This time.", "The stapler fired off a round. An investor would've cried, if there was one.", "Ride rating, four staples out of five."]},
	"flota": {"text": "Order a stapler", "hold": 2.4, "sound": ["ui/komp_bip", 0.0, 16.0], "say": ["Your stapler will arrive in 47 minutes. It's three feet away.", "Your driver Mark has canceled the stapling.", "High demand! 9x pricing! Use spit.",
		"You selected STAPLR Premium. Same stapler, more money.", "The nearest stapler is jammed. In traffic.", "You're sharing this ride with a hole punch. It doesn't talk."]},
	"inwestor": {"text": "Shake the investor's hand", "hold": 1.8, "sound": ["domy/niszczarka", -8.0, 10.0], "say": ["A paper handshake. Goes with the paper contract.", "The investor's silent. So, the usual.", "\"Let's circle back next quarter,\" says the cardboard.",
		"He gave you his card. It's all of him.", "He asked about your EBITDA. You pretend it's a dog."]},
	"kulki": {"text": "Dive for a ball", "hold": 1.2, "sound": ["domy/kolowrotek", 0.0, 16.0], "say": ["You fished out a ball, some keys and an intern. The intern went back in.", "There's an employment contract at the bottom. It expired.", "A hand with a cup is asking for a refill.",
		"Something grabbed your ankle. It's Brett, he's been in there since Tuesday.", "A thousand balls. One idea. A bad one."]},
	"prezesobot": {"text": "Ask the CEO", "hold": 3.0, "sound": ["ui/tel_gada_gwiazda", -2.0, 18.0], "wait": 0.9, "say": ["\"Hello? Can you hear me? No? Great, then there's no payroll.\"", "\"My thoughts are with the team. My body's in the pool.\"",
		"\"Let's pivot. No, I don't know to what. Left.\"", "\"Couches? Rideshare, but for couches! Write that down!\"", "\"That's not the ocean, that's... interference.\"", "The picture froze. So did his face."]},
	"placz": {"text": "Have a cry", "hold": 4.0, "sound": ["hq/prysznic", -10.0, 12.0], "say": ["Your ten minutes are up. Please continue crying at your desk.", "One tissue, two dollars. Tears are tax-free.", "The little cloud cried with you. As a team.",
		"That helped. The couch still weighs 130 pounds.", "Occupied! HR has feelings too. Who knew."]},
	"platki": {"text": "Pour some cereal", "hold": 2.0, "sound": ["emotes/clap", -14.0, 10.0], "say": ["It's crunchy. Those may have been staples.", "Rich in iron. Very literally.", "There's no milk. The investor has the milk.", "Chocolate flakes, 2019 vintage. Notes of cardboard.", "This is your bonus. Enjoy."]},
	"krytycy": {"text": "Ask the critics what they think", "hold": 2.4, "sound": ["emotes/exhale_nose", 2.0, 16.0], "say": ["Five eyes rolled at once. Zero stars.", "\"That grip from underneath? Derivative.\"", "\"We appreciate the courage. We don't appreciate the rest.\"",
		"The smallest eye winked. Best review you've had this year.", "\"The coveralls, are they ironic? No? Oh, dear.\""]},
	"pralnia": {"text": "Launder some money", "hold": 5.0, "sound": ["hq/suszarka", -3.0, 20.0], "move": ["spin", 0.0, 4.2], "wait": 3.6, "say": ["Clean. It smells like lavender and a felony.", "Cycle, delicate, warm, no receipt.",
		"One of the hundreds shrank. It's a fifty now.", "The IRS loves this piece. A lot. They have questions.", "Whites with whites, dirty with dirty."]},
	"turysta": {"text": "Take a closer look at the sculpture", "hold": 2.0, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["So lifelike. It even smells like a hot dog.", "Wasn't he standing differently a second ago?", "The sign says, \"Do not feed.\"",
		"Pulse, 74. Great detail.", "He blinked. NO. Yes. No?"]},
	"niewidzialny": {"text": "Touch the sculpture", "hold": 2.0, "sound": ["items/szust", 0.0, 12.0], "say": ["Muscles like marble. Probably.", "The alarm's silent. It's invisible too.", "Cold. And a little offended.",
		"That was an ear. We hope.", "Two million dollars, and still nobody knows where the face is."]},
	"kowadlo": {"text": "Poke the anvil", "hold": 3.0, "sound": ["items/wieko_skrzyp", 0.0, 26.0], "move": ["swing", 0.16, 3.0], "say": ["It's held up by one thread. And insurance.", "The title is \"Suspense.\" It works.", "It creaked. The X on the floor is for you.",
		"The artist says it'll fall on a Thursday. He didn't say which."]},
	"aukcja": {"text": "Raise the bid", "hold": 1.6, "sound": ["domy/odbij", 3.0, 26.0], "fx": "bid", "say": ["Who'll give me more? You will. It's always you.", "You outbid yourself. Classic.", "Sold! Nobody knows what, but sold!",
		"The gentleman in coveralls is bidding a brick. We accept bricks.", "Going once, going twice, going broke...", "Somebody scratched their nose. Congratulations on your purchase."]},
	"sklepik": {"text": "Buy a souvenir", "hold": 2.0, "sound": ["domy/dzwonek", -2.0, 14.0], "say": ["A can of breath, 300 dollars. You opened it. It's gone.", "A snow globe with nothing in it. Limited edition.", "A mug that says \"I paid $40.\" It cost 45.",
		"A banana magnet. It was a real banana. Was.", "A tote bag for the void. The whole void fits."]},
	"wymiana": {"text": "Swap the artwork for a fresh one", "hold": 1.8, "sound": ["sprzet/tasma", -2.0, 16.0], "say": ["New banana, new tape, same price, 120 thousand.", "The old artwork has been eaten. Conservation complete.", "The curator says 37 degrees. Any other angle and it's just fruit.",
		"The peel goes in the trash. The trash is for sale too.", "Thursday. The art is ripe again."]},
	"rodeo": {"text": "Ride the couch", "hold": 5.0, "sound": ["items/wieko_skrzyp", 2.0, 24.0], "move": ["rodeo", 0.34, 4.6], "wait": 4.2, "say": ["Score, 3 seconds. Lenny's record still hangs. So does Lenny.", "The couch won. It always does.", "You carry it every day. Today it carried you.",
		"The reins are in your hand. The rest is over there.", "Your spine objected. Overruled."]},
	"didzej": {"text": "Request a song", "hold": 4.0, "sound": ["emotes/disco", -4.0, 24.0], "fx": "drop", "say": ["The DJ gave you a thumbs-up. He didn't hear a word.", "\"This one's for the furniture crew!\" And he played the same thing.", "His greatest hit, \"Washer on Spin.\"",
		"You told him they're closing. He turned it up.", "The decks are gone? He doesn't know yet."]},
	"mark": {"text": "Tell him it's closed", "hold": 2.6, "sound": ["emotes/whistle", -4.0, 16.0], "say": ["Mark can't hear you. Mark FEELS you.", "He's been dancing since 1998. They said they were closing then too.", "\"One more song,\" for 25 years now.",
		"He spun around and pointed at you. It's an honor.", "Mark says, \"This is my home. Literally, they evicted me in March.\""]},
	"bramkarz": {"text": "Ask the bouncer", "hold": 2.4, "sound": ["emotes/exhale_nose", 0.0, 12.0], "say": ["\"Are you on the list?\" You're not. \"The couch is. The couch can go in.\"", "\"In those shoes?\" He looked at your shoes. For a long time.", "\"The club's closed.\" And you? \"I'm open.\"",
		"He's turned away an investor, a repo man and his own mother.", "\"I don't let people in. I don't love letting them out either.\""]},
	"dymiarka": {"text": "Turn on the fog machine", "hold": 6.0, "sound": ["sprzet/dmuchawa", -4.0, 22.0], "fx": "smoke", "say": ["It's art, not a fire. So far.", "Smells like strawberries and a lawsuit.", "You can't see a thing. So, a regular Saturday.", "The fog hid all the flaws. All of them. You too."]},
	"drink": {"text": "Last call", "hold": 2.2, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["A \"Sofa Sour.\" It tastes like upholstery. Expensive upholstery.", "A \"Bloody Kyle.\" Kyle would like it back.", "An \"Old Landlord.\" It's bitter, and it goes up every month.",
		"Tap water, 16 dollars. But what a tap!", "Six straws, one cocktail. Three of them are washer hoses."]},
	"znalezione": {"text": "Dig through the lost and found", "hold": 2.0, "sound": ["items/szust", 0.0, 12.0], "say": ["Dentures. They bit you.", "A left rain boot. The right one only comes on Fridays.", "A wig, a trophy and a lawsuit. Somebody had a night.",
		"Somebody's keys. To a lawn mower. It has an alarm.", "Dignity, out of stock. Delivery uncertain."]},
	"zal": {"text": "Buy something from the machine", "hold": 2.6, "sound": ["domy/bandyta", -3.0, 16.0], "wait": 1.0, "say": ["A fake phone number fell out. It's yours.", "Courage (used). Half a pack.", "Unsend a text, 50 dollars. Your ex already read it.",
		"Mints. The first good decision of the night.", "The machine ate your coin and sighed."]},
	"bimber": {"text": "Try the tap", "hold": 2.4, "sound": ["emotes/gulp", 2.0, 14.0], "say": ["You can see sound. E major is purple.", "98 percent alcohol, two percent regret.", "It dissolved the shot glass. A fine vintage, Tuesday.", "Cleans engines, consciences and throats.", "Lenny spoke Danish after this. For a week."]},
	"szef_boks": {"text": "Punch the boss", "hold": 1.1, "sound": ["domy/worek", 2.0, 26.0], "move": ["wobble", 0.62, 3.4], "say": ["He got up. He always gets up. Like a Monday.", "\"We'll discuss this at your annual review.\"", "The tie didn't move. Neither did the ego.", "Therapy's 120 an hour. This is free.",
		"There goes your bonus. It was worth it.", "Wanda yells, \"Use your hips! YOUR HIPS!\""]},
	"gruszka": {"text": "Hit the speed bag", "hold": 0.28, "sound": ["domy/worek", -6.0, 18.0], "move": ["speed", 0.95, 1.4], "say": ["Clack-clack-clack-clack.", "The bag hit back.", "In the movies they do it faster. And to music.", "Rhythm of a washer with a shoe in it."]},
	"szafka": {"text": "Knock on the locker", "hold": 2.6, "sound": ["domy/pukanie", 2.0, 18.0], "move": ["rattle", 0.014, 2.4], "wait": 1.1, "say": ["(from inside) \"Is Wanda gone?\"", "(from inside) \"Occupied.\"", "(from inside) \"I'm doing a plank. Vertically.\"", "(from inside) \"Have you got any spare socks?\"",
		"(from inside) \"This isn't my locker. It's a long story.\""]},
	"sauna": {"text": "Pour water on the stones", "hold": 6.0, "sound": ["items/syk", 3.0, 20.0], "fx": "smoke", "wait": 1.2, "say": ["\"It's too cold,\" says the man inside. He's maroon.", "He's been in here since Tuesday. He doesn't remember which.", "230 degrees. The locker key melted.", "\"Close the door, you're letting it out!\" The door's closed.",
		"He asked who's president. Now he's worried."]},
	"balia": {"text": "Put your hand in the ice", "hold": 2.2, "sound": ["items/chlust", 0.0, 16.0], "say": ["You got your hand back. The feeling comes back Thursday.", "Somebody at the bottom is holding an ankle. Never mind whose.", "The duck looks at you without pity. Quack.", "It shrank. So did your watch.", "Recovery, 100%. Dignity, floating next to you."]},
	"gainz": {"text": "Buy something for gains", "hold": 2.6, "sound": ["domy/bandyta", -3.0, 16.0], "wait": 1.0, "say": ["A raw egg. The machine wishes you luck.", "An older egg. Something knocked from inside.", "Sweat (light). Sparkling.", "A neck for 400. Your size has been out of stock since 2003.", "A bar with 40 grams of protein and 41 grams of rhinestones."]},
	"szejk": {"text": "Drink a shake", "hold": 2.4, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["Flavor, chalk with a hint of wall.", "It's green. Don't ask what was green.", "Six eggs in one go. The seventh put up a fight.", "Your bicep grew. The left one. Only the left one."]},
	"trenerka": {"text": "Ask the trainer for advice", "hold": 2.6, "sound": ["emotes/whistle_hey", -2.0, 18.0], "say": ["Wanda says, \"At your age I carried a piano. Uphill. In my teeth.\"", "Wanda says, \"That's not pain, that's character leaving the body!\"", "Wanda says, \"You lift a couch with your legs, not your whining!\"",
		"Wanda says, \"One more! ...And put on a sweater.\"", "Wanda says, \"Are you crying? Good. That's cardio.\""]},
	"biegacz": {"text": "Tell him it's closed", "hold": 2.4, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["\"Just... five... more... minutes...\" (since January)", "He can't stop. The STOP button's too far away.", "\"Which way... to... Florida?\"", "His watch says he passed Mexico.", "His membership ran out in March. He didn't."]},
	"turbo": {"text": "Press TURBO", "hold": 0.8, "sound": ["sprzet/korba", 2.0, 20.0], "fx": "turbo", "say": ["Faster! Who designed this?", "Turbo. The \"do not press\" sticker fell off.", "The treadmill howled with joy.", "The man on the belt will thank you."]},
	"jet": {"text": "Fly private", "hold": 2.2, "sound": ["sprzet/migawka", 2.0, 18.0], "fx": "flash", "say": ["You're flying! Into a wall. In business class.", "Turbulence. Somebody kicked the plywood.", "Clouds for $4.99. A seaplane was over budget.", "\"Thank you for flying particleboard.\""]},
	"boty": {"text": "Buy likes", "hold": 2.4, "sound": ["sprzet/banknoty", 0.0, 16.0], "say": ["+5000 likes from Mr. Botson and his 4999 brothers.", "Phone number 17 wrote, \"Help.\"", "The bots want to know if you're bots too.", "Reach went up. So did the electric bill."]},
	"brunch": {"text": "Eat the toast", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.9, "say": ["The avocado tastes like paint. Because it's paint.", "The maple syrup glued your teeth shut. Contact cement, 5 seconds.", "A croissant from 2021. An outstanding year.", "The toast turned out to be a sponge. Still better than your lunch."]},
	"mleko": {"text": "Stir the cereal", "hold": 2.4, "sound": ["items/chlust", 0.0, 18.0], "say": ["It's crunchy. Nothing in a hot tub should be crunchy.", "A guest says he's been in here since the party. He won't say which party.", "2% milk. The rest is guests.", "You found a spoon. And somebody's earring. And somebody's tooth.", "The sponsor wants you to smile while you chew."]},
	"karton": {"text": "Pose with the influencer", "hold": 2.2, "sound": ["sprzet/migawka", 2.0, 18.0], "fx": "flash", "say": ["It's cardboard. Twelve thousand people haven't noticed yet.", "She came out better than you did. And SHE'S the cardboard one.", "The cardboard doesn't blink. Neither does the original, it's the lashes.", "Her husband talks to this one longer than to his wife.", "It has three ad contracts. The cardboard. You have none."]},
	"maz": {"text": "Talk to the husband", "hold": 2.6, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["\"I've been holding the light since this morning. She left at ten.\"", "\"I used to be a lawyer.\"", "\"Is my shadow in the shot? My shadow is never in the shot.\"", "\"Picture 4012. That was almost the one.\"", "\"Dinner? Yes, I photographed dinner once.\""]},
	"asystentka": {"text": "\"Alexis, set the mood\"", "hold": 4.0, "sound": ["emotes/disco", -8.0, 16.0], "fx": "party", "say": ["Alexis says, \"I have ordered 90 pounds of zucchini.\"", "Alexis says, \"I don't know the word 'please.' Apparently neither do you.\"", "Alexis says, \"Mood, divorce. Playing saxophone.\"", "Alexis says, \"I've heard everything. Since 2019.\""]},
	"roza": {"text": "Smell the rose", "hold": 1.6, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["It smells like plastic wrap and ambition.", "100% polyester. So are the feelings.", "The bee inside is real. And disappointed."]},
	"kwestia": {"text": "Press the audience button", "hold": 4.4, "sound": ["domy/pstryk", 4.0, 14.0], "fx": "cue", "say": ["The audience feels what the sign tells them to.", "Tears by a professional director, $49.99.", "Emotions from a can, but a fresh one.", "The widow asks for an encore."]},
	"mowa": {"text": "Ask for a eulogy", "hold": 3.4, "sound": ["sprzet/megafon", -4.0, 24.0], "say": ["\"Gary was like a printer. Nobody knew why he stopped.\"", "\"He left behind a wife, a dog, and a running faucet.\"", "\"He was a good man. I'm reading this off a card, I didn't know him.\"",
		"\"He loved life. It wasn't mutual.\"", "\"His last words were, 'watch this, one leg.'\"", "\"Let's remember him as he was in his driver's license photo.\"", "\"And now a moment of silence. We'll be back after these messages.\""]},
	"zalobnik": {"text": "Talk to the mourners", "hold": 2.6, "sound": ["emotes/sniff", 0.0, 12.0], "say": ["\"I knew him well. Who was he?\"", "\"Isn't this the brewery tour?\"", "\"I cry professionally. Fifty an hour, tears are extra.\"", "\"Shh! He's sleeping.\" They're pointing at the man next to them. We think.",
		"\"I came for the buffet.\"", "\"Lovely service. Better than his wedding.\""]},
	"bufet": {"text": "Help yourself", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.8, "say": ["A coffin-shaped cake. The filling's a surprise.", "A sandwich with sorrow. And tuna.", "The shrimp remember the previous client.", "Strong punch. The embalmer recommends it.", "You ate a marzipan headstone. It was somebody's."]},
	"pamiatki": {"text": "Look at the souvenirs", "hold": 2.0, "sound": ["sprzet/banknoty", 0.0, 14.0], "say": ["A mug that says \"World's Best Late Dad.\"", "A foam finger that says \"WIDOW #1.\"", "A Gary bobblehead. It moves more than the original.", "A tour T-shirt with one date on it.", "A fridge magnet. The fridge was somebody's too."]},
	"kawa_urna": {"text": "Make yourself a coffee", "hold": 2.6, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["That wasn't coffee. That was Harold.", "Coffee. Probably. There's a note of oak.", "Sugar, cream, uncle. One teaspoon.", "The sign says, \"Left, coffee. Right, Harold.\" Whose left?"]},
	"reka": {"text": "Shake the hand", "hold": 3.0, "sound": ["items/szust", 2.0, 18.0], "move": ["rise", 0.46, 2.8], "say": ["Cold. But a firm grip.", "It gave you a thumbs-up. Excellent customer service.", "It's asking for five more minutes.", "It slipped you a business card. It sells insurance."]},
	"karawan": {"text": "Honk the hearse", "hold": 4.8, "sound": ["workshop/horn_melody", 2.0, 45.0], "fx": "hearse", "say": ["Zero to six feet under in four seconds.", "The hydraulics work. The client bounced too.", "One last ride. With bass.", "One neighbor crossed himself. The other one clapped."]},
	"kotlet": {"text": "Swipe a pork chop", "hold": 2.2, "sound": ["emotes/gulp", 0.0, 14.0], "say": ["There were forty-three. Now there's forty-two. She KNOWS.", "It crunches like evidence.", "You moved the rest so it wouldn't show. It shows.", "There was another pork chop inside. Respect.", "There are crumbs on your mustache. Lose them before six."]},
	"ziec": {"text": "Talk to the son-in-law", "hold": 2.8, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["\"I'm the lookout. If I see the beret, I whistle.\"", "\"Couch? What couch. I just live here.\"", "\"She counts the pork chops. And footprints. And my mistakes.\"", "\"The portrait? Don't look. When you're not looking, it gets closer.\"", "\"If she calls, tell her I'm vacuuming. I'm ALWAYS vacuuming.\"", "\"I've waited twelve years for this day. Take everything.\""]},
	"klaksony": {"text": "Play the car horns", "hold": 5.0, "sound": ["workshop/horn_melody", 3.0, 45.0], "fx": "organ", "say": ["A concerto for six horns and one grudge.", "Somebody honked back from the street. We've got a brass section.", "The dog's howling a third above. He has an ear for it.", "The piece is called \"It's Green Already.\" Composer unknown, furious.", "A driver in the third row wants an encore. He's using one finger."]},
	"grzybek": {"text": "Press STOP", "hold": 2.4, "sound": ["domy/alarm", -6.0, 24.0], "say": ["The crusher doesn't know that word.", "Green means go. Red means go faster.", "The belt sighed. Then it kept going.", "The button's cable ends three feet away. In the grass.", "The boss says, \"It's for the insurance guy. It works on him.\""]},
	"strajk": {"text": "Ask what the strike's about", "hold": 2.8, "sound": ["emotes/clap", -2.0, 20.0], "say": ["\"The cake! And the chairs! In that order!\"", "\"We've been on strike since 1989. Nobody noticed.\"", "\"Want a sausage? A solidarity sausage?\"", "\"They're taking the safe? Then what are they not going to pay us from?\"", "\"Down with Monday! Monday, down!\""]},
	"zupa": {"text": "Ask for some soup", "hold": 2.6, "sound": ["emotes/gulp", 0.0, 14.0], "say": ["\"Red or green? They taste the same.\"", "\"Seconds are a punishment, not a reward.\"", "The bun bounced off the counter. Twice.", "\"Nobody's ever complained about this soup. Twice.\"", "The ladle stands up by itself. This soup has character."]},
	"spioch": {"text": "Wake him up (try to)", "hold": 3.0, "sound": ["emotes/snore", 2.0, 20.0], "say": ["\"I'm on overtime,\" mumbled the newspaper.", "He snores in time with the press.", "\"Shift change? Change me to my left side.\"", "Sleep quota, 240% complete.", "His shoe twitched. That means \"no.\""]},
	"sekretarka": {"text": "Ask the secretary", "hold": 2.8, "sound": ["ui/tel_gada_halinka", -2.0, 16.0], "say": ["\"The chairman is busy being made of gold.\"", "\"Please take a number. We're out of numbers.\"", "\"The safe? Only the chairman knows the code. And me. And the courier.\"", "\"Freight elevator, please. The stairs are for people with a plan.\"", "\"Yes, yes... no, no... it's the wrong number, but he's nice.\""]},
	"wozek_ziemniaki": {"text": "Peek in the stroller", "hold": 2.2, "sound": ["emotes/exhale", 0.0, 12.0], "say": ["Potatoes. They're asleep. Shh.", "Three generations and forty pounds of russets.", "One of them has his grandfather's eyes.", "The barrel next to it is gurgling. Cabbage has dreams too.", "A note says, \"Do not wake before Sunday.\""]},
	"garnek": {"text": "Stir the pot", "hold": 2.2, "sound": ["emotes/gulp", -2.0, 14.0], "say": ["Two hundred and fourteen dumplings. One of them winked.", "The spoon stands up by itself. Since Wednesday.", "Grandma yells from the living room, \"Not so fast, you'll offend them!\"", "It's bubbling in a major key.", "A pot for an entire regiment. The regiment gave up."]},
	"reklamowki": {"text": "Pull out a plastic bag", "hold": 1.6, "sound": ["items/szust", 0.0, 14.0], "say": ["There was a plastic bag inside. With a plastic bag in it.", "The store on this bag closed in 1996.", "You took out one. Two more appeared. Physics.", "The whole house rustled. Seven cats looked up.", "A limited edition, department store, 1984. Grandma values it at one house."]},
	"tort": {"text": "Eat a slice (from which side?)", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.8, "say": ["Her half, raspberry and triumph.", "His half, dry. Like the conversation.", "You got the groom. Marzipan. A little bitter.", "There's a hacksaw in the sponge cake. A classic.", "This cake's from 2017. As fresh as the feelings."]},
	"motor": {"text": "Start the machine", "hold": 3.2, "sound": ["workshop/horn_melody", 3.0, 40.0], "fx": "confetti", "say": ["The engine plays an ice cream truck jingle. That's her side.", "There's glitter in the carburetor. So much glitter.", "From the middle forward, rebellion. From the middle back, daisies.", "The bows held up better than the marriage.", "Eight hundred cc's and one teardrop. His."]},
	"gacha": {"text": "Win a pet", "hold": 3.2, "sound": ["domy/bandyta", -2.0, 18.0], "move": ["spin", 0.0, 2.2], "wait": 2.2, "say": ["The capsule has a note in it. \"Back in a minute.\"", "Congratulations! It's a rock. His name's Darren.", "A hamster. No, a hairball. No, a hamster.", "An egg. Instructions, \"Wait and regret.\"", "The capsule hissed. Give it back. Quickly.", "A goldfish. Some assembly required."]},
	"klient_fryzjer": {"text": "Talk to the customer", "hold": 2.6, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["\"What? Nine dollars. The people place wants forty.\"", "\"The poodle, please. Short on the sides.\"", "\"The dog lady gets me like nobody else.\"", "\"I got a treat at the end. And a sticker.\"", "\"No, I don't bite. Unless the clippers pull.\""]},
	"agentka": {"text": "Ask about the price", "hold": 2.8, "sound": ["ui/tel_gada_halinka", -2.0, 16.0], "say": ["\"This manor has soul! Exactly one, it's in the attic.\"", "\"Cold? That's the air conditioning. Please don't ask where it's plugged in.\"", "\"The previous owners never got out... of debt! Out of debt.\"",
		"\"The ghost is included. We don't accept ghost returns.\"", "\"A cookie? Just one. The finger-shaped ones are... finger-shaped.\"", "\"Sold! Oh, no, that was a scream.\""]},
	"paszcza": {"text": "Feed a bill to the fire", "hold": 2.2, "sound": ["emotes/burp", 5.0, 26.0], "wait": 0.7, "fx": "fire", "say": ["The fireplace ate the electric bill. It burped with relief.", "It liked that. It's asking for the gas bill.", "Green fire. It's eco-friendly. Maybe. Probably not.", "Count your fingers. Still ten? That costs extra.", "A molar cracked. It bit into the property tax."]},
	"donikad": {"text": "Look in the walk-in closet", "hold": 4.6, "sound": ["items/wieko_skrzyp", 3.0, 22.0], "move": ["hinge", 1.9, 4.4], "wait": 1.0, "say": ["A wall. Something blinked behind it.", "Room for one shirt. It's bricked in.", "From behind the bricks, \"Occupied since 1911!\"", "The architect called it \"a space open to interpretation.\"", "\"Could you pass me a sandwich? A flat one?\""]},
	"piatka": {"text": "High-five the wall", "hold": 1.2, "sound": ["wlamanie/kapec", 0.0, 16.0], "say": ["SMACK. The wall has a better grip than you.", "The third hand threw the horns. It respects metal.", "This hand's been holding a scarf since 1902. Nobody came back for it.", "A handshake without the rest of the body. Like a job interview."]},
	"waga": {"text": "Step on the scale", "hold": 2.0, "sound": ["ui/komp_bip", 0.0, 12.0], "say": ["The scale says, \"One at a time, please.\"", "180 pounds. With shoes. The shoes are 45.", "The scale reads \"UH-OH.\"", "One eye says 130 pounds. The other eye says 210."]},
	"gong": {"text": "Hit the gong", "hold": 2.0, "sound": ["items/gong", 2.0, 40.0], "move": ["swing", 0.7, 3.0], "say": ["ROUND ONE! You versus the piano.", "Round two. The piano's ahead.", "End of the round. The stairs won."]},
	"gong_sukcesu": {"text": "Hit the success gong", "hold": 2.4, "sound": ["items/gong", 2.0, 40.0], "move": ["swing", 0.7, 3.0], "fx": "confetti", "say": ["Sale! (one stapler, used)", "Funding round closed. And locked.", "Success! Now who's cleaning up the confetti?"]},
	"dzwon": {"text": "Ring the bell", "hold": 2.0, "sound": ["items/gong", -2.0, 34.0], "move": ["swing", 0.7, 3.0], "say": ["Last call!", "Ding dong. Nobody came.", "All aboard! Couch first."]},
	"dzwonek_trumna": {"text": "Ring (in case you woke up)", "hold": 2.4, "sound": ["items/gong", -4.0, 30.0], "move": ["swing", 0.7, 3.0], "say": ["Something in the coffin knocked back. Or it's the pipes.", "Instructions, \"Ring three times. Nobody will open then either.\"", "The client has no complaints."]},
	"kolo": {"text": "Spin the Wheel of Pivots", "hold": 5.0, "sound": ["domy/kolo", 0.0, 24.0], "move": ["spin", 0.0, 4.2], "wait": 4.2, "say": [
			"PIVOT! Rideshare for couches.", "PIVOT! Couch in the cloud.", "PIVOT! Staplers, but it's a subscription.", "PIVOT! AI that carries washing machines.", "PIVOT! Fire everybody. Again.",
			"PIVOT! Buy a second unicorn.", "PIVOT! Get a real job.", "PIVOT! Another wheel."]},
	"bandyta": {"text": "Play (just for fun)", "hold": 3.8, "sound": ["domy/bandyta", 0.0, 22.0], "move": ["", 0.0, 0.0], "wait": 3.0, "say": [
			"COUCH • COUCH • STAIRS. So close!", "Three cherries! You win nothing, but with class.", "7 • 7 • 6. A classic.", "The machine ate your coin and burped.", "BEER • BEER • BEER. You won, but it got spilled."]},
	"konfetti": {"text": "Press the button", "hold": 1.6, "sound": ["sprzet/konfetti", 0.0, 34.0], "move": ["press", 0.03, 0.4], "fx": "confetti"},
	"tajny_guzik": {"text": "Press the CEO's secret button", "hold": 3.2, "sound": ["domy/niszczarka", 0.0, 24.0], "move": ["press", 0.03, 0.4], "fx": "paper", "say": ["Documents destroyed. Which documents?", "Shredder, 1. Repo man, 0.", "That was the payroll. It was short."]},
	"alarm": {"text": "DO NOT PRESS", "hold": 4.5, "sound": ["domy/alarm", -2.0, 45.0], "move": ["press", 0.03, 0.4], "fx": "alarm", "say": ["That was an art installation called \"Alarm.\" 2023, siren, shame.", "Bravo. You are now part of the exhibition.", "Security's on its way. He's sore from the gym, he'll be here tomorrow."]},
	"mobil": {"text": "Give the art a spin", "hold": 1.0, "sound": ["items/szust", -4.0, 14.0], "move": ["turn", 9.0, 6.5]},
	"banan": {"text": "Admire the banana", "hold": 1.5, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["Worth 120 thousand. There was another one yesterday, but Lenny got hungry.", "It smells like art. And a little like banana.", "The artist replaces it every Tuesday. The tape's original."]},
	"ksiega": {"text": "Look in the guest book", "hold": 1.5, "sound": ["ui/notebook_open", 0.0, 10.0], "say": ["\"Lovely service. Good sandwiches. 5/5.\"", "\"I'll definitely be back.\" Signed, everybody.", "\"I don't get any of it, but it's expensive.\"", "\"I was looking for the bathroom.\" 14 entries like that."]},
	"organy": {"text": "Play the organ", "hold": 6.0, "sound": ["domy/organy", 2.0, 45.0], "fx": "organ", "say": ["You played the only song you know. It fit.", "All the candles dimmed. For drama.", "Somebody's clapping in the back pew. The pew's empty."]},
	"czaszka": {"text": "Light a candle and ask", "hold": 4.0, "sound": ["domy/krysztal", -2.0, 24.0], "say": ["The spirits say, \"Left side higher.\"", "The spirits say, \"Not through the window.\"", "The spirits say, \"It's not us. It's Jerome.\"", "The spirits are silent. They're mad about the armchair."]},
	"kukulka": {"text": "Rush the cuckoo", "hold": 3.4, "sound": ["domy/kukulka", 0.0, 26.0], "move": ["slide", 0.16, 3.0], "say": ["The cuckoo came out, took a look, and went back in.", "Cuckoo. So it's three. Or six.", "Time flies when you're carrying somebody else's piano."]},
	"spizarnia": {"text": "Sneak something from a jar", "hold": 2.0, "sound": ["emotes/gulp", 0.0, 10.0], "say": ["A pickle from 1994. Good year.", "That wasn't jam.", "Grandma counted the jars. She always counts."]},
	"skarbonka": {"text": "Shake the piggy bank", "hold": 1.2, "sound": ["domy/dzwonek", -4.0, 10.0], "say": ["Inside there's a button, a penny, and a note that says, \"I know it's you.\"", "It jingles. The mother-in-law heard it from the train.", "The cat gives you a look of reproach. A ceramic one."]},
	"rzutki": {"text": "Throw a dart", "hold": 0.6, "sound": ["domy/rzutka", 0.0, 14.0], "fx": "dart", "say": ["20 points!", "Double three. Maybe.", "Into the wall. She got the wall.", "Bull's-eye! (nobody was looking)", "7 points and a hole in the wallpaper."]},
	"talerze": {"text": "Straighten the plates", "hold": 1.6, "sound": ["domy/talerz", 0.0, 24.0], "say": ["This one was hers. This one was his. This one was actually nice.", "Wedding plates. In about as many pieces as the marriage.", "Relax. Nobody liked that one anyway."]},
	"selfie": {"text": "Take a selfie", "hold": 1.6, "sound": ["sprzet/migawka", 0.0, 14.0], "fx": "flash", "say": ["3 likes. Two are from your mom.", "#moving #pain #sponsored", "You tagged the couch. The couch hasn't confirmed.", "Reach, one zip code."]},
	"syrena": {"text": "Pull the rope", "hold": 2.6, "sound": ["workshop/horn_truck", 2.0, 50.0], "say": ["TOOOOT. The ship left without you.", "Customs is pretending they didn't hear that. So are you.", "You scared the seagull. The seagull's already on its way back."]},
	"syrena_fab": {"text": "Turn on the factory siren", "hold": 5.0, "sound": ["domy/syrena_fab", 2.0, 55.0], "say": ["Quitting time! (since 1989)", "Shift B, to work. You're shift B.", "Three people in town just ate a sandwich out of reflex."]},
	"odbij": {"text": "Punch the time card", "hold": 1.0, "sound": ["domy/odbij", 0.0, 14.0], "say": ["Late by 35 years.", "Card punched. Overtime's unpaid, as always.", "The clock says thanks, Frank."]},
	"wajcha": {"text": "Pull the lever", "hold": 1.4, "sound": ["van/handbrake_on", 2.0, 20.0], "move": ["flip", 1.7, 0.35], "say": ["Somewhere far away a light went out.", "Nothing. Suspiciously nothing.", "Something buzzed and took offense.", "The lever's a dummy. A good one."]},
	"zamiec": {"text": "Turn on the blizzard", "hold": 6.0, "sound": ["domy/zamiec", 0.0, 34.0], "move": ["flip", 1.7, 0.35], "fx": "snow", "say": ["Winter has surprised the movers.", "Zero degrees and windy. The mammoth smiled.", "Forecast, ice, and in the afternoon, ice."]},
	"klakson_wozek": {"text": "Honk the forklift", "hold": 1.6, "sound": ["workshop/horn_clown", 2.0, 40.0], "say": ["The sign said, do not honk.", "The seagulls filed a complaint.", "The forklift's inspection is valid until 1994.", "Now everybody knows there's nobody here."]},
	"karty": {"text": "Play a hand", "hold": 2.0, "sound": ["domy/kolo", -4.0, 16.0], "say": ["Five aces. Lenny says that's normal.", "You win a sandwich. With a bite out of it.", "You lose. You're carrying the one that doesn't bark.", "A successful bluff. Nobody was looking, but successful.", "A pair of twos. The seagull has four of a kind."]},
	"nie_tygrys": {"text": "Look in the crate", "hold": 2.6, "sound": ["items/skrzek", 0.0, 26.0], "wait": 0.6, "say": ["It's a hamster. A big one. Orange. With stripes.", "The hamster's purring. So's the floor.", "The animal licked its lips and looked at your buddy.", "It's offering a paw. Don't take it.", "Diet, fish, shoes, customs officers."]},
	"niszczarka": {"text": "Destroy the evidence", "hold": 3.0, "sound": ["domy/niszczarka", 0.0, 20.0], "fx": "paper", "say": ["Evidence destroyed. The receipt for the shredder's still here.", "That was a menu.", "That was your contract. The original.", "The shredder burped."]},
	"tunczyk": {"text": "Smack the tuna", "hold": 0.8, "sound": ["wlamanie/kapec", 2.0, 24.0], "move": ["swing", 0.55, 2.8], "say": ["SMACK. The tuna had no comment.", "Frozen to the bone. The bones are yours.", "84 pounds. Sushi for the whole street.", "It sways like the boss after his birthday.", "The fish is looking. The fish remembers."]},
	"lodowy": {"text": "Knock on the ice", "hold": 2.6, "sound": ["domy/krysztal", -2.0, 22.0], "wait": 0.7, "say": ["(from inside, very quietly) \"Is it quitting time?\"", "Somebody in there blinked. Or it's an air bubble.", "The sign says, \"Do not thaw before the holidays.\"", "\"Close the door, there's a draft.\"", "He's been standing here since yesterday. Yesterday it was somebody else."]},
	"herbata": {"text": "Have some tea", "hold": 2.4, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["The feeling's back in your fingers. In eight of them, for sure.", "Tea from 1978. As strong as Roman.", "Three spoons of sugar and one of nails.", "There was an icicle in the mug. There isn't now."]},
	"lody": {"text": "Pour yourself some ice cream", "hold": 2.6, "sound": ["domy/lody", 0.0, 14.0], "say": ["Vanilla. Brain freeze on the house.", "Flavor, blue.", "The machine went \"pfff,\" and that was the pistachio."]},
	"chomik": {"text": "Spin the hamster wheel", "hold": 1.2, "sound": ["domy/kolowrotek", -2.0, 14.0], "move": ["spin", 0.0, 3.2], "say": ["Hank the hamster's training for a marathon. Remotely.", "The store's power came back for 3 seconds."]},
	"rekin": {"text": "Look in the drain", "hold": 1.6, "sound": ["sprzet/pisk_gumy", 2.0, 18.0], "move": ["slide", 0.30, 1.2], "say": ["SHARK! It's rubber. Your heart isn't.", "A fish that's not on the price list.", "Teeth, eight. Fear, nine."]},
	"kaczka": {"text": "Squeeze the toy", "hold": 0.5, "sound": ["sprzet/kaczka", 0.0, 24.0], "say": ["Quack.", "Quack?", "QUACK.", "Every dog in the neighborhood is waiting for you now."]},
	"barek": {"text": "Look in the chairman's bar", "hold": 2.0, "sound": ["emotes/gulp", 0.0, 10.0], "say": ["\"Progress\" cognac. Distilled in Hall 1.", "It's an iced tea bottle. The chairman was no fool.", "The label says, \"Only when the plan's been met.\" It's full."]},
}

@export var kind: String = "swiatlo"
@export var size: Vector3 = Vector3(0.3, 0.3, 0.2)
@export var model: PackedScene            ## ruchoma część (środek w środku pola)
@export var lamps: PackedStringArray      ## włącznik: nazwy lamp obok (dzieci Shell)
@export var say: PackedStringArray        ## własne teksty zamiast tych z KINDS

var busy: float = 0.0
var off: bool = false          ## światło zgaszone / wajcha przełożona
var _t: float = -1.0
var _visual: Node3D
var _alarm: OmniLight3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)
	if model != null:
		_visual = model.instantiate()
		add_child(_visual)
		WalkinShell.dress(_visual)
		for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 30.0
			if not kind in ["worek", "tunczyk"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "szef_boks":     # podstawa z gymkit.py, na niej Ważniak z boss_dummy.py
			_visual.add_child((load("res://assets/models/zlecenia/zab_szef_gora.glb") as PackedScene).instantiate())
		if kind == "tunczyk":
			cs.position.y = -0.75
		elif kind == "worek":
			cs.position.y = -0.95      # zawieszony wysoko, celuje się w korpus
		elif kind == "szef_boks":
			cs.position.y = 0.72
		elif kind == "gruszka":
			cs.position.y = -0.18
		elif kind == "rodeo":
			cs.position.y = 0.32
		elif kind == "kowadlo":
			cs.position.y = -1.45
		elif kind == "zszywacz":
			cs.position = Vector3(0, 0, 0.32)
		elif kind == "mobil":
			cs.position.y = -1.6
		elif size.y > 0.55 and kind in ["gong", "gong_sukcesu", "dzwon", "dzwonek_trumna"]:
			cs.position.y = -0.25
	set_process(false)


func interact_text() -> String:
	if busy > 0.0:
		return ""
	var k: Dictionary = KINDS[kind]
	return k["off"] if off and k.has("off") else k["text"]


func interact() -> void:
	if busy > 0.0:
		return
	if multiplayer.is_server():
		_server_use(multiplayer.get_unique_id())
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_use(multiplayer.get_remote_sender_id())


func _server_use(peer: int) -> void:
	if busy > 0.0:
		return
	HeistSession.noise(global_position, clampf(0.02 + float((KINDS[kind]["sound"] as Array)[2]) * 0.011, 0.0, 0.7) if kind != "swiatlo" else 0.012, KINDS[kind]["text"].to_lower())
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_play(peer, randi() & 0xFFFF, not off)
	else:
		_rpc_play.rpc(peer, randi() & 0xFFFF, not off)


@rpc("authority", "call_local", "reliable")
func _rpc_play(peer: int, roll: int, now_off: bool) -> void:
	var k: Dictionary = KINDS[kind]
	busy = float(k["hold"])
	off = now_off
	_t = 0.0
	set_process(true)
	if not lamps.is_empty():
		_switch_lamps()
	var s: Array = k["sound"]
	_sound(String(s[0]), float(s[1]), float(s[2]))
	if k.has("move") and String(k["move"][0]) == "spin":
		_spin_to = TAU * (4.0 + float(roll % 8) / 8.0) + PI / 8.0
	if k.has("move") and String(k["move"][0]) == "wobble":
		_lean = -PI / 2.0 + PI * float(roll % 16) / 15.0 + PI
	_effect(String(k.get("fx", "")), roll)
	get_tree().call_group("live", "react", "toy")
	var lines: Array = Array(say) if not say.is_empty() else (k.get("say", []) as Array)
	if not lines.is_empty():
		_tell(peer, lines[roll % lines.size()], float(k.get("wait", 0.25)))


var _spin_to: float = 0.0
const ROUND: float = 0.40                 ## promień kulistego spodu manekina
var _lean: float = 0.0                   ## w którą stronę przewraca się dmuchany szef


func _sound(file: String, db: float, far: float) -> void:
	var path: String = "res://assets/audio/%s.wav" % file
	if not ResourceLoader.exists(path):
		path = path.replace(".wav", ".ogg")
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = randf_range(0.96, 1.04)
	p.unit_size = 5.0
	p.max_distance = far
	p.bus = &"Effects"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Wynik czyta ten, kto użył, i wszyscy, którzy stoją blisko (śmieszniej razem).
func _tell(peer: int, line: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	if not is_inside_tree():
		return
	GuestFace.speak(self, line)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if peer == multiplayer.get_unique_id() or (me != null and me.global_position.distance_to(global_position) < NEAR):
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _switch_lamps() -> void:
	for id: String in lamps:
		var lamp := get_parent().get_node_or_null(id) as OmniLight3D
		if lamp != null:
			lamp.visible = not off


func _process(delta: float) -> void:
	busy = maxf(busy - delta, 0.0)
	_t += delta
	var still: bool = _move()
	if _alarm != null:
		_alarm.light_energy = 3.0 * (0.5 + 0.5 * sin(_t * 14.0))
		if _t > 4.0:
			_alarm.queue_free()
			_alarm = null
	if busy <= 0.0 and still and _alarm == null:
		set_process(false)


## Ruch modelu w chwili _t; true = już stoi.
func _move() -> bool:
	if _visual == null or not KINDS[kind].has("move"):
		return true
	var m: Array = KINDS[kind]["move"]
	var amount: float = m[1]
	var time: float = m[2]
	var p: float = clampf(_t / maxf(time, 0.01), 0.0, 1.0)
	match String(m[0]):
		"swing":
			_visual.rotation.x = -amount * sin(_t * 7.0) * exp(-_t * 1.5) * (1.0 - p)
			_visual.rotation.z = amount * 0.35 * sin(_t * 5.1) * exp(-_t * 1.3) * (1.0 - p)
		"spin":
			_visual.rotation.z = -_spin_to * (1.0 - pow(1.0 - p, 3.0))
		"turn":
			_visual.rotation.y = amount * (1.0 - pow(1.0 - p, 3.0))
		"slide":
			# trzy kuknięcia u kukułki, jeden wyskok u reszty
			var n: float = 3.0 if kind == "kukulka" else 1.0
			_visual.position.z = amount * pow(absf(sin(PI * n * p)), 0.45) if p < 1.0 else 0.0
		"press":
			_visual.position.z = -amount * sin(PI * p)
		"rise":                    # ręka z grobu: wystrzela, macha i chowa się
			var up: float = smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.86, 1.0, p))
			_visual.position.y = amount * up
			_visual.rotation.z = 0.32 * sin(_t * 9.0) * up
		"wobble":                  # wańka-wstańka: leci w jedną stronę i wraca coraz mniej
			var q: float = amount * sin(_t * 5.2) * exp(-_t * 1.15) * (1.0 - p)
			var axis := Vector3(cos(_lean), 0.0, sin(_lean))
			var centre := Vector3(0, ROUND, 0)      # toczy się po kulistym spodzie, nie wchodzi w podłogę
			_visual.basis = Basis(axis, q)
			_visual.position = centre + axis.cross(Vector3.UP) * q * ROUND - _visual.basis * centre
		"speed":                   # gruszka bokserska
			_visual.rotation.x = -amount * absf(sin(_t * 26.0)) * exp(-_t * 3.2) * (1.0 - p)
			_visual.rotation.z = 0.2 * sin(_t * 19.0) * exp(-_t * 3.0) * (1.0 - p)
		"hinge":                   # drzwi: uchylają się ze skrzypem, chwilę stoją, zatrzaskują
			_visual.rotation.y = -amount * smoothstep(0.0, 0.22, p) * (1.0 - smoothstep(0.86, 0.92, p))
		"rattle":                  # ktoś w środku: trzy szarpnięcia drzwiami
			var r: float = maxf(sin(_t * 6.6), 0.0) * (1.0 - p)
			_visual.position.z = amount * absf(sin(_t * 47.0)) * r
			_visual.rotation.z = 0.012 * sin(_t * 39.0) * r
		"rodeo":                   # wierzgająca kanapa: rozpędza się i hamuje
			var k: float = sin(PI * p) * (1.0 - p) * 1.6
			_visual.rotation = Vector3(sin(_t * 11.0) * amount, sin(_t * 3.1) * 1.9, sin(_t * 7.3) * amount * 0.7) * k
			_visual.position.y = absf(sin(_t * 11.0)) * 0.09 * k
		"bite":                    # szczęka zszywacza: zamyka się i odskakuje
			_visual.rotation.x = amount * pow(sin(PI * p), 0.5) if p < 1.0 else 0.0
		"flip":
			_visual.rotation.x = lerpf(0.0 if off else amount, amount if off else 0.0, ease(p, 0.4))
	return p >= 1.0


func _effect(fx: String, roll: int) -> void:
	var at: Vector3 = global_position
	var out: Vector3 = global_basis.z
	match fx:
		"cue":
			get_tree().call_group("cue", "show_cue", roll)
		"organ":
			get_tree().call_group("organ", "play", roll)
		"fire":
			get_tree().call_group("fire", "burst")
			_cloud(Color(0.55, 1.0, 0.35), 60, at + out * 0.1, out + Vector3.UP * 1.2, 1.3, Vector2(0.018, 0.018), 3.6, 0.6)
		"hearse":
			get_tree().call_group("hearse", "bounce", roll)
		"party":
			_party()
		"turbo":
			get_tree().call_group("treadmill", "turbo")
		"drop":
			get_tree().call_group("disco", "burst")
		"smoke":
			_smoke(at + out * 0.3)
		"bid":
			get_tree().call_group("price_ticker", "bid", roll)
		"confetti":
			GearFx.confetti(get_tree(), at + out * 0.35 + Vector3.UP * 0.4, (out + Vector3.UP * 1.4).normalized())
		"paper":
			_cloud(Color(0.98, 0.95, 0.86), 90, at + out * 0.3 + Vector3.UP * 0.6, out + Vector3.UP, 2.6, Vector2(0.03, 0.12), 4.0, 0.5)
		"snow":
			_cloud(Color(1, 1, 1), 220, at + out * 1.5 + Vector3.UP * 1.6, out, 3.4, Vector2(0.035, 0.035), 5.5, 0.0)
		"water":
			_cloud(Color(0.70, 0.90, 1.0), 260, at + out * 0.10 + Vector3.UP * 0.42, Vector3.DOWN, 0.55, Vector2(0.010, 0.05), 3.2, 0.0, 14)
		"flash":
			var flash := OmniLight3D.new()
			flash.light_color = Color(1, 0.97, 0.94)
			flash.omni_range = 6.0
			flash.light_energy = 9.0
			add_child(flash)
			flash.position = Vector3(0, 0, 0.4)
			var tw := flash.create_tween()
			tw.tween_property(flash, "light_energy", 0.0, 0.35)
			tw.tween_callback(flash.queue_free)
		"alarm":
			if _alarm == null:
				_alarm = OmniLight3D.new()
				_alarm.light_color = Color(1, 0.08, 0.05)
				_alarm.omni_range = 9.0
				add_child(_alarm)
				_alarm.position = Vector3(0, 1.0, 0.6)
		"dart":
			_dart(roll)


## Inteligentny dom: cztery sekundy kolorowych świateł.
func _party() -> void:
	var l := OmniLight3D.new()
	l.omni_range = 7.0
	l.light_energy = 3.5
	add_child(l)
	l.global_position = global_position + Vector3.UP * 0.9 + global_basis.z * 0.8
	var tw := l.create_tween()
	for i in 10:
		tw.tween_property(l, "light_color", Color.from_hsv(fposmod(0.83 + i * 0.27, 1.0), 0.75, 1.0), 0.08)
		tw.tween_interval(0.32)
	tw.tween_callback(l.queue_free)


## Dymiarka: miękkie kłęby, które kładą się na parkiecie i powoli rzedną.
func _smoke(at: Vector3) -> void:
	var c := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	var puff := GradientTexture2D.new()
	puff.gradient = ramp
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = puff
	mat.albedo_color = Color(0.86, 0.80, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.4
	quad.material = mat
	c.mesh = quad
	c.amount = 34
	c.lifetime = 6.5
	c.one_shot = true
	c.explosiveness = 0.15
	c.direction = global_basis.z + Vector3.UP * 0.05
	c.spread = 26.0
	c.initial_velocity_min = 0.8
	c.initial_velocity_max = 2.0
	c.damping_min = 0.35
	c.damping_max = 0.6
	c.gravity = Vector3(0, 0.02, 0)
	c.angle_max = 360.0
	c.angular_velocity_max = 14.0
	c.scale_amount_min = 0.8
	c.scale_amount_max = 1.7
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.35, 0.9))
	grow.add_point(Vector2(1.0, 1.0))
	c.scale_amount_curve = grow
	var thin := Gradient.new()
	thin.offsets = PackedFloat32Array([0.0, 0.08, 0.6, 1.0])
	thin.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	c.color_ramp = thin
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(c)
	c.global_position = at
	c.emitting = true
	c.finished.connect(c.queue_free)


var _darts: Array[Node3D] = []


## Lotka zostaje w tarczy (albo obok niej); najstarsze znikają.
func _dart(roll: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var a: float = rng.randf() * TAU
	var r: float = sqrt(rng.randf()) * size.x * 0.62
	var dart := Node3D.new()
	for part: Array in [[0.006, 0.10, 0.05, Color(0.8, 0.8, 0.82)], [0.016, 0.05, 0.115, [Color(0.85, 0.2, 0.18), Color(0.2, 0.4, 0.75), Color(0.95, 0.75, 0.2)][roll % 3]]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0]
		c.bottom_radius = float(part[0]) * 0.5
		c.height = part[1]
		c.radial_segments = 6
		c.rings = 0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[3]
		c.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.rotation.x = PI / 2.0
		mi.position.z = part[2]
		dart.add_child(mi)
	add_child(dart)
	dart.position = Vector3(cos(a) * r, sin(a) * r, 0.7)
	dart.rotation = Vector3(rng.randf_range(-0.25, 0.1), rng.randf_range(-0.2, 0.2), 0)
	create_tween().tween_property(dart, "position:z", -0.03, 0.10).set_delay(0.05)
	_darts.append(dart)
	if _darts.size() > 9:
		_darts.pop_front().queue_free()


func _cloud(color: Color, amount: int, at: Vector3, dir: Vector3, life: float, flake: Vector2, speed: float, burst: float, cycles: int = 1) -> void:
	var c := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = flake
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if flake.x == flake.y:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	c.mesh = quad
	c.amount = amount
	c.lifetime = life
	c.one_shot = cycles == 1
	c.explosiveness = burst
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.15, 0.1, 0.15) if burst > 0.0 else Vector3(1.6, 0.8, 1.6)
	c.direction = dir.normalized()
	c.spread = 42.0
	c.initial_velocity_min = speed * 0.4
	c.initial_velocity_max = speed
	c.damping_min = 1.5
	c.damping_max = 3.0
	c.gravity = Vector3(0, -1.6 if burst > 0.0 else -0.7, 0)
	c.angle_max = 360.0
	c.angular_velocity_max = 320.0
	c.particle_flag_rotate_y = burst > 0.0
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(c)
	c.global_position = at
	c.emitting = true
	if cycles > 1:       # prysznic: wąski strumień, leci przez kilka sekund
		c.emission_box_extents = Vector3(0.05, 0.01, 0.05)
		c.spread = 6.0
		c.gravity = Vector3(0, -9.0, 0)
		c.angle_max = 0.0
		c.angular_velocity_max = 0.0
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		get_tree().create_timer(life * cycles).timeout.connect(c.set.bind("emitting", false))
	get_tree().create_timer(life * (cycles + 1.0) + 0.5).timeout.connect(c.queue_free)
