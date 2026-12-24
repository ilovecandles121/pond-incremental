--!strict
-- All tuning lives here. Change numbers, not code.
local Config = {}

Config.WORLD = 1024
Config.DAY = 240
Config.START_CLOCK = 48
Config.START_DISC = { x = 512, y = 512, r = 20 }
Config.HALL_RADIUS = 20
Config.EDGE_MARGIN = 44

Config.HALL = {
	{ name = "Puddle", cost = 0, expansions = 2, lily = 3, unlocks = "Minnows, lily pads, flower beds and stones.",
		story = "After the rain, one puddle stayed behind. Something small stirred in the water." },
	{ name = "Little Pond", cost = 600, expansions = 4, lily = 5, unlocks = "Carp, reeds, fences and birdhouses. Fishermen start to visit.",
		story = "Reeds took root along the bank and the first dragonflies arrived. So did the first fishing rods." },
	{ name = "Garden Pond", cost = 4500, expansions = 6, lily = 7, unlocks = "Frog rocks, scarecrows, benches and lanterns.",
		story = "Lily pads spread across the water. The frogs found the shore and sang the evenings in." },
	{ name = "Koi Pond", cost = 30000, expansions = 8, lily = 9, unlocks = "Koi, watchtowers and willows.",
		story = "Word spread past the meadow: a pond so rich in fish that anglers walk miles for it." },
	{ name = "Lantern Lake", cost = 190000, expansions = 10, lily = 11, unlocks = "Moonkoi and guard dogs.",
		story = "Lanterns line the banks, dogs patrol the shore, and the fish know they are home." },
	{ name = "Moon Lake", cost = 1200000, expansions = 12, lily = 13, unlocks = "The pond is complete.",
		story = "The meadow remembers a puddle. Everyone else just calls it home." },
}

Config.FISH = {
	minnow = { name = "Minnows", room = 1, rate = 0.5, hall = 1, base = 25, growth = 1.17, len = 13, icon = "fish", blurb = "Small silver fish." },
	carp = { name = "Carp", room = 2, rate = 3.5, hall = 2, base = 300, growth = 1.2, len = 17, icon = "bigfish", blurb = "Slow and golden." },
	koi = { name = "Koi", room = 3, rate = 14, hall = 4, base = 3500, growth = 1.22, len = 21, icon = "bigfish", blurb = "Lantern-bright." },
	moonkoi = { name = "Moonkoi", room = 4, rate = 55, hall = 5, base = 40000, growth = 1.24, len = 22, icon = "star", blurb = "They glow after dusk." },
}
Config.FISH_ORDER = { "minnow", "carp", "koi", "moonkoi" }

