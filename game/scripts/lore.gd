class_name Lore
## v0.13: "A Tale of Vael" - the readable books, scrolls and letters of the Western Reach.
## Each one is a codex entry once read. Places: "village:x,z" (offset from the square), a POI id
## (+ offset), or "story" (handed out by the main quest).

const BOOKS := {
	"charter": {"title": "The Charter of the Ninth", "where": ["village", Vector3(-12.0, 0, -5.5)],
		"text": "Copied in a careful hand and kept on a reading table outside the Vey hall:\n\n\"We, the Ninth Legion, having marched out of a burning empire, set down our standards in these empty valleys in the year 948 and name this land Vael. We raise Ironhold for the crown and Greyhaven for the watch. And we swear, on every shield of the Ninth, that the Legion shall never again take a throne for itself.\"\n\nSomeone has written underneath, much later: [i]They kept that oath. It cost them everything in the Fracture.[/i]"},
	"eira": {"title": "Eira Vey and the Seck War", "where": ["village", Vector3(-24.0, 0, -4.0)],
		"text": "A family record, the first pages brittle:\n\n\"In 1112 the Seck came down out of the Hollow Peaks - spell-weavers, once, before whatever they found under the mountain hollowed them out. The eastern marches fell in a season. Legionnaires, Circle mages and plain farmers stood together at the Chamber of Stars beneath Greyhaven and sealed them in again.\n\nEira Vey was sixteen and carried a pitchfork. She was one of nine who walked out. The crown made her Lady of the Western Reach. She is said to have asked for a plough horse instead.\"\n\nIn the margin, in a newer hand: [i]Two hundred years of Veys, and not one of us has been half as stubborn. - I.[/i]"},
	"circle": {"title": "On the Circle of the Ashen Staff", "where": ["village", Vector3(-12.0, 0, 0.5)],
		"text": "A pamphlet stamped with a grey staff:\n\n\"Magic is lawful in Vael under licence of the Circle of the Ashen Staff, formed after the Seck War to keep watch over the seals beneath Greyhaven and to see that no one goes looking for what the Seck found.\n\nUnlicensed weaving, the keeping of Seck writings and the opening of sealed places are crimes against the crown.\"\n\nA note tucked inside: [i]The Circle can't even agree with itself any more. Half of them want to patch the wards, half want to dig up the old binding artifacts and finish the Seck for good. - E.[/i]"},
	"quiet": {"title": "A Farmer's Almanac: The Long Quiet", "where": ["village", Vector3(10.0, 0, -9.0)],
		"text": "Weather notes, sowing days, and a short history on the back pages:\n\n\"After the war came the Long Quiet, 1115 to 1280. Good harvests. The goblin craftsmen of the hill towns signed the Treaty of 1150 and came down to trade. The Circle was given its charter. People stopped telling the war stories, and then they stopped remembering them.\n\nGrandmother used to say the quiet years were the dangerous ones. You forget where you put the lock.\""},
	"lirenne": {"title": "Proclamation of Queen Lirenne", "where": ["village", Vector3(9.0, 0, 3.0)],
		"text": "A faded proclamation by the quest board, the royal seal half torn away:\n\n\"Lirenne, by the grace of the Ninth's charter Queen of Vael, to her lords of the Reach, greeting. The roads shall be kept. The tithes shall be paid at Ironhold by midsummer. Rumours of creatures out of the eastern hills are not to be repeated in the market as fact.\"\n\nScrawled across the bottom: [i]Ironhold is a long way from here, your Majesty.[/i]"},
	"fracture": {"title": "The Fracture, 1281-1294", "where": ["lm_castle", Vector3(9.0, 0, 7.0)],
		"text": "Pages from a soldier's history, left on a broken table in the fort's yard:\n\n\"King Aldric died in 1281 with no clear heir. His sister and both his nephews raised banners. The Ninth Legion kept its oath and took no side - so every side called it traitor. Forts like Varn were stripped, burned or simply walked away from. By 1294 there was a crown again, but smaller, and the Meisters held Stoneford, and the Legion was a word old men used.\""},
	"scout": {"title": "A Legion Scout's Field Notes", "where": ["lm_castle", Vector3(-9.0, 0, 7.0)],
		"text": "Water-stained, the hand quick and neat:\n\n\"Day 4. Tracks on the east road that are not wolf and not man. They do not sink in the mud the way they should.\nDay 6. Patrol out of Varn did not come back. Captain says deserters. Captain says that about everything now.\nDay 9. Something stood at the edge of the firelight and watched us until dawn. It did not blink.\nRemnant of the Ninth: train in the old style, keep the old watch, trust the old oath.\""},
	"meister": {"title": "Meister's Terms of Trade", "where": ["port", Vector3(-8.0, 0, 9.0)],
		"text": "A brass-bound book chained to a post on the quay:\n\n\"STONEFORD. Free port under the Meisters. All goods may be landed here, by anyone, for the customary tenth. The Meisters do not ask where a cargo comes from, and do not answer questions about where it goes. Crown writs, Circle seals and family names carry no weight on these docks. Coin does.\"\n\nA clerk has added: [i]Purchases of grey glass, old Legion steel or anything that hums are to be reported to the Factor directly.[/i]"},
	"smuggler": {"title": "A Smuggler's Tally", "where": ["port", Vector3(5.0, 0, -9.0)],
		"text": "A tally of crates, most of it in code. The last lines are plain:\n\n\"Twelve crates of dark stone out of the Hollow Peaks, paid in Meister silver. The miners would not touch it bare-handed. Buyer wanted it shipped to Greyhaven and NOT through Ironhold. Since we loaded it, the crew all dream the same dream - something cold, talking from a long way down. Never again. Not for any price.\""},
	"treaty": {"title": "The Treaty of 1150", "where": ["goblins", Vector3(-24.0, 0, 6.0)],
		"text": "A carved goblin tally-board, with a human translation pinned to it:\n\n\"The clans of the hill towns, being craftsmen and traders, may settle under the crown and trade in any market of Vael, and shall be judged by the same law as any subject.\"\n\nThe board's back is carved in goblin script, newer and angrier: [i]Grub's clan never put a mark on any treaty. Hill towns sold the hills. We keep ours.[/i]"},
	"tablet": {"title": "Tablet of the Seck", "where": ["lm_cemetery", Vector3(7.0, 0, 6.0)],
		"text": "A slab of grey glass, cold to the touch, found leaning against the oldest grave. The marks on it are not quite writing; they seem to move when you are not looking straight at them. Underneath, someone from the Circle scratched a translation:\n\n\"We wove the stars and the stars wove back. We are many and we are patient. Lock the door and we will learn the lock.\""},
	"warden": {"title": "Road Warden's Report", "where": ["messenger", Vector3(3.0, 0, 2.0)],
		"text": "A report, never delivered:\n\n\"To the Lady of the Western Reach. The old eastern road is no longer safe past the second milestone. Three travellers missing this month, and a drover's whole flock gone in a night with no blood and no tracks. The animals that do come back are wrong: grey in the eyes, and they do not fear fire. I have asked Ironhold for men. Ironhold has asked me for the tithe.\""},
	"greyhaven": {"title": "A Pilgrim's Guide to Greyhaven", "where": ["crypt", Vector3(5.0, 0, 4.0)],
		"text": "A pocket guide with a pressed flower in it:\n\n\"Greyhaven stands east of the Hollow Peaks, the great fortress-monastery the Ninth built over the Chamber of Stars. Half its halls are shut now. A few Circle wardens keep the lamps lit. Pilgrims may visit the outer cloister but are asked not to linger on the lower stair, where the air is cold even in summer, and not to answer if they hear their name.\""},
	"peaks": {"title": "A Miner's Account of the Hollow Peaks", "where": ["trolls", Vector3(-10.0, 0, -10.0)],
		"text": "A miner's log, the last page torn:\n\n\"The Hollow Peaks are honeycombed - old Seck halls under every ridge, older than the Legion, older than the Empire. We broke into one at the ninth level. Clean walls of grey glass, and doors that had been sealed from the OUTSIDE. Foreman said leave it. The trolls came down out of the high passes the next week, like something had moved them on.\""},
	"letter": {"title": "Sealed Letter of the Circle", "where": ["story"],
		"text": "Ash-grey wax, the seal of the Ashen Staff, addressed to Lady Ilse Vey of Hearthvale:\n\n\"My lady - the seals beneath Greyhaven are failing faster than the Circle will admit in public. Wardens at the Chamber of Stars report frost on the inner door in midsummer. Tainted beasts have been seen as far west as your pastures. Greyholm was a Seck burial-hold before it was ever a cemetery: if anything stirs there, it will stir first. Do not trust the Circle's official word; it is divided. I will explain in person. - Magister Oren Vale, of the Ashen Staff\""},
}
const ORDER := ["charter", "eira", "quiet", "circle", "lirenne", "fracture", "scout", "treaty", "meister", "smuggler", "tablet", "warden", "letter", "greyhaven", "peaks"]

## The cold voice in the dark: one line per night's sleep while the seals fray.
const DREAMS := [
	"You dream of a stair going down, and frost on a door. Something on the other side says your name, patiently, as if it has all the time in the world.",
	"A cold voice, from very far below: \"The farm girl's line. Still holding the gate. How tired you must be.\"",
	"You dream of nine figures walking out of a dark hall, and of a tenth that did not, and is still waiting.",
	"In the dream the stars are woven into a net, and the net is fraying, thread by thread. A voice counts the threads.",
	"\"Lock the door,\" the voice whispers, amused, \"and we will learn the lock.\" You wake with cold hands.",
]

static func found() -> Array:
	return Game.flags.get("codex", [])

static func is_found(id: String) -> bool:
	return id in found()

## Marks a book as read (adds it to the codex). Returns true the first time.
static func mark_found(id: String) -> bool:
	if not BOOKS.has(id):
		return false
	if not Game.flags.has("codex"):
		Game.flags["codex"] = []
	if id in Game.flags["codex"]:
		return false
	Game.flags["codex"].append(id)
	return true
