class_name Tuning
## Every number and joke worth fiddling with lives here.

const PORT := 7777
const MAX_PLAYERS := 8
## Introduces players in the browser version. This is the PeerJS project's free
## public server: fine for playtests, but run your own before a real launch.
const MATCHMAKER := "wss://0.peerjs.com/peerjs"

const NPC_COUNT := 20
## Share of NPCs who raided the same costume rack as the hiders.
## Too low: hiders get caught instantly. Too high: costumes stop mattering.
const NPC_COSTUME_SHARE := 0.4
## Empty hider seats are filled with bots up to this number.
const MIN_HIDERS := 2

const BLEND_TIME := 15.0
const SEARCH_TIME := 225.0

const WALK_SPEED := 1.9 ## Shared by NPCs and hiders. Keep it shared.
const COP_SPEED := 3.0
const SHOE_PENALTY := 0.35 ## Speed lost per wrongly netted shopper.
const COP_MIN_SPEED := 1.6

const NET_RANGE := 2.0
const NET_COOLDOWN := 1.4
const WRONG_COOLDOWN := 6.0 ## Net is confiscated while everyone boos. Stops net-everybody tactics.
const TANTRUM_TIME := 4.0

const JINGLE_FIRST := 10.0
const JINGLE_EVERY := 30.0
const JINGLE_LENGTH := 5.0
const NPC_REACT := Vector2(0.35, 1.3)
const BOT_REACT := Vector2(1.3, 2.8)

const IDLE_LIMIT := 6.0 ## Stand still this long and an NPC gets worried.

enum Costume { NONE, SANTA, COWBOY, LOBSTER, SCUBA }
const COSTUME_NAMES := ["Nothing", "Santa", "Cowboy", "Lobster", "Scuba"]
const SIGNATURE_LINES := ["", "HO HO HO!", "YEEHAW!", "snip snip snip", "blub blub"]

const LOBBY_HINTS := [
	"Tonight's destination: Dress warm!",
	"Tonight's destination: You may see fish.",
	"Tonight's destination: Expect ice.",
	"Tonight's destination: Exotic fruit!",
]
const MELON_LINES := ["psst... they know", "you're the only one who gets me", "don't tell the cantaloupe",
	"we leave at dawn", "I told them you were a pumpkin"]
const QUEUE_LINES := ["is this line moving?", "I've been here since Tuesday", "great service here",
	"after you. no, after me", "do they take coupons?"]
const SAMPLE_LINES := ["it's FREE?!", "ooh, cheese", "my first cheese", "I'll take none. or nine.", "never had this before"]
const PAY_LINES := ["keep the change!", "paper, please", "thank you, nobody!"]
const FREEZER_LINES := ["*siiiigh*", "still peas", "nope", "hello in there", "it's different now"]
const SALUTE_LINES := ["HAIL CABBAGE", "so leafy", "my captain"]
const TANTRUM_LINES := ["I WANT THE MANAGER!", "I'M JUST A GUY!", "THIS IS MY GOOD FACE!", "I HAVE RIGHTS! AND SOUP!"]
const BOO_LINES := ["BOOO!", "shame!", "leave Gary alone!", "rude!"]
const WORRY_LINES := ["ARE YOU OKAY??", "IS THAT PERSON BROKEN?", "BLINK IF YOU NEED HELP!"]
const CAUGHT_LINES := ["...beep boop?", "worth it", "I regret nothing", "ok that's fair"]
const COP_MISS_LINES := ["aha! ...no", "hm. air.", "got it! (nothing)"]
const INTERCOM_LINES := [
	"Attention shoppers: please stop being suspicious. Thank you.",
	"Would the owner of a small goose please apologize to register zero.",
	"Cleanup on aisle two. And aisle three. Honestly, all of it.",
	"Today only: buy one melon, hear its secrets free.",
	"A reminder that the floor is for feet.",
]