-- Placeable things. where: water | shore | land. scare: defends against fishermen.
Config.ITEMS = {
	lily = { name = "Lily Pad", icon = "lily", where = "water", hall = 1, base = 70, growth = 1.7, max = 13, radius = 7, group = "Pond", blurb = "Shade and shelter. Room for 2 more fish." },
	reeds = { name = "Reeds", icon = "reed", where = "shore", hall = 2, base = 180, growth = 1.6, max = 12, radius = 4, group = "Pond", blurb = "+10% food. Hides nearby fish from anglers." },
	frog = { name = "Frog Rock", icon = "clover", where = "shore", hall = 3, base = 1400, growth = 2.1, max = 5, radius = 6, group = "Pond", blurb = "+15% food. Sings at dusk." },
	flowers = { name = "Flower Bed", icon = "sparkle", where = "land", hall = 1, base = 40, growth = 1.35, max = 20, radius = 6, charm = 0.01, group = "Charm", blurb = "+1% food. Butterflies love it." },
	stone = { name = "Mossy Stone", icon = "gem", where = "land", hall = 1, base = 30, growth = 1.3, max = 20, radius = 5, charm = 0.005, group = "Charm", blurb = "+0.5% food. Quiet and sturdy." },
	birdhouse = { name = "Birdhouse", icon = "bird", where = "land", hall = 2, base = 500, growth = 1.8, max = 3, radius = 5, charm = 0.03, group = "Charm", blurb = "+3% food. Songbirds move in." },
	bench = { name = "Bench", icon = "heart", where = "land", hall = 3, base = 800, growth = 1.9, max = 4, radius = 8, charm = 0.02, group = "Charm", blurb = "+2% food. A good place to watch fish." },
	lantern = { name = "Lantern", icon = "lantern", where = "land", hall = 3, base = 1200, growth = 1.8, max = 6, radius = 4, charm = 0.02, night = 0.08, group = "Charm", blurb = "+2% food, +8% more at night." },
	willow = { name = "Willow", icon = "tree", where = "land", hall = 4, base = 6000, growth = 1.6, max = 4, radius = 14, charm = 0.05, group = "Charm", blurb = "+5% food. Its leaves trail in the water." },
	fence = { name = "Fence", icon = "fence", where = "shore", hall = 2, base = 60, growth = 1.12, max = 40, radius = 5, block = 15, group = "Defense", blurb = "Fishermen cannot cast from behind it." },
	scarecrow = { name = "Scarecrow", icon = "shield", where = "land", hall = 3, base = 900, growth = 1.9, max = 6, radius = 7, scare = { radius = 70, drain = 3 }, group = "Defense", blurb = "Frightens fishermen within a short range." },
	tower = { name = "Watchtower", icon = "tower", where = "land", hall = 4, base = 6000, growth = 2.2, max = 4, radius = 12, scare = { radius = 115, drain = 2 }, group = "Defense", blurb = "Sees them coming. Wide range, gentle scare." },
	doghouse = { name = "Guard Dog", icon = "hut", where = "land", hall = 5, base = 12000, growth = 2.2, max = 3, radius = 9, scare = { radius = 95, drain = 6 }, group = "Defense", blurb = "Chases fishermen off the bank." },
}
Config.ITEM_ORDER = { "lily", "reeds", "frog", "flowers", "stone", "birdhouse", "bench", "lantern", "willow", "fence", "scarecrow", "tower", "doghouse" }

-- weight per Hall level (1..6)
Config.FISHERMEN = {
	boy = { name = "Boy with a Stick", speed = 17, patience = 20, interval = 14, steal = 1, bounty = 150, weight = { 1, 1, 0, 0, 0, 0 } },
	angler = { name = "Angler", speed = 15, patience = 30, interval = 10, steal = 1, bounty = 700, weight = { 0, 1, 2, 1, 0, 0 } },
	netter = { name = "Net Fisher", speed = 14, patience = 45, interval = 9, steal = 2, bounty = 4500, weight = { 0, 0, 0, 2, 2, 1 } },
	crew = { name = "Poaching Crew", speed = 13, patience = 70, interval = 8, steal = 3, bounty = 26000, weight = { 0, 0, 0, 0, 1, 2 } },
}
Config.FISHERMAN_ORDER = { "boy", "angler", "netter", "crew" }

Config.POWERS = {
	{ id = "frenzy", name = "Feeding Frenzy", icon = "bolt", dur = 20, cd = 120, desc = "Every tap gives triple food for 20 seconds." },
	{ id = "mist", name = "Morning Mist", icon = "cloud", dur = 30, cd = 150, desc = "Fishermen lose the fish in the haze for 30 seconds." },
	{ id = "rain", name = "Warm Rain", icon = "drop", dur = 30, cd = 180, desc = "All fish eat 60% more for 30 seconds." },
}

Config.GOALS = {
	{ text = "Tap the water 10 times", stat = "taps", target = 10, reward = 15 },
	{ text = "Welcome your first fish", stat = "fish", target = 1, reward = 40 },
	{ text = "Place a lily pad", stat = "lily", target = 1, reward = 100 },
	{ text = "Dig out a new corner of the pond", stat = "expansions", target = 1, reward = 250 },
	{ text = "Have 5 fish", stat = "fish", target = 5, reward = 400 },
	{ text = "Grow the pond into a Little Pond", stat = "hall", target = 2, reward = 800 },
	{ text = "Plant 3 stands of reeds", stat = "reeds", target = 3, reward = 1500 },
	{ text = "Welcome a carp", stat = "carp", target = 1, reward = 2500 },
	{ text = "Chase off a fisherman", stat = "repelled", target = 1, reward = 4000, pearls = 2 },
	{ text = "Set up a fence by the shore", stat = "fence", target = 4, reward = 6000 },
	{ text = "Grow the pond into a Garden Pond", stat = "hall", target = 3, reward = 15000 },
	{ text = "Place a scarecrow", stat = "scarecrow", target = 1, reward = 22000 },
	{ text = "Hear a frog sing", stat = "frog", target = 1, reward = 40000 },
	{ text = "Chase off 5 fishermen", stat = "repelled", target = 5, reward = 80000, pearls = 3 },
	{ text = "Welcome a koi", stat = "koi", target = 1, reward = 160000 },
	{ text = "Grow the pond into a Koi Pond", stat = "hall", target = 4, reward = 300000, pearls = 5 },
}

Config.DAILY = {
	{ kind = "crumbs", mins = 2, label = "2 min of food" },
	{ kind = "pearls", amount = 3, label = "3 pearls" },
	{ kind = "crumbs", mins = 6, label = "6 min of food" },
	{ kind = "boost", mins = 5, label = "x2 food, 5 min" },
	{ kind = "crumbs", mins = 15, label = "15 min of food" },
	{ kind = "pearls", amount = 8, label = "8 pearls" },
	{ kind = "crumbs", mins = 45, pearls = 20, label = "45 min + 20 pearls" },
}

-- Day tint keyframes {phase, r, g, b, overlayAlpha}
Config.TINT = {
	{ 0.00, 255, 190, 140, 0.18 }, { 0.10, 255, 240, 200, 0.05 }, { 0.20, 255, 255, 255, 0.00 }, { 0.55, 255, 255, 255, 0.00 },
	{ 0.68, 255, 170, 110, 0.22 }, { 0.78, 60, 70, 160, 0.42 }, { 0.92, 40, 55, 140, 0.50 }, { 1.00, 255, 190, 140, 0.18 },
}

-- Fill with Roblox audio asset ids (rbxassetid://...). Empty = silent.
Config.SOUNDS = {
	tap = { 9112751731, 9112751536, 9112752910, 9112752818 }, nibble = { 9114176192, 9114175929 },
	buy = 83107417896713, coins = 76833399557686, hall = 106687351672755, dig = 9114083746, place = 9113486067, pickup = 7381723941,
	click = 117150569161447, open = 9126283592, close = 105926263041254, alert = 105215225770932, shoo = 9120718279, catch = 9119293555,
	win = 98646737427339, power = 126520528914704,
	music = 129583994066624, ambience = 9112808120, -- music = Long_Day.mp3 (Purrple Cat; check licence before monetising)
}

Config.TAP_COOLDOWN = 0.05
Config.OFFLINE_CAP = 3 * 3600

-- Pond clubs: pick one, level it up with lifetime food, +2% food per level.
Config.CLUBS = {
	{ id = "lily", name = "Lily Pad Club", blurb = "Calm mornings and quiet water.", icon = "lily",
		perk = "Still Water", perkText = "more food from every tap", perkPct = 0.04,
		friend = { name = "Mossy the Turtle",
			lines = { "Slow and steady wins the pond. Care for a chat?", "I found a very flat stone. Want to see it?", "The water is lovely today. Mind if I float by?" },
			replies = { "Mossy blinks slowly and slides a shiny pebble across to you.", "Mossy hums a sleepy tune and leaves you a snack.", "Mossy nods, pleased, and paddles off at a dignified pace." } } },
	{ id = "koi", name = "Koi Collective", blurb = "For lovers of big, bright fish.", icon = "bigfish",
		perk = "Big Catch", perkText = "more food from your fish", perkPct = 0.04,
		friend = { name = "Old Ginko",
			lines = { "Splendid scales you have here. May I admire them?", "I have swum every pond in the valley. Yours is nice.", "Show me your best fish and I will show you my best bubble." },
			replies = { "Ginko blows a perfect ring of bubbles and drops a gift in the water.", "Ginko flashes his scales and tips you a few crumbs of wisdom.", "Ginko splashes happily and leaves a treat behind." } } },
	{ id = "frog", name = "Froggy Choir", blurb = "Sing at dusk, nap by day.", icon = "clover",
		perk = "Dusk Chorus", perkText = "more food at night", perkPct = 0.06,
		friend = { name = "Bartholomew",
			lines = { "Ribbit! We are short a bass. Would you listen to a verse?", "I am rehearsing my croak. Be honest with me.", "The evening song begins soon. Sit with me?" },
			replies = { "Bartholomew croaks a grand finale and tips his lily-pad hat.", "Bartholomew sings you a little song, then hops away with a bow.", "Bartholomew thanks you for the audience and leaves a gift." } } },
	{ id = "dragon", name = "Dragonfly Drifters", blurb = "Fast friends of the reeds.", icon = "sparkle",
		perk = "Long Flights", perkText = "more food while you are away", perkPct = 0.08,
		friend = { name = "Zip",
			lines = { "Zip zip! I raced a breeze and won. Want to hear?", "I saw the whole valley from up high. Your pond is the shiniest.", "Quick, a secret! Meet me by the reeds." },
			replies = { "Zip loops twice around your head and drops a glittering gift.", "Zip whispers a reed-top secret and buzzes away.", "Zip zooms off in a blur, leaving a little something behind." } } },
}
Config.CLUB_STEPS = { 10000, 1000000, 100000000, 10000000000, 1000000000000 }
Config.CLUB_RANKS = { "Tadpole", "Newcomer", "Regular", "Elder", "Legend", "Pond Spirit" }
-- Switching from one club to another costs food (joining your first club is free).
Config.CLUB_SWITCH_COST = 2000

-- Guilds: player-made groups. You can be in one club AND one guild at the same time.
-- Every member adds food to everyone in the guild. Creating one costs food. Public guilds are listed, private ones need the invite code.
Config.GUILD = { COST = 50000, MAX_MEMBERS = 20, BONUS_PER_MEMBER = 0.01, NAME_MIN = 3, NAME_MAX = 20 }

-- ------------------------------------------------------------------ monetisation
-- GAME PASSES (one-time, for ever). Create each in the Creator Dashboard at the price below, then paste its id (0 = not for sale yet).
--   price = the R$ price you set on the pass.   was = the normal price while it is on sale (shows a sale tag and a strike-through).
--   color: gold = food, purple = automation, teal = away time and world, blue = pearls.
--   cmp: which WITHOUT / WITH IT bars to draw (rate, away, offline, pearls). how: one line used when there is no bar.
Config.PASSES = {
	{ key = "pond2", name = "Great Pond", short = "x2 FOOD", tagline = "YOUR POND EATS TWICE", sub = "All food x2, for ever", price = 199, was = 399, id = 2117952488, icon = "star", color = "gold", cmp = "rate",
		perks = { "All food x2, for ever", "Taps, fish and time away", "Stacks with boosts and charms" } },
	{ key = "auto", name = "Duckling Helpers", short = "AUTO TAP", tagline = "THE DUCKLINGS TAP FOR YOU", sub = "Ducklings tap the water for you", price = 199, id = 2118444452, icon = "bird", color = "purple",
		how = "Without it you tap by hand. With it the ducklings never stop.",
		perks = { "Taps the water every second", "Works while you shop and build", "Keeps your tap bonus going" } },
	{ key = "autobuy", name = "Pond Keeper", short = "AUTO BUY", tagline = "THE KEEPER SHOPS FOR YOU", sub = "Buys bread and fish when you can afford it", price = 249, id = 2116440464, icon = "hammer", color = "purple",
		how = "Buys bread and fish for you, and always leaves you half your food for pond upgrades.",
		perks = { "Buys bread and new fish", "Never spends more than half", "Pond tiers stay your choice" } },
	{ key = "autoclaim", name = "Gift Basket", short = "AUTO CLAIM", tagline = "NEVER MISS A GIFT", sub = "Claims goals and daily gifts for you", price = 99, id = 2118432456, icon = "check", color = "purple",
		how = "Goals and daily gifts are claimed the moment they are ready.",
		perks = { "Claims every goal reward", "Claims your daily gift", "Keeps your streak alive" } },
	{ key = "stores", name = "Deep Cupboard", short = "AWAY 12 H", tagline = "A BIGGER PANTRY", sub = "Away time stretches to 12 hours", price = 149, id = 2116314497, icon = "house", color = "teal", cmp = "away",
		perks = { "Away earnings cap: 3 h to 12 h", "Great for long nights", "Shows in While you were away" } },
	{ key = "offline", name = "Night Owls", short = "AWAY x2", tagline = "THE POND WORKS NIGHTS", sub = "Earn full food while you are away", price = 199, id = 2116884484, icon = "moon", color = "teal", cmp = "offline",
		perks = { "Away food: 50% to 100%", "Stacks with Deep Cupboard", "Wake up to a bigger pile" } },
	{ key = "guard", name = "Heron Guard", short = "AUTO SHOO", tagline = "A HERON KEEPS WATCH", sub = "A heron chases fishermen off", price = 199, id = 2116662481, icon = "shield", color = "teal",
		how = "Fishermen get shooed off automatically, and you still collect the bounty.",
		perks = { "Shoos every fisherman", "Bounties still go to you", "Sleep easy, fish stay put" } },
	{ key = "diver", name = "Pearl Diver", short = "PEARLS x2", tagline = "DIVE FOR DOUBLE", sub = "Goals and daily gifts give 2x pearls", price = 149, id = 2116896501, icon = "gem", color = "blue", cmp = "pearls",
		perks = { "Goal pearls x2", "Daily gift pearls x2", "More pearls for boosts" } },
}
Config.BUNDLE = { key = "bundle", name = "Whole Pond Bundle", price = 999, id = 0, icon = "crown", foodBonus = 0.25 }

-- DEVELOPER PRODUCTS (can be bought again and again). Create each as a Developer Product and paste its id (0 = not for sale yet).
--   kind: pearls (premium currency) | food (instant food) | deal (cheaper food, once a day) | starter (once per pond)
Config.PRODUCTS = {
	{ key = "starter", kind = "starter", name = "Starter Pack", sub = "150 pearls, 2 h of food and x2 food for an hour", price = 99, id = 3742284090, icon = "gift", pearls = 150, hours = 2, boostMins = 60 },
	{ key = "deal", kind = "deal", name = "3 Hours of Food", sub = "Today's deal. One per day.", price = 14, id = 3742284298, icon = "bread", hours = 3, normal = "food3" },
	{ key = "food3", kind = "food", name = "Crate of Crumbs", sub = "3 hours of food, right now.", price = 25, id = 3742284450, icon = "bread", hours = 3 },
	{ key = "food12", kind = "food", name = "Cart of Crumbs", sub = "12 hours of food, right now.", price = 79, id = 3742284626, icon = "bread", hours = 12 },
	{ key = "food48", kind = "food", name = "Wagon of Crumbs", sub = "1 day of food, right now.", price = 129, id = 3742284861, icon = "bread", hours = 24 },
	{ key = "pearls1", kind = "pearls", name = "Handful of Pearls", sub = "A few pearls for a boost.", price = 49, id = 3742285142, icon = "gem", pearls = 60 },
	{ key = "pearls2", kind = "pearls", name = "Pouch of Pearls", sub = "Good for a few boosts.", price = 99, id = 3742285749, icon = "gem", pearls = 150 },
	{ key = "pearls3", kind = "pearls", name = "Bag of Pearls", sub = "Plenty for the week.", price = 249, id = 3742286014, icon = "gem", pearls = 400 },
	{ key = "pearls4", kind = "pearls", name = "Chest of Pearls", sub = "The most popular pack.", price = 499, id = 3742286204, icon = "gem", pearls = 900, best = true },
	{ key = "pearls5", kind = "pearls", name = "Hoard of Pearls", sub = "For the serious pond keeper.", price = 599, id = 3742286400, icon = "gem", pearls = 1200 },
}

-- Pearl shop (pearls are earned from goals and daily gifts).
Config.SHOP = {
	{ id = "food1", name = "Pouch of Crumbs", blurb = "10 minutes of food, right now.", cost = 3, kind = "food", mins = 10, icon = "bread" },
	{ id = "food2", name = "Basket of Crumbs", blurb = "1 hour of food, right now.", cost = 10, kind = "food", mins = 60, icon = "bread" },
	{ id = "food3", name = "Barrel of Crumbs", blurb = "6 hours of food, right now.", cost = 45, kind = "food", mins = 360, icon = "bread" },
	{ id = "boost1", name = "Sunny Spell", blurb = "Double food for 10 minutes.", cost = 6, kind = "boost", mins = 10, icon = "star" },
	{ id = "boost2", name = "Golden Hour", blurb = "Double food for 30 minutes.", cost = 15, kind = "boost", mins = 30, icon = "star" },
}
Config.OFFLINE_RATE = 0.5
Config.DATASTORE = "PondIncrementalV1"

return Config
