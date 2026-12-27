--[[
  Warcrest
  Achievements and titles.

  Achievements are worked out from the guild's shared history (the kill log,
  the death history and the ledger), so every guildmate sees the same ones
  without anything extra being sent. Once earned, an achievement is also
  remembered on your own computer, so it stays even if old history is
  archived or a log is cleared.

  Some achievements come with a title. Members pick one to show (or none);
  the choice is a ledger entry (kind TI) written by the member themselves,
  and a title only shows if its owner has earned it.

  When someone earns an achievement while you're online, the guild hears
  about it (alert type "achievement").
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local REVENGE_WINDOW = 30 * 60
local WANTED_WINDOW = 30 * 86400
local WANTED_KILLS = 3
local NEMESIS_KILLS = 3
local ANNOUNCE_WITHIN = 60 * 60   -- only announce achievements earned in the last hour (a kill can arrive late)
local MAX_LEVEL = 60
local DOUBLE_KILL = 10            -- seconds between two killing blows for a Double Kill
local GRUDGE_KILLS = 5            -- kills of one enemy for Grudge Match
local PERFECT_MIN = 4             -- raid nights a month needs for Perfect Attendance
local WEEK = 7 * 86400
local TRIPLE_KILL = 20            -- seconds for three killing blows
local QUAD_KILL = 30              -- seconds for four

------------------------------------------------------------------------
-- The achievements. goal: how many of stat it takes. stat(s) returns the
-- player's list of times (sorted), or a time / nil for one-off ones.
------------------------------------------------------------------------
local LIST = {
  -- PvP: killing blows
  { id = "kill1", cat = "pvp", name = "First Blood", desc = "Land a killing blow on an enemy player.", stat = "kills", goal = 1 },
  { id = "kills3", cat = "pvp", name = "Taste of Battle", desc = "3 killing blows on enemy players.", stat = "kills", goal = 3 },
  { id = "kill5", cat = "pvp", name = "Blooded", desc = "10 killing blows on enemy players.", stat = "kills", goal = 10 },
  { id = "kill10", cat = "pvp", name = "Skirmisher", desc = "20 killing blows on enemy players.", stat = "kills", goal = 20 },
  { id = "kill25", cat = "pvp", name = "Head Hunter", desc = "40 killing blows on enemy players.", stat = "kills", goal = 40 },
  { id = "kill50", cat = "pvp", name = "Bloodthirsty", desc = "75 killing blows on enemy players.", stat = "kills", goal = 75 },
  { id = "kill100", cat = "pvp", name = "Executioner", desc = "150 killing blows on enemy players.", stat = "kills", goal = 150, title = "the Executioner" },
  { id = "kills250", cat = "pvp", name = "Blood on the Blade", desc = "250 killing blows on enemy players.", stat = "kills", goal = 250 },
  { id = "kills300", cat = "pvp", name = "Scourge of the Roads", desc = "300 killing blows on enemy players.", stat = "kills", goal = 300 },
  { id = "kill250", cat = "pvp", name = "Bloodsworn", desc = "400 killing blows on enemy players.", stat = "kills", goal = 400, title = "the Bloodsworn" },
  { id = "kill500", cat = "pvp", name = "Feared", desc = "750 killing blows on enemy players.", stat = "kills", goal = 750, title = "the Feared" },
  { id = "kill750", cat = "pvp", name = "Warmonger", desc = "1,000 killing blows on enemy players.", stat = "kills", goal = 1000, title = "the Warmonger" },
  { id = "kill1000", cat = "pvp", name = "Thousand Cuts", desc = "1,500 killing blows on enemy players.", stat = "kills", goal = 1500, title = "the Merciless" },
  { id = "kills2000", cat = "pvp", name = "Two Thousand Graves", desc = "2,000 killing blows on enemy players.", stat = "kills", goal = 2000 },
  { id = "kills2500", cat = "pvp", name = "Butcher", desc = "2,500 killing blows on enemy players.", stat = "kills", goal = 2500 },
  { id = "kills3000", cat = "pvp", name = "Reaper", desc = "3,000 killing blows on enemy players.", stat = "kills", goal = 3000 },
  { id = "kills4000", cat = "pvp", name = "Death Incarnate", desc = "4,000 killing blows on enemy players.", stat = "kills", goal = 4000 },
  { id = "kills5000", cat = "pvp", name = "Five Thousand Fallen", desc = "5,000 killing blows on enemy players.", stat = "kills", goal = 5000 },
  { id = "kills7500", cat = "pvp", name = "Harbinger", desc = "7,500 killing blows on enemy players.", stat = "kills", goal = 7500 },
  { id = "kills10000", cat = "pvp", name = "Ten Thousand Blades", desc = "10,000 killing blows on enemy players.", stat = "kills", goal = 10000, title = "the Deathbringer" },
  -- PvP: assists
  { id = "assist1", cat = "pvp", name = "Lending a Hand", desc = "Help a guildmate with a kill.", stat = "assists", goal = 1 },
  { id = "assists5", cat = "pvp", name = "Second Blade", desc = "Help guildmates with 5 kills.", stat = "assists", goal = 5 },
  { id = "assist10", cat = "pvp", name = "Backup", desc = "Help guildmates with 15 kills.", stat = "assists", goal = 15 },
  { id = "assists25", cat = "pvp", name = "Sworn Ally", desc = "Help guildmates with 25 kills.", stat = "assists", goal = 25 },
  { id = "assist25", cat = "pvp", name = "Wingman", desc = "Help guildmates with 40 kills.", stat = "assists", goal = 40 },
  { id = "assist50", cat = "pvp", name = "Brothers in Arms", desc = "Help guildmates with 75 kills.", stat = "assists", goal = 75 },
  { id = "assist100", cat = "pvp", name = "Shield Brother", desc = "Help guildmates with 150 kills.", stat = "assists", goal = 150 },
  { id = "assists250", cat = "pvp", name = "Phalanx", desc = "Help guildmates with 250 kills.", stat = "assists", goal = 250 },
  { id = "assist250", cat = "pvp", name = "War Band", desc = "Help guildmates with 400 kills.", stat = "assists", goal = 400, title = "the Sworn Blade" },
  { id = "assist500", cat = "pvp", name = "Unbreakable Line", desc = "Help guildmates with 750 kills.", stat = "assists", goal = 750, title = "the Shieldwall" },
  { id = "assists1000", cat = "pvp", name = "Thousand Hands", desc = "Help guildmates with 1,000 kills.", stat = "assists", goal = 1000 },
  { id = "assists1500", cat = "pvp", name = "The Wall", desc = "Help guildmates with 1,500 kills.", stat = "assists", goal = 1500 },
  { id = "assists2000", cat = "pvp", name = "Warhost", desc = "Help guildmates with 2,000 kills.", stat = "assists", goal = 2000 },
  { id = "assists3000", cat = "pvp", name = "Iron Bond", desc = "Help guildmates with 3,000 kills.", stat = "assists", goal = 3000 },
  { id = "assists5000", cat = "pvp", name = "One Guild, One Blade", desc = "Help guildmates with 5,000 kills.", stat = "assists", goal = 5000, title = "the Unbreakable" },
  -- PvP: streaks and quick kills
  { id = "streak3", cat = "pvp", name = "Killing Spree", desc = "3 killing blows in a row without dying.", stat = "streak3", goal = 1 },
  { id = "streak5", cat = "pvp", name = "Rampage", desc = "A 5-kill streak.", stat = "streak5", goal = 1 },
  { id = "streak10", cat = "pvp", name = "Dominating", desc = "A 10-kill streak.", stat = "streak10", goal = 1, title = "the Dominator" },
  { id = "streak15", cat = "pvp", name = "Unstoppable", desc = "A 15-kill streak.", stat = "streak15", goal = 1, title = "the Unstoppable" },
  { id = "streak20", cat = "pvp", name = "Godlike", desc = "A 20-kill streak.", stat = "streak20", goal = 1, title = "the Untouchable" },
  { id = "streak25", cat = "pvp", name = "Legendary", desc = "A 25-kill streak.", stat = "streak25", goal = 1, title = "the Deathless" },
  { id = "double", cat = "pvp", name = "Double Kill", desc = "Two killing blows within 10 seconds.", stat = "double", goal = 1 },
  { id = "triple", cat = "pvp", name = "Triple Kill", desc = "Three killing blows within 20 seconds.", stat = "triple", goal = 1 },
  { id = "quad", cat = "pvp", name = "Quad Kill", desc = "Four killing blows within 30 seconds.", stat = "quad", goal = 1, title = "the Whirlwind" },
  { id = "day10", cat = "pvp", name = "Busy Day", desc = "10 killing blows in one day.", stat = "day10", goal = 1 },
  { id = "day20", cat = "pvp", name = "Day of Reckoning", desc = "20 killing blows in one day.", stat = "day20", goal = 1, title = "the Reckoner" },
  -- PvP: when and where
  { id = "night", cat = "pvp", name = "Night Owl", desc = "A killing blow between midnight and 5 in the morning.", stat = "night", goal = 1, title = "Should Be Asleep" },
  { id = "night5", cat = "pvp", name = "Moonlit Hunt", desc = "5 killing blows between midnight and 5 in the morning.", stat = "night", goal = 5 },
  { id = "night10", cat = "pvp", name = "Creature of the Night", desc = "15 killing blows between midnight and 5 in the morning.", stat = "night", goal = 15 },
  { id = "night30", cat = "pvp", name = "Insomniac", desc = "30 killing blows between midnight and 5 in the morning.", stat = "night", goal = 30 },
  { id = "night50", cat = "pvp", name = "Nightstalker", desc = "75 killing blows between midnight and 5 in the morning.", stat = "night", goal = 75, title = "the Nightstalker" },
  { id = "night150", cat = "pvp", name = "Dark Hours", desc = "150 killing blows between midnight and 5 in the morning.", stat = "night", goal = 150 },
  { id = "night250", cat = "pvp", name = "Night's Children", desc = "250 killing blows between midnight and 5 in the morning.", stat = "night", goal = 250 },
  { id = "night500", cat = "pvp", name = "Eternal Night", desc = "500 killing blows between midnight and 5 in the morning.", stat = "night", goal = 500, title = "the Midnight Blade" },
  { id = "morning", cat = "pvp", name = "Early Bird", desc = "A killing blow between 5 and 8 in the morning.", stat = "morning", goal = 1, title = "Up Before the Roosters" },
  { id = "weekend10", cat = "pvp", name = "Saturday Skirmish", desc = "10 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 10 },
  { id = "weekend", cat = "pvp", name = "Weekend Warrior", desc = "40 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 40 },
  { id = "weekend100", cat = "pvp", name = "Weekend Raider", desc = "100 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 100 },
  { id = "weekend250", cat = "pvp", name = "No Days Off", desc = "250 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 250 },
  { id = "weekend500", cat = "pvp", name = "Sunday Slaughter", desc = "500 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 500 },
  { id = "weekend1000", cat = "pvp", name = "Weekend Legend", desc = "1,000 killing blows on Saturdays and Sundays.", stat = "weekend", goal = 1000, title = "Touches No Grass" },
  { id = "zones3", cat = "pvp", name = "Day Tripper", desc = "Killing blows in 3 different zones.", stat = "zones", goal = 3 },
  { id = "zones5", cat = "pvp", name = "Wanderer", desc = "Killing blows in 8 different zones.", stat = "zones", goal = 8 },
  { id = "zones", cat = "pvp", name = "Globetrotter", desc = "Killing blows in 15 different zones.", stat = "zones", goal = 15 },
  { id = "zones20", cat = "pvp", name = "World Warrior", desc = "Killing blows in 25 different zones.", stat = "zones", goal = 25 },
  { id = "zones30", cat = "pvp", name = "No Safe Place", desc = "Killing blows in 35 different zones.", stat = "zones", goal = 35, title = "the Roamer" },
  { id = "zones40", cat = "pvp", name = "Far and Wide", desc = "Killing blows in 40 different zones.", stat = "zones", goal = 40 },
  { id = "zones45", cat = "pvp", name = "Nowhere to Hide", desc = "Killing blows in 45 different zones.", stat = "zones", goal = 45, title = "Seen It All" },
  -- PvP: who
  { id = "victims5", cat = "pvp", name = "Familiar Faces", desc = "Killing blows on 5 different enemy players.", stat = "victims", goal = 5 },
  { id = "victims10", cat = "pvp", name = "Making Enemies", desc = "Killing blows on 15 different enemy players.", stat = "victims", goal = 15 },
  { id = "victims30", cat = "pvp", name = "Hit List", desc = "Killing blows on 30 different enemy players.", stat = "victims", goal = 30 },
  { id = "victims50", cat = "pvp", name = "Infamous", desc = "Killing blows on 75 different enemy players.", stat = "victims", goal = 75 },
  { id = "victims100", cat = "pvp", name = "Most Wanted", desc = "Killing blows on 150 different enemy players.", stat = "victims", goal = 150, title = "the Infamous" },
  { id = "victims250x", cat = "pvp", name = "Notorious", desc = "Killing blows on 250 different enemy players.", stat = "victims", goal = 250 },
  { id = "victims250", cat = "pvp", name = "Dread", desc = "Killing blows on 400 different enemy players.", stat = "victims", goal = 400, title = "the Dreaded" },
  { id = "victims600", cat = "pvp", name = "Wanted Everywhere", desc = "Killing blows on 600 different enemy players.", stat = "victims", goal = 600 },
  { id = "victims1000", cat = "pvp", name = "Thousand Faces", desc = "Killing blows on 1,000 different enemy players.", stat = "victims", goal = 1000 },
  { id = "victims1500", cat = "pvp", name = "Terror of Azeroth", desc = "Killing blows on 1,500 different enemy players.", stat = "victims", goal = 1500 },
  { id = "victims2500", cat = "pvp", name = "Every Name Known", desc = "Killing blows on 2,500 different enemy players.", stat = "victims", goal = 2500, title = "the Scourge" },
  { id = "skull1", cat = "pvp", name = "Giant Slayer", desc = "A killing blow on an enemy whose level shows as ??.", stat = "skull", goal = 1 },
  { id = "skull5", cat = "pvp", name = "Punching Up", desc = "5 killing blows on enemies whose level shows as ??.", stat = "skull", goal = 5 },
  { id = "skull10", cat = "pvp", name = "Kingslayer", desc = "15 killing blows on enemies whose level shows as ??.", stat = "skull", goal = 15, title = "the Kingslayer" },
  { id = "skull25", cat = "pvp", name = "David and Goliath", desc = "25 killing blows on enemies whose level shows as ??.", stat = "skull", goal = 25 },
  { id = "skull50", cat = "pvp", name = "Topple the Mighty", desc = "50 killing blows on enemies whose level shows as ??.", stat = "skull", goal = 50 },
  { id = "skull100", cat = "pvp", name = "Fear No Level", desc = "100 killing blows on enemies whose level shows as ??.", stat = "skull", goal = 100, title = "the Giant-Slayer" },
  { id = "rivals1", cat = "pvp", name = "Rivalry Begins", desc = "A killing blow on a player of a rival guild.", stat = "rivalKills", goal = 1 },
  { id = "rivals5", cat = "pvp", name = "Score to Settle", desc = "5 killing blows on players of rival guilds.", stat = "rivalKills", goal = 5 },
  { id = "rival10", cat = "pvp", name = "Bad Blood", desc = "15 killing blows on players of rival guilds.", stat = "rivalKills", goal = 15 },
  { id = "rivals30", cat = "pvp", name = "Bitter Rivals", desc = "30 killing blows on players of rival guilds.", stat = "rivalKills", goal = 30 },
  { id = "rival50", cat = "pvp", name = "Blood Feud", desc = "75 killing blows on players of rival guilds.", stat = "rivalKills", goal = 75, title = "the Feudbringer" },
  { id = "rivals150", cat = "pvp", name = "Feud of the Ages", desc = "150 killing blows on players of rival guilds.", stat = "rivalKills", goal = 150 },
  { id = "rivals300", cat = "pvp", name = "No Quarter", desc = "300 killing blows on players of rival guilds.", stat = "rivalKills", goal = 300 },
  { id = "rivals500", cat = "pvp", name = "Rival Crusher", desc = "500 killing blows on players of rival guilds.", stat = "rivalKills", goal = 500, title = "the Rivalbane" },
  { id = "guilds3", cat = "pvp", name = "Making Rounds", desc = "Killing blows on players of 3 different enemy guilds.", stat = "guilds", goal = 3 },
  { id = "guilds5", cat = "pvp", name = "Equal Opportunity", desc = "Killing blows on players of 8 different enemy guilds.", stat = "guilds", goal = 8 },
  { id = "guilds15x", cat = "pvp", name = "Many Banners", desc = "Killing blows on players of 15 different enemy guilds.", stat = "guilds", goal = 15 },
  { id = "guilds15", cat = "pvp", name = "Guild Breaker", desc = "Killing blows on players of 25 different enemy guilds.", stat = "guilds", goal = 25 },
  { id = "guilds40", cat = "pvp", name = "Banner Collector", desc = "Killing blows on players of 40 different enemy guilds.", stat = "guilds", goal = 40 },
  { id = "guilds60", cat = "pvp", name = "Enemy of Many", desc = "Killing blows on players of 60 different enemy guilds.", stat = "guilds", goal = 60 },
  { id = "guilds100", cat = "pvp", name = "Every Banner Falls", desc = "Killing blows on players of 100 different enemy guilds.", stat = "guilds", goal = 100, title = "the Bannerbreaker" },
  -- Hunts: revenge, bounties, grudges and the monthly crown
  { id = "revenge1", cat = "hunt", name = "Payback", desc = "Kill an enemy who killed a guildmate in the last 30 minutes.", stat = "revenge", goal = 1 },
  { id = "revenge3", cat = "hunt", name = "Vengeful", desc = "5 revenge kills.", stat = "revenge", goal = 5 },
  { id = "revenge10", cat = "hunt", name = "Avenger", desc = "15 revenge kills.", stat = "revenge", goal = 15, title = "the Avenger" },
  { id = "revenge25x", cat = "hunt", name = "Eye for an Eye", desc = "25 revenge kills.", stat = "revenge", goal = 25 },
  { id = "revenge25", cat = "hunt", name = "Retribution", desc = "40 revenge kills.", stat = "revenge", goal = 40 },
  { id = "revenge50", cat = "hunt", name = "Wrath of the Guild", desc = "75 revenge kills.", stat = "revenge", goal = 75, title = "the Wrathful" },
  { id = "revenge100", cat = "hunt", name = "Settling Scores", desc = "100 revenge kills.", stat = "revenge", goal = 100 },
  { id = "revenge150", cat = "hunt", name = "Vengeance Is Ours", desc = "150 revenge kills.", stat = "revenge", goal = 150 },
  { id = "revenge250", cat = "hunt", name = "Hand of Justice", desc = "250 revenge kills.", stat = "revenge", goal = 250 },
  { id = "revenge500", cat = "hunt", name = "Nothing Forgotten", desc = "500 revenge kills.", stat = "revenge", goal = 500, title = "the Retributor" },
  { id = "vendetta", cat = "hunt", name = "Personal Vendetta", desc = "Kill an enemy within 30 minutes of them killing you.", stat = "vendetta", goal = 1, title = "Holds a Grudge" },
  { id = "avenged3", cat = "hunt", name = "Got Your Back", desc = "Avenge 3 different guildmates.", stat = "avenged", goal = 3 },
  { id = "avenge5", cat = "hunt", name = "Guardian", desc = "Avenge 8 different guildmates.", stat = "avenged", goal = 8 },
  { id = "avenged15", cat = "hunt", name = "Watchful Eye", desc = "Avenge 15 different guildmates.", stat = "avenged", goal = 15 },
  { id = "avenge20", cat = "hunt", name = "Protector of the Guild", desc = "Avenge 30 different guildmates.", stat = "avenged", goal = 30, title = "the Guardian" },
  { id = "avenged50", cat = "hunt", name = "Shield of the Guild", desc = "Avenge 50 different guildmates.", stat = "avenged", goal = 50 },
  { id = "avenged75", cat = "hunt", name = "No One Left Behind", desc = "Avenge 75 different guildmates.", stat = "avenged", goal = 75, title = "the Shield of the Fallen" },
  { id = "bounty", cat = "hunt", name = "Bounty Hunter", desc = "Kill an enemy who killed guild members 3 times in 30 days.", stat = "bounty", goal = 1, title = "the Bounty Hunter" },
  { id = "bounty3", cat = "hunt", name = "On the Trail", desc = "3 kills of wanted enemies.", stat = "bounty", goal = 3 },
  { id = "bounty5", cat = "hunt", name = "Manhunter", desc = "8 kills of wanted enemies.", stat = "bounty", goal = 8, title = "the Tracker" },
  { id = "bounty10", cat = "hunt", name = "Tracker", desc = "15 kills of wanted enemies.", stat = "bounty", goal = 15 },
  { id = "bounty25x", cat = "hunt", name = "Hunter's Mark", desc = "25 kills of wanted enemies.", stat = "bounty", goal = 25 },
  { id = "bounty25", cat = "hunt", name = "Apex Predator", desc = "40 kills of wanted enemies.", stat = "bounty", goal = 40, title = "the Apex Predator" },
  { id = "bounty60", cat = "hunt", name = "Nowhere to Run", desc = "60 kills of wanted enemies.", stat = "bounty", goal = 60 },
  { id = "bounty100", cat = "hunt", name = "Wanted: Dead", desc = "100 kills of wanted enemies.", stat = "bounty", goal = 100, title = "the Warden" },
  { id = "claim1", cat = "hunt", name = "Collector", desc = "Claim a bounty an officer placed.", stat = "claims", goal = 1, title = "the Collector" },
  { id = "claim3", cat = "hunt", name = "Paid in Full", desc = "Claim 5 bounties.", stat = "claims", goal = 5 },
  { id = "claim10", cat = "hunt", name = "Mercenary", desc = "Claim 15 bounties.", stat = "claims", goal = 15, title = "the Mercenary" },
  { id = "claims25", cat = "hunt", name = "Cash on Delivery", desc = "Claim 25 bounties.", stat = "claims", goal = 25 },
  { id = "claims40", cat = "hunt", name = "Professional", desc = "Claim 40 bounties.", stat = "claims", goal = 40 },
  { id = "claims60", cat = "hunt", name = "Bounty Baron", desc = "Claim 60 bounties.", stat = "claims", goal = 60, title = "the Bounty Baron" },
  { id = "nemesis", cat = "hunt", name = "Nemesis Slayer", desc = "Kill an enemy who has killed you 3 times.", stat = "nemesis", goal = 1, title = "the Nemesis Bane" },
  { id = "nemesis3", cat = "hunt", name = "Turning the Tables", desc = "Kill enemies who had killed you 3 times, 5 times over.", stat = "nemesis", goal = 5 },
  { id = "nemesis10", cat = "hunt", name = "Tables Turned", desc = "Kill enemies who had killed you 3 times, 10 times over.", stat = "nemesis", goal = 10 },
  { id = "nemesis25", cat = "hunt", name = "Nemesis Hunter", desc = "Kill enemies who had killed you 3 times, 25 times over.", stat = "nemesis", goal = 25 },
  { id = "nemesis50", cat = "hunt", name = "No More Nemeses", desc = "Kill enemies who had killed you 3 times, 50 times over.", stat = "nemesis", goal = 50 },
  { id = "grudge", cat = "hunt", name = "Grudge Match", desc = "Kill the same enemy player 5 times.", stat = "grudge", goal = 1, title = "the Relentless" },
  { id = "grudge10", cat = "hunt", name = "Obsessed", desc = "Kill the same enemy player 10 times.", stat = "grudge10", goal = 1, title = "Can't Let It Go" },
  { id = "champion", cat = "hunt", name = "Champion", desc = "Finish a month top of Top Head Hunters.", stat = "champion", goal = 1, title = "the Crowned" },
  { id = "champion2", cat = "hunt", name = "Back to Back", desc = "Finish 2 months top of Top Head Hunters.", stat = "champion", goal = 2 },
  { id = "champion3", cat = "hunt", name = "Dynasty", desc = "Finish 4 months top of Top Head Hunters.", stat = "champion", goal = 4, title = "the Undisputed" },
  { id = "champion6", cat = "hunt", name = "Reign", desc = "Finish 8 months top of Top Head Hunters.", stat = "champion", goal = 8, title = "the Sovereign" },
  { id = "champion12", cat = "hunt", name = "Eternal", desc = "Finish 15 months top of Top Head Hunters.", stat = "champion", goal = 15, title = "the Eternal" },
  { id = "champion24", cat = "hunt", name = "Age of Champions", desc = "Finish 24 months top of Top Head Hunters.", stat = "champion", goal = 24, title = "the Ageless" },
  -- Hunts: the other side of it
  { id = "death1", cat = "hunt", name = "Welcome to the War", desc = "Die to an enemy player.", stat = "pvpDeaths", goal = 1 },
  { id = "deaths10", cat = "hunt", name = "Getting Back Up", desc = "Die to enemy players 10 times.", stat = "pvpDeaths", goal = 10 },
  { id = "deaths25", cat = "hunt", name = "Thick Skin", desc = "Die to enemy players 25 times.", stat = "pvpDeaths", goal = 25 },
  { id = "death50", cat = "hunt", name = "Battle Scarred", desc = "Die to enemy players 75 times.", stat = "pvpDeaths", goal = 75 },
  { id = "death100", cat = "hunt", name = "Punching Bag", desc = "Die to enemy players 150 times.", stat = "pvpDeaths", goal = 150, title = "the Undaunted" },
  { id = "deaths250", cat = "hunt", name = "Frequent Flyer", desc = "Die to enemy players 250 times.", stat = "pvpDeaths", goal = 250, title = "Spirit Healer's Regular" },
  { id = "deaths500", cat = "hunt", name = "Spirit Healer's Pal", desc = "Die to enemy players 500 times.", stat = "pvpDeaths", goal = 500, title = "Knows the Corpse Run by Heart" },
  { id = "deaths1000", cat = "hunt", name = "Never Stays Down", desc = "Die to enemy players 1,000 times.", stat = "pvpDeaths", goal = 1000, title = "the Undying" },
  { id = "hunted", cat = "hunt", name = "Marked", desc = "Be killed by the same enemy player 5 times.", stat = "hunted", goal = 1, title = "the Chew Toy" },
  { id = "fall", cat = "hunt", name = "Gravity Wins", desc = "Die from falling.", stat = "falls", goal = 1, title = "the Aerodynamic" },
  { id = "drown", cat = "hunt", name = "Sleeps with the Fishes", desc = "Drown.", stat = "drowns", goal = 1, title = "Forgot to Breathe" },
  { id = "fatigue", cat = "hunt", name = "Too Far Out", desc = "Die of fatigue in deep water.", stat = "fatigue", goal = 1, title = "the Lost at Sea" },
  -- Raids: attendance
  { id = "raid1", cat = "raid", name = "Raider", desc = "Attend a raid night.", stat = "raids", goal = 1 },
  { id = "raids5", cat = "raid", name = "Raid Ready", desc = "Attend 5 raid nights.", stat = "raids", goal = 5 },
  { id = "raid10", cat = "raid", name = "Veteran Raider", desc = "Attend 15 raid nights.", stat = "raids", goal = 15 },
  { id = "raids25", cat = "raid", name = "Familiar Halls", desc = "Attend 25 raid nights.", stat = "raids", goal = 25 },
  { id = "raid25", cat = "raid", name = "Iron Raider", desc = "Attend 40 raid nights.", stat = "raids", goal = 40, title = "the Iron Raider" },
  { id = "raid50", cat = "raid", name = "Stalwart", desc = "Attend 75 raid nights.", stat = "raids", goal = 75, title = "the Stalwart" },
  { id = "raid75", cat = "raid", name = "Raid Machine", desc = "Attend 100 raid nights.", stat = "raids", goal = 100 },
  { id = "raid100", cat = "raid", name = "Centurion", desc = "Attend 150 raid nights.", stat = "raids", goal = 150, title = "the Veteran" },
  { id = "raids200", cat = "raid", name = "Raid Devotee", desc = "Attend 200 raid nights.", stat = "raids", goal = 200 },
  { id = "raids250", cat = "raid", name = "Lifer", desc = "Attend 250 raid nights.", stat = "raids", goal = 250 },
  { id = "raids300", cat = "raid", name = "Old Guard", desc = "Attend 300 raid nights.", stat = "raids", goal = 300 },
  { id = "raids400", cat = "raid", name = "Raid Eternal", desc = "Attend 400 raid nights.", stat = "raids", goal = 400 },
  { id = "raids500", cat = "raid", name = "Five Hundred Nights", desc = "Attend 500 raid nights.", stat = "raids", goal = 500, title = "the Unwavering" },
  { id = "perfect", cat = "raid", name = "Perfect Attendance", desc = "Attend every raid night in a month (at least 4).", stat = "perfect", goal = 1, title = "the Ever-Present" },
  { id = "perfect2", cat = "raid", name = "Twice as Nice", desc = "Perfect attendance for 2 months.", stat = "perfect", goal = 2 },
  { id = "perfect3", cat = "raid", name = "Reliable", desc = "Perfect attendance for 4 months.", stat = "perfect", goal = 4 },
  { id = "perfect6", cat = "raid", name = "Rock Solid", desc = "Perfect attendance for 8 months.", stat = "perfect", goal = 8, title = "the Unfailing" },
  { id = "perfect12", cat = "raid", name = "A Year Without Fail", desc = "Perfect attendance for 12 months.", stat = "perfect", goal = 12 },
  { id = "perfect18", cat = "raid", name = "Clockwork", desc = "Perfect attendance for 18 months.", stat = "perfect", goal = 18 },
  { id = "perfect24", cat = "raid", name = "Two Perfect Years", desc = "Perfect attendance for 24 months.", stat = "perfect", goal = 24, title = "the Unmissable" },
  { id = "signups1", cat = "raid", name = "Count Me In", desc = "Accept a raid sign-up.", stat = "signups", goal = 1, title = "Says Yes to Everything" },
  { id = "signups5", cat = "raid", name = "Signed and Sealed", desc = "Accept 5 raid sign-ups.", stat = "signups", goal = 5 },
  { id = "signup10", cat = "raid", name = "Ready and Willing", desc = "Accept 15 raid sign-ups.", stat = "signups", goal = 15 },
  { id = "signup25", cat = "raid", name = "Always There", desc = "Accept 40 raid sign-ups.", stat = "signups", goal = 40 },
  { id = "signup50", cat = "raid", name = "Raid Regular", desc = "Accept 75 raid sign-ups.", stat = "signups", goal = 75 },
  { id = "signups100", cat = "raid", name = "Always Signed Up", desc = "Accept 100 raid sign-ups.", stat = "signups", goal = 100 },
  { id = "signups150", cat = "raid", name = "First on the List", desc = "Accept 150 raid sign-ups.", stat = "signups", goal = 150 },
  { id = "signups250", cat = "raid", name = "Never Says No", desc = "Accept 250 raid sign-ups.", stat = "signups", goal = 250, title = "the Dependable" },
  { id = "standby1", cat = "raid", name = "On the Bench", desc = "Be on standby for a raid night.", stat = "standby", goal = 1, title = "Warms the Bench" },
  { id = "standby3", cat = "raid", name = "Warm Bench", desc = "Be on standby for 3 raid nights.", stat = "standby", goal = 3 },
  { id = "standby5", cat = "raid", name = "Team Player", desc = "Be on standby for 8 raid nights.", stat = "standby", goal = 8, title = "the Selfless" },
  { id = "standby15", cat = "raid", name = "Patient One", desc = "Be on standby for 15 raid nights.", stat = "standby", goal = 15 },
  { id = "standby25", cat = "raid", name = "Always Ready", desc = "Be on standby for 25 raid nights.", stat = "standby", goal = 25 },
  { id = "standby50", cat = "raid", name = "Unsung Hero", desc = "Be on standby for 50 raid nights.", stat = "standby", goal = 50, title = "the Patient" },
  { id = "lead1", cat = "raid", name = "Raid Leader", desc = "Start a raid night.", stat = "raidsLed", goal = 1 },
  { id = "led5", cat = "raid", name = "Calling the Shots", desc = "Start 5 raid nights.", stat = "raidsLed", goal = 5 },
  { id = "lead10", cat = "raid", name = "Commander", desc = "Start 15 raid nights.", stat = "raidsLed", goal = 15, title = "the Shotcaller" },
  { id = "led30", cat = "raid", name = "Raid Captain", desc = "Start 30 raid nights.", stat = "raidsLed", goal = 30 },
  { id = "led50", cat = "raid", name = "Warchief of Raids", desc = "Start 50 raid nights.", stat = "raidsLed", goal = 50 },
  { id = "led100", cat = "raid", name = "Hundred Pulls", desc = "Start 100 raid nights.", stat = "raidsLed", goal = 100 },
  { id = "led200", cat = "raid", name = "The General", desc = "Start 200 raid nights.", stat = "raidsLed", goal = 200, title = "the General" },
  -- Raids: bosses
  { id = "boss1", cat = "raid", name = "Boss Down", desc = "Be there when the guild kills a raid boss.", stat = "bosses", goal = 1 },
  { id = "bosses5", cat = "raid", name = "Boss Basher", desc = "Be there for 5 guild boss kills.", stat = "bosses", goal = 5 },
  { id = "boss10", cat = "raid", name = "Boss Hunter", desc = "Be there for 15 guild boss kills.", stat = "bosses", goal = 15 },
  { id = "bosses25", cat = "raid", name = "Big Game", desc = "Be there for 25 guild boss kills.", stat = "bosses", goal = 25 },
  { id = "boss25", cat = "raid", name = "Boss Slayer", desc = "Be there for 40 guild boss kills.", stat = "bosses", goal = 40, title = "the Usurper" },
  { id = "boss50", cat = "raid", name = "Bane of Bosses", desc = "Be there for 75 guild boss kills.", stat = "bosses", goal = 75 },
  { id = "bosses100", cat = "raid", name = "Hundred Bosses", desc = "Be there for 100 guild boss kills.", stat = "bosses", goal = 100 },
  { id = "boss100", cat = "raid", name = "Raidbreaker", desc = "Be there for 150 guild boss kills.", stat = "bosses", goal = 150, title = "the Raidbreaker" },
  { id = "bosses250", cat = "raid", name = "Tyrant Toppler", desc = "Be there for 250 guild boss kills.", stat = "bosses", goal = 250 },
  { id = "boss250", cat = "raid", name = "Godslayer", desc = "Be there for 400 guild boss kills.", stat = "bosses", goal = 400, title = "the Godslayer" },
  { id = "bosses600", cat = "raid", name = "Legend of the Raid", desc = "Be there for 600 guild boss kills.", stat = "bosses", goal = 600 },
  { id = "bosses800", cat = "raid", name = "Bosses Beware", desc = "Be there for 800 guild boss kills.", stat = "bosses", goal = 800 },
  { id = "bosses1000", cat = "raid", name = "Thousand Bosses", desc = "Be there for 1,000 guild boss kills.", stat = "bosses", goal = 1000 },
  { id = "bosses1500", cat = "raid", name = "Raid Immortal", desc = "Be there for 1,500 guild boss kills.", stat = "bosses", goal = 1500, title = "the Titan" },
  { id = "bigNight", cat = "raid", name = "Big Night", desc = "Be there for 5 boss kills in one day.", stat = "bigNight", goal = 1 },
  { id = "bigNight10", cat = "raid", name = "Clean Sweep", desc = "Be there for 10 boss kills in one day.", stat = "bigNight10", goal = 1, title = "the Sweeper" },
  { id = "pioneer", cat = "raid", name = "Pioneer", desc = "Be there for the guild's first kill of a boss.", stat = "bossFirsts", goal = 1, title = "the Pioneer" },
  { id = "firsts3", cat = "raid", name = "Breaking Ground", desc = "Be there for the guild's first kill of 3 bosses.", stat = "bossFirsts", goal = 3 },
  { id = "pioneer5", cat = "raid", name = "Trailblazer", desc = "Be there for the guild's first kill of 8 bosses.", stat = "bossFirsts", goal = 8, title = "the Trailblazer" },
  { id = "pioneer10", cat = "raid", name = "Pathfinder", desc = "Be there for the guild's first kill of 15 bosses.", stat = "bossFirsts", goal = 15 },
  { id = "firsts20", cat = "raid", name = "Path Maker", desc = "Be there for the guild's first kill of 20 bosses.", stat = "bossFirsts", goal = 20 },
  { id = "pioneer20", cat = "raid", name = "Vanguard", desc = "Be there for the guild's first kill of 30 bosses.", stat = "bossFirsts", goal = 30, title = "the Vanguard" },
  { id = "firsts40", cat = "raid", name = "Frontier", desc = "Be there for the guild's first kill of 40 bosses.", stat = "bossFirsts", goal = 40 },
  { id = "firsts50", cat = "raid", name = "First Everywhere", desc = "Be there for the guild's first kill of 50 bosses.", stat = "bossFirsts", goal = 50, title = "the First In" },
  { id = "clear", cat = "raid", name = "Full Clear", desc = "Kill every boss of a raid within one week.", stat = "fullClear", goal = 1, title = "the Unyielding" },
  { id = "clears2", cat = "raid", name = "Double Clear", desc = "Full clears of 2 different raids.", stat = "fullClear", goal = 2 },
  { id = "clear3", cat = "raid", name = "Raid Conqueror", desc = "Full clears of 4 different raids.", stat = "fullClear", goal = 4 },
  { id = "clear5", cat = "raid", name = "World Conqueror", desc = "Full clears of 6 different raids.", stat = "fullClear", goal = 6, title = "the Worldbreaker" },
  { id = "clears8", cat = "raid", name = "Master of Every Raid", desc = "Full clears of 8 different raids.", stat = "fullClear", goal = 8, title = "the Raidmaster" },
  -- Loot
  { id = "loot1", cat = "loot", name = "Lucky", desc = "Win an item at a loot auction or roll.", stat = "loot", goal = 1 },
  { id = "loot5", cat = "loot", name = "Shiny Things", desc = "Win 5 items.", stat = "loot", goal = 5 },
  { id = "loot10", cat = "loot", name = "Geared Up", desc = "Win 15 items.", stat = "loot", goal = 15 },
  { id = "loot25x", cat = "loot", name = "Kitted Out", desc = "Win 25 items.", stat = "loot", goal = 25 },
  { id = "loot25", cat = "loot", name = "Well Equipped", desc = "Win 40 items.", stat = "loot", goal = 40 },
  { id = "loot50", cat = "loot", name = "Treasure Hunter", desc = "Win 75 items.", stat = "loot", goal = 75 },
  { id = "loot100x", cat = "loot", name = "Loot Magnet", desc = "Win 100 items.", stat = "loot", goal = 100 },
  { id = "loot100", cat = "loot", name = "Hoarder", desc = "Win 150 items.", stat = "loot", goal = 150, title = "the Hoarder" },
  { id = "loot200", cat = "loot", name = "Overflowing Bags", desc = "Win 200 items.", stat = "loot", goal = 200 },
  { id = "loot250", cat = "loot", name = "Dragon's Hoard", desc = "Win 250 items.", stat = "loot", goal = 250 },
  { id = "loot300", cat = "loot", name = "Treasure Room", desc = "Win 300 items.", stat = "loot", goal = 300 },
  { id = "loot400", cat = "loot", name = "Vault of Wonders", desc = "Win 400 items.", stat = "loot", goal = 400 },
  { id = "loot500", cat = "loot", name = "All That Glitters", desc = "Win 500 items.", stat = "loot", goal = 500, title = "the Gilded" },
  { id = "lootNight", cat = "loot", name = "Jackpot", desc = "Win 5 items in one day of raiding.", stat = "lootNight", goal = 1, title = "the Jackpot" },
  { id = "roll", cat = "loot", name = "Lucky Roll", desc = "Win an item in a free roll.", stat = "rolls", goal = 1, title = "Rolled Better Than You" },
  { id = "rolls3", cat = "loot", name = "Rolling Along", desc = "Win 3 items in free rolls.", stat = "rolls", goal = 3 },
  { id = "roll5", cat = "loot", name = "Dice Roller", desc = "Win 8 items in free rolls.", stat = "rolls", goal = 8 },
  { id = "roll10", cat = "loot", name = "Lady Luck", desc = "Win 15 items in free rolls.", stat = "rolls", goal = 15, title = "the Lucky" },
  { id = "rolls25", cat = "loot", name = "Hot Hand", desc = "Win 25 items in free rolls.", stat = "rolls", goal = 25 },
  { id = "rolls40", cat = "loot", name = "Loaded Dice", desc = "Win 40 items in free rolls.", stat = "rolls", goal = 40 },
  { id = "rolls60", cat = "loot", name = "Natural Hundred", desc = "Win 60 items in free rolls.", stat = "rolls", goal = 60 },
  { id = "rolls100", cat = "loot", name = "Fortune Favors", desc = "Win 100 items in free rolls.", stat = "rolls", goal = 100, title = "Fortune's Favorite" },
  { id = "council1", cat = "loot", name = "Council's Choice", desc = "Win an item from the loot council.", stat = "council", goal = 1 },
  { id = "council5", cat = "loot", name = "Council Approved", desc = "Win 5 items from the loot council.", stat = "council", goal = 5 },
  { id = "council10", cat = "loot", name = "Council Favorite", desc = "Win 15 items from the loot council.", stat = "council", goal = 15 },
  { id = "council25", cat = "loot", name = "Council Darling", desc = "Win 25 items from the loot council.", stat = "council", goal = 25 },
  { id = "council50", cat = "loot", name = "Seat at the Table", desc = "Win 50 items from the loot council.", stat = "council", goal = 50 },
  { id = "spender", cat = "loot", name = "Big Spender", desc = "Spend 100 DKP or more on one item.", stat = "bigBuy", goal = 1, title = "the Big Spender" },
  { id = "spend200", cat = "loot", name = "High Roller", desc = "Spend 200 DKP or more on one item.", stat = "bigBuy200", goal = 1, title = "the High Roller" },
  { id = "spend500", cat = "loot", name = "All In", desc = "Spend 500 DKP or more on one item.", stat = "bigBuy500", goal = 1, title = "the Extravagant" },
  { id = "spent1000", cat = "loot", name = "Investor", desc = "Spend 1,000 DKP on items in all.", stat = "spent1000", goal = 1, title = "Broke Again" },
  { id = "dkp500", cat = "loot", name = "Saver", desc = "Have 500 DKP.", stat = "dkp500", goal = 1 },
  { id = "dkp1000", cat = "loot", name = "Bank of the Guild", desc = "Have 1,000 DKP.", stat = "dkp1000", goal = 1, title = "the Wealthy" },
  { id = "wish", cat = "loot", name = "Wish Granted", desc = "Win an item that was on your wishlist.", stat = "wish", goal = 1 },
  { id = "wish3", cat = "loot", name = "Wishful Thinking", desc = "Win 3 items that were on your wishlist.", stat = "wish", goal = 3 },
  { id = "wish5", cat = "loot", name = "Fortunate", desc = "Win 8 items that were on your wishlist.", stat = "wish", goal = 8, title = "the Blessed" },
  { id = "wish10", cat = "loot", name = "Dreams Come True", desc = "Win 15 items that were on your wishlist.", stat = "wish", goal = 15 },
  { id = "wish25", cat = "loot", name = "Wish Upon a Star", desc = "Win 25 items that were on your wishlist.", stat = "wish", goal = 25 },
  { id = "wish40", cat = "loot", name = "Everything I Wanted", desc = "Win 40 items that were on your wishlist.", stat = "wish", goal = 40, title = "Wish Granted" },
  -- Social: events, profiles, crafting and the guild
  { id = "help10", cat = "social", name = "Help Arrived", desc = "Answer 10 calls for help and get there.", stat = "helpAnswered", goal = 10 },
  { id = "helpweek", cat = "social", name = "Peacekeeper", desc = "Answer 5 calls for help in one week.", stat = "helpWeek", goal = 1, title = "the Peacekeeper" },
  { id = "thanked10", cat = "social", name = "Thanked", desc = "Be thanked by guildmates 10 times.", stat = "thanked", goal = 10, title = "Everyone's Favorite" },
  { id = "mentor1", cat = "social", name = "Welcome Wagon", desc = "Be a new member's buddy for their first two weeks.", stat = "mentored", goal = 1 },
  { id = "mentor3", cat = "social", name = "Mentor", desc = "Be the buddy of 3 new members.", stat = "mentored", goal = 3, title = "the Mentor" },
  { id = "mentor8", cat = "social", name = "Guild Elder", desc = "Be the buddy of 8 new members.", stat = "mentored", goal = 8, title = "the Elder" },
  { id = "bgwin1", cat = "pvp", name = "Victory!", desc = "Win a battleground.", stat = "bgWins", goal = 1 },
  { id = "bgwin10", cat = "pvp", name = "Flag Runner", desc = "Win 10 battlegrounds.", stat = "bgWins", goal = 10 },
  { id = "bgwin50", cat = "pvp", name = "Battle-Hardened", desc = "Win 50 battlegrounds.", stat = "bgWins", goal = 50, title = "the Battle-Hardened" },
  { id = "event1", cat = "social", name = "Joining In", desc = "Attend a guild event.", stat = "events", goal = 1 },
  { id = "events5", cat = "social", name = "Showing Up", desc = "Attend 5 guild events.", stat = "events", goal = 5 },
  { id = "event10", cat = "social", name = "Regular", desc = "Attend 15 guild events.", stat = "events", goal = 15 },
  { id = "events25", cat = "social", name = "Familiar Face", desc = "Attend 25 guild events.", stat = "events", goal = 25 },
  { id = "event25", cat = "social", name = "Life of the Party", desc = "Attend 40 guild events.", stat = "events", goal = 40, title = "the Life of the Party" },
  { id = "event50", cat = "social", name = "Pillar of the Guild", desc = "Attend 75 guild events.", stat = "events", goal = 75, title = "the Pillar" },
  { id = "events100", cat = "social", name = "Heart of the Guild", desc = "Attend 100 guild events.", stat = "events", goal = 100 },
  { id = "events150", cat = "social", name = "Never Misses One", desc = "Attend 150 guild events.", stat = "events", goal = 150 },
  { id = "events200", cat = "social", name = "Social Butterfly", desc = "Attend 200 guild events.", stat = "events", goal = 200 },
  { id = "events300", cat = "social", name = "Guild Fixture", desc = "Attend 300 guild events.", stat = "events", goal = 300, title = "the Heart of the Guild" },
  { id = "eventKinds", cat = "social", name = "Jack of All Trades", desc = "Attend 5 different kinds of guild event.", stat = "eventKinds", goal = 5 },
  { id = "plan1", cat = "social", name = "Organizer", desc = "Plan a guild event.", stat = "planned", goal = 1 },
  { id = "planned5", cat = "social", name = "Party Planner", desc = "Plan 5 guild events.", stat = "planned", goal = 5 },
  { id = "plan10", cat = "social", name = "Event Master", desc = "Plan 15 guild events.", stat = "planned", goal = 15, title = "the Host" },
  { id = "planned25", cat = "social", name = "Master of Ceremonies", desc = "Plan 25 guild events.", stat = "planned", goal = 25 },
  { id = "planned50", cat = "social", name = "Calendar Keeper", desc = "Plan 50 guild events.", stat = "planned", goal = 50 },
  { id = "planned100", cat = "social", name = "Hundred Gatherings", desc = "Plan 100 guild events.", stat = "planned", goal = 100, title = "the Banquet Lord" },
  { id = "profile", cat = "social", name = "Open Book", desc = "Share your profile.", stat = "profile", goal = 1 },
  { id = "titled", cat = "social", name = "Show Off", desc = "Show a title by your name.", stat = "titled", goal = 1 },
  { id = "alt1", cat = "social", name = "Second Character", desc = "Link an alt to your main.", stat = "alt1", goal = 1 },
  { id = "alts", cat = "social", name = "Altoholic", desc = "Link 3 alts to your main.", stat = "alts", goal = 1, title = "the Altoholic" },
  { id = "level10", cat = "social", name = "Getting Started", desc = "Reach level 10.", stat = "level10", goal = 1 },
  { id = "level20", cat = "social", name = "Adventurer", desc = "Reach level 20.", stat = "level20", goal = 1 },
  { id = "level30", cat = "social", name = "Seasoned", desc = "Reach level 30.", stat = "level30", goal = 1 },
  { id = "level40", cat = "social", name = "Mounted Up", desc = "Reach level 40.", stat = "level40", goal = 1 },
  { id = "level50", cat = "social", name = "Almost There", desc = "Reach level 50.", stat = "level50", goal = 1 },
  { id = "level", cat = "social", name = "Max Level", desc = "Reach level " .. MAX_LEVEL .. ".", stat = "maxLevel", goal = 1, title = "Really Did" },
  { id = "prof1", cat = "social", name = "Apprentice Crafter", desc = "Share a profession's recipes with the guild.", stat = "profs", goal = 1 },
  { id = "prof2", cat = "social", name = "Two Trades", desc = "Share two professions with the guild.", stat = "profs", goal = 2 },
  { id = "rank300", cat = "social", name = "Master Crafter", desc = "Reach 300 in a profession.", stat = "rank300", goal = 1, title = "the Artisan" },
  { id = "recipes25", cat = "social", name = "Recipe Book", desc = "Know 25 recipes between your professions.", stat = "recipes", goal = 25 },
  { id = "recipes50", cat = "social", name = "Recipe Collector", desc = "Know 75 recipes between your professions.", stat = "recipes", goal = 75 },
  { id = "recipes100", cat = "social", name = "Well Read", desc = "Know 150 recipes between your professions.", stat = "recipes", goal = 150 },
  { id = "recipes200x", cat = "social", name = "Library of Crafts", desc = "Know 200 recipes between your professions.", stat = "recipes", goal = 200 },
  { id = "recipes250", cat = "social", name = "Walking Encyclopedia", desc = "Know 250 recipes between your professions.", stat = "recipes", goal = 250 },
  { id = "recipes200", cat = "social", name = "Grand Master Crafter", desc = "Know 300 recipes between your professions.", stat = "recipes", goal = 300, title = "the Grandmaster" },
  { id = "recipes350", cat = "social", name = "Master of All Crafts", desc = "Know 350 recipes between your professions.", stat = "recipes", goal = 350, title = "the Polymath" },
  { id = "recruit1", cat = "social", name = "Recruiter", desc = "Add a recruit who goes on to join the guild.", stat = "recruits", goal = 1 },
  { id = "recruits3", cat = "social", name = "Word of Mouth", desc = "Add 3 recruits who go on to join the guild.", stat = "recruits", goal = 3 },
  { id = "recruit5", cat = "social", name = "Talent Scout", desc = "Add 8 recruits who go on to join the guild.", stat = "recruits", goal = 8, title = "the Recruiter" },
  { id = "recruits15", cat = "social", name = "Growing the Ranks", desc = "Add 15 recruits who go on to join the guild.", stat = "recruits", goal = 15 },
  { id = "recruits25", cat = "social", name = "Guild Builder", desc = "Add 25 recruits who go on to join the guild.", stat = "recruits", goal = 25, title = "the Builder" },
  -- Secret: hidden from everyone until it's earned.
  { id = "blades", cat = "social", name = "The Blades", desc = "A secret achievement, earned by logging in as Sathryus Wraithblade.", stat = "blades", goal = 1, secret = true, title = "the Blades" },
  { id = "decorated", cat = "social", name = "Decorated", desc = "Earn 15 other achievements.", stat = "others", goal = 15, title = "the Decorated" },
  { id = "hero", cat = "social", name = "Guild Hero", desc = "Earn 40 other achievements.", stat = "others", goal = 40, title = "the Hero" },
  { id = "meta50", cat = "social", name = "Overachiever", desc = "Earn 75 other achievements.", stat = "others", goal = 75, title = "the Overachiever" },
  { id = "meta75", cat = "social", name = "Living Legend", desc = "Earn 110 other achievements.", stat = "others", goal = 110, title = "the Living Legend" },
  { id = "meta100", cat = "social", name = "Paragon", desc = "Earn 150 other achievements.", stat = "others", goal = 150, title = "the Paragon" },
  { id = "meta200", cat = "social", name = "Living Myth", desc = "Earn 200 other achievements.", stat = "others", goal = 200 },
  { id = "meta250", cat = "social", name = "Hall of Fame", desc = "Earn 250 other achievements.", stat = "others", goal = 250 },
  { id = "meta300", cat = "social", name = "Beyond Legend", desc = "Earn 300 other achievements.", stat = "others", goal = 300, title = "the Exalted" },
  -- 6.0: contests
  { id = "derby1", cat = "social", name = "Reel Talent", desc = "Win a fishing derby.", stat = "derbyWin", goal = 1 },
  { id = "derby5", cat = "social", name = "Angler", desc = "Win 5 fishing derbies.", stat = "derbyWin", goal = 5, title = "the Angler" },
  { id = "derby50fish", cat = "social", name = "Catch of the Day", desc = "Catch 50 fish in one fishing derby.", stat = "derby50", goal = 1 },
  { id = "killcontest1", cat = "pvp", name = "Contest Crusher", desc = "Win a most-kills contest.", stat = "killContestWin", goal = 1 },
  { id = "killcontest5", cat = "pvp", name = "Tournament Victor", desc = "Win 5 most-kills contests.", stat = "killContestWin", goal = 5, title = "the Tournament Victor" },
  { id = "contests10", cat = "social", name = "Gamesmaster", desc = "Start 10 guild contests.", stat = "contestsStarted", goal = 10, title = "the Gamesmaster" },
  -- 6.0: battlegrounds
  { id = "bg100", cat = "pvp", name = "Seasoned Soldier", desc = "Play 100 battlegrounds.", stat = "bgGames", goal = 100 },
  { id = "bgmaps", cat = "pvp", name = "Map Master", desc = "Win on 3 different battleground maps.", stat = "bgMaps", goal = 3, title = "the Strategist" },
  { id = "bgkb10", cat = "pvp", name = "One-Man Army", desc = "10 killing blows in one battleground.", stat = "bgKb10", goal = 1 },
  { id = "bgclean25", cat = "pvp", name = "Untouched", desc = "Win 25 battlegrounds without dying.", stat = "bgClean", goal = 25, title = "the Untouched" },
  { id = "bgheal", cat = "pvp", name = "Field Medic", desc = "Heal 100,000 in one battleground.", stat = "bgHeal", goal = 1, title = "the Field Medic" },
  -- 6.0: world PvP
  { id = "laststand", cat = "pvp", name = "Last Stand", desc = "A killing blow with less than 10% health left.", stat = "lastStand", goal = 1, title = "the Last Stand" },
  { id = "payback60", cat = "hunt", name = "Quick Payback", desc = "Kill the enemy who killed you, within a minute.", stat = "payback60", goal = 1, title = "Quick to Anger" },
  { id = "killdays7", cat = "pvp", name = "Overtime", desc = "Killing blows on 7 days in a row.", stat = "killDays7", goal = 1, title = "the Relentless Blade" },
  { id = "assistday25", cat = "pvp", name = "Cleaner", desc = "Help guildmates with 25 kills in one day.", stat = "assistDay25", goal = 1, title = "the Cleaner" },
  { id = "zone100", cat = "pvp", name = "Home Turf", desc = "100 killing blows in one zone.", stat = "zone100", goal = 1, title = "the Local Legend" },
  { id = "underdog50", cat = "pvp", name = "Underdog", desc = "50 killing blows on enemies 5 or more levels above you.", stat = "underdog", goal = 50, title = "the Underdog" },
  { id = "cleanhands", cat = "pvp", name = "Clean Hands", desc = "50 killing blows on days you didn't die to an enemy player.", stat = "cleanKills", goal = 50 },
  { id = "wrongturn", cat = "hunt", name = "Wrong Turn", desc = "Die to the same enemy player 5 times in one day.", stat = "sameKiller5", goal = 1, title = "the Lost" },
  -- 6.0: raids
  { id = "firstpull25", cat = "raid", name = "First Pull", desc = "Be there for 25 bosses killed on the night's first try.", stat = "firstPull", goal = 25, title = "the Prepared" },
  { id = "nevergaveup", cat = "raid", name = "Never Gave Up", desc = "Be there when a boss dies after 10 wipes on it that night.", stat = "neverGaveUp", goal = 1, title = "the Persistent" },
  { id = "ironstomach", cat = "raid", name = "Iron Stomach", desc = "Be there on a raid night with 25 wipes.", stat = "ironStomach", goal = 1, title = "the Stubborn" },
  { id = "marathon", cat = "raid", name = "Marathon", desc = "Be there on a raid night of 4 hours or more.", stat = "marathon", goal = 1, title = "the Enduring" },
  { id = "nightshift25", cat = "raid", name = "Night Shift", desc = "Be there for 25 raid nights that end after midnight.", stat = "nightShift", goal = 25, title = "the Night Shift" },
  { id = "ontime50", cat = "raid", name = "Always Early", desc = "On time for 50 raid nights.", stat = "onTime", goal = 50, title = "the Punctual" },
  { id = "late10", cat = "raid", name = "Fashionably Late", desc = "Join 10 raid nights late.", stat = "late", goal = 10, title = "Fashionably Late" },
  { id = "laterun5", cat = "raid", name = "Five More Minutes", desc = "Late to 5 raid nights in a row.", stat = "lateRun5", goal = 1, title = "Five More Minutes" },
  { id = "keptword", cat = "raid", name = "Your Word Is Good", desc = "Come to 8 raids in a row that you said yes to.", stat = "keptWord", goal = 1, title = "the Reliable" },
  { id = "quickanswer50", cat = "raid", name = "Quick Answer", desc = "Answer 50 raids within an hour of them being posted.", stat = "quickAnswer", goal = 50 },
  { id = "openingnight", cat = "raid", name = "Opening Night", desc = "Be there the first time the guild raids somewhere new.", stat = "openingNight", goal = 1, title = "the Opener" },
  { id = "threeyears", cat = "raid", name = "Three Winters", desc = "Raid with the guild in 3 different years.", stat = "raidYears", goal = 3, title = "the Old Guard" },
  { id = "benchtoboss", cat = "raid", name = "Bench to Boss", desc = "Come off standby and be there for a boss kill the same night.", stat = "benchToBoss", goal = 1, title = "the Substitute" },
  { id = "tworoles", cat = "raid", name = "Two Roles", desc = "Sign up as two different roles, 10 times each.", stat = "twoRoles", goal = 1, title = "the Flexible" },
  { id = "tactics10", cat = "raid", name = "Tactician", desc = "Write tactic cards for 10 bosses.", stat = "tactics", goal = 10, title = "the Tactician" },
  -- 6.0: loot
  { id = "bargain10", cat = "loot", name = "Bargain Hunter", desc = "Win 10 auctions for less than the item usually goes for.", stat = "bargain", goal = 10, title = "the Bargain Hunter" },
  { id = "patience", cat = "loot", name = "Patience Pays", desc = "Win an item that was on your wishlist for 60 days or more.", stat = "patience", goal = 1, title = "the Patient Collector" },
  { id = "passed25", cat = "loot", name = "Pass It On", desc = "Pass on 25 items in free rolls.", stat = "passed", goal = 25, title = "the Gracious" },
  { id = "dkp10k", cat = "loot", name = "Ten Thousand", desc = "Earn 10,000 DKP over all time.", stat = "dkp10k", goal = 1, title = "the Ten Thousand" },
  { id = "allin", cat = "loot", name = "Clean Slate", desc = "Spend all your DKP on one item.", stat = "allIn", goal = 1, title = "All or Nothing" },
  -- 6.0: the guild
  { id = "generous10", cat = "social", name = "Generous", desc = "Offer materials to 10 guildmates' requests.", stat = "generous", goal = 10, title = "the Generous" },
  { id = "delver10", cat = "social", name = "Delver", desc = "Post 10 dungeon groups.", stat = "groupsPosted", goal = 10, title = "the Delver" },
  { id = "rules", cat = "social", name = "Rule Keeper", desc = "Accept the guild rules.", stat = "rules", goal = 1 },
  { id = "welcomehome", cat = "social", name = "Welcome Home", desc = "Your buddy's new member accepts the rules in their first week.", stat = "welcomeHome", goal = 1 },
  { id = "year1", cat = "social", name = "Anniversary", desc = "A year in the guild (since Warcrest first saw you there).", stat = "year1", goal = 1, title = "the Loyal" },
  { id = "year5", cat = "social", name = "Five Years", desc = "Five years in the guild (since Warcrest first saw you there).", stat = "year5", goal = 1, title = "the Founder's Friend" },
  { id = "greeted25", cat = "social", name = "First to Say Hi", desc = "Be the first to say hi in guild chat to 25 new members.", stat = "greeted", goal = 25, title = "the Greeter" },
  { id = "fullhouse", cat = "social", name = "Full House", desc = "Be online with 40 or more guildmates at once.", stat = "fullHouse", goal = 1 },
  { id = "holidays5", cat = "social", name = "Holiday Spirit", desc = "Go to guild events on 5 different holidays.", stat = "holidays", goal = 5, title = "the Festive" },
  { id = "words10", cat = "social", name = "Wordsmith", desc = "Write 10 tactic cards, guild quotes or polls.", stat = "words", goal = 10, title = "the Scribe" },
  { id = "login100", cat = "social", name = "Still Here", desc = "Log in on 100 different days.", stat = "loginDays", goal = 100, title = "the Regular" },
  -- 6.0: titles
  { id = "titles10", cat = "social", name = "Many Names", desc = "Earn 10 titles.", stat = "titles", goal = 10, title = "the Many-Named" },
  { id = "titles25", cat = "social", name = "Title Hoarder", desc = "Earn 25 titles.", stat = "titles", goal = 25, title = "the Legendary" },
  -- 6.5: guild wars
  { id = "warwin1", cat = "pvp", name = "On the Winning Side", desc = "Score a kill in a guild war the guild won.", stat = "warWins", goal = 1, title = "the Victorious" },
  { id = "warwin5", cat = "pvp", name = "Conqueror", desc = "Score kills in 5 guild wars the guild won.", stat = "warWins", goal = 5, title = "the Conqueror" },
  { id = "wartop", cat = "pvp", name = "Top of the War", desc = "Be the top fighter in a guild war the guild won.", stat = "warTop", goal = 1, title = "the Warbringer" },
  { id = "wars3", cat = "pvp", name = "Veteran of Wars", desc = "Score a kill in 3 guild wars.", stat = "wars", goal = 3, title = "the War-Worn" },
  -- 6.5: seasons and the Chronicle
  { id = "seasontop", cat = "social", name = "Season Champion", desc = "Top one of a season's boards.", stat = "seasonWins", goal = 1, title = "Season Champion" },
  { id = "seasontop3", cat = "social", name = "Three Crowns", desc = "Top 3 season boards.", stat = "seasonWins", goal = 3, title = "the Thrice-Crowned" },
  { id = "seasonpodium", cat = "social", name = "On the Podium", desc = "Finish in the top 3 of a season board.", stat = "seasonPodium", goal = 1 },
  { id = "seasons4", cat = "social", name = "Four Seasons", desc = "Play in 4 different seasons.", stat = "seasonsPlayed", goal = 4, title = "of Four Seasons" },
  { id = "chronicled", cat = "social", name = "In the Chronicle", desc = "Be named a hero of the month in the Guild Chronicle.", stat = "chronicleHero", goal = 1, title = "the Chronicled" },
}
ns.ACHIEVEMENTS = LIST
-- How many there are to earn, as shown to players (secret ones don't count until earned).
ns.ACHIEVEMENT_TOTAL = 0
for _, a in ipairs(LIST) do if not a.secret then ns.ACHIEVEMENT_TOTAL = ns.ACHIEVEMENT_TOTAL + 1 end end
ns.TITLE_TOTAL = 0 -- every title there is to earn
for _, a in ipairs(LIST) do if a.title then ns.TITLE_TOTAL = ns.TITLE_TOTAL + 1 end end
local BY_ID = {}
for i, a in ipairs(LIST) do a.order = i; BY_ID[a.id] = a end
function ns.Achievement(id) return BY_ID[id] end

------------------------------------------------------------------------
-- Stats from the shared history, for everyone at once
------------------------------------------------------------------------
local index -- built once per change

local function push(t, key, value)
  local list = t[key]
  if not list then list = {}; t[key] = list end
  list[#list + 1] = value
end

local function sortAll(t)
  for _, list in pairs(t) do table.sort(list) end
end

-- The PvP half comes only from the kill and death logs (and kills officers
-- removed), so it's kept until one of those changes.
local pvpIndex, pvpStamp
local historyVersion = 0

local function buildPvP()
  local kills, assists = {}, {}
  local deathsByKiller = {} -- enemy key -> times they killed a guild member
  local victimsOf = {}      -- enemy key -> { { t, member key } }: who they killed
  local deathsOf = {}       -- member key -> { enemy key -> sorted times }
  local pvpDeaths, falls, drowns, fatigue, hunted = {}, {}, {}, {}, {}
  for _, d in ipairs(ns.db.deathLog or {}) do
    local who = ns.Key(d.who or "")
    if d.kind == "pvp" and d.killer and d.killer ~= "" then
      local enemy = ns.Key(d.killer)
      push(deathsByKiller, enemy, d.t)
      push(victimsOf, enemy, { d.t, who })
      deathsOf[who] = deathsOf[who] or {}
      push(deathsOf[who], enemy, d.t)
      push(pvpDeaths, who, d.t)
    elseif d.kind == "environment" then
      if d.sub == "falling" then push(falls, who, d.t)
      elseif d.sub == "drowning" then push(drowns, who, d.t)
      elseif d.sub == "fatigue" then push(fatigue, who, d.t) end
    end
  end
  sortAll(deathsByKiller)
  for who, byEnemy in pairs(deathsOf) do
    sortAll(byEnemy)
    -- The same enemy, a 5th time.
    for _, times in pairs(byEnemy) do
      if times[5] then push(hunted, who, times[5]) end
    end
  end

  -- How many times in a sorted list fall in [fromT, toT): two binary searches.
  local function firstAtOrAfter(list, t)
    local lo, hi = 1, #list + 1
    while lo < hi do
      local mid = math.floor((lo + hi) / 2)
      if list[mid] < t then lo = mid + 1 else hi = mid end
    end
    return lo
  end
  local function countIn(list, fromT, toT)
    if not list then return 0 end
    return firstAtOrAfter(list, toT) - firstAtOrAfter(list, fromT)
  end

  local revenge, bounty, nemesis = {}, {}, {}
  local double, night, zones, grudge = {}, {}, {}, {}
  local zoneSeen, victimCount, lastKill = {}, {}, {}
  local triple, quad, morning, weekend, day10, day20 = {}, {}, {}, {}, {}, {}
  local victims, skull, bg, rivalKills, guilds, grudge10, vendetta, avenged = {}, {}, {}, {}, {}, {}, {}, {}
  local recent, perDay, guildSeen, avengedSeen = {}, {}, {}, {}
  -- Oldest first, so "the 10th zone" and "the 5th time" happen in order.
  -- (The kill log is kept newest first, so reading it backwards is enough; sort
  -- only if something put it out of order.)
  local log, src, sorted = {}, ns.db.killLog or {}, true
  for i = #src, 1, -1 do
    log[#log + 1] = src[i]
    if #log > 1 and log[#log].t < log[#log - 1].t then sorted = false end
  end
  if not sorted then table.sort(log, function(a, b) return a.t < b.t end) end
  for _, k in ipairs(log) do
    if not ns.KillHidden(k) then
      local kb = ns.KillingBlow(k)
      if kb then
        local me, enemy = ns.Key(kb), ns.Key(k.victim)
        push(kills, me, k.t)
        local theirs = deathsByKiller[enemy]
        if theirs then
          if countIn(theirs, k.t - REVENGE_WINDOW, k.t + 1) > 0 then
            push(revenge, me, k.t)
            -- Which guildmates this avenged (each one counts once).
            avengedSeen[me] = avengedSeen[me] or {}
            for _, v in ipairs(victimsOf[enemy]) do
              local mate = v[2]
              if mate ~= me and v[1] >= k.t - REVENGE_WINDOW and v[1] <= k.t and not avengedSeen[me][mate] then
                avengedSeen[me][mate] = true
                push(avenged, me, k.t)
              end
            end
          end
          if countIn(theirs, k.t - WANTED_WINDOW, k.t) >= WANTED_KILLS then push(bounty, me, k.t) end
        end
        local mine = deathsOf[me] and deathsOf[me][enemy]
        if mine and countIn(mine, 0, k.t) >= NEMESIS_KILLS then push(nemesis, me, k.t) end
        if mine and countIn(mine, k.t - REVENGE_WINDOW, k.t + 1) > 0 then push(vendetta, me, k.t) end
        -- Three within 20 seconds, four within 30.
        local r = recent[me] or {}
        recent[me] = r
        r[#r + 1] = k.t
        if #r > 4 then table.remove(r, 1) end
        if #r >= 3 and k.t - r[#r - 2] <= TRIPLE_KILL then push(triple, me, k.t) end
        if #r >= 4 and k.t - r[#r - 3] <= QUAD_KILL then push(quad, me, k.t) end
        -- A big day.
        local day = me .. date("%Y-%m-%d", k.t)
        perDay[day] = (perDay[day] or 0) + 1
        if perDay[day] == 10 then push(day10, me, k.t) end
        if perDay[day] == 20 then push(day20, me, k.t) end
        local wday = tonumber(date("%w", k.t))
        if wday == 0 or wday == 6 then push(weekend, me, k.t) end
        -- Who and where.
        if tonumber(k.level) and tonumber(k.level) < 0 then push(skull, me, k.t) end
        local g = k.vg or ns.EnemyGuild(k.victim)
        if g then
          if ns.IsRival(g) then push(rivalKills, me, k.t) end
          guildSeen[me] = guildSeen[me] or {}
          if not guildSeen[me][g] then guildSeen[me][g] = true; push(guilds, me, k.t) end
        end
        -- Two killing blows within 10 seconds.
        if lastKill[me] and k.t - lastKill[me] <= DOUBLE_KILL then push(double, me, k.t) end
        lastKill[me] = k.t
        -- Between midnight and 5 in the morning (your clock).
        local hour = tonumber(date("%H", k.t))
        if hour < 5 then push(night, me, k.t) end
        if hour >= 5 and hour < 8 then push(morning, me, k.t) end
        -- A new zone.
        zoneSeen[me] = zoneSeen[me] or {}
        local zone = k.zone or ""
        if zone ~= "" and not zoneSeen[me][zone] then
          zoneSeen[me][zone] = true
          push(zones, me, k.t)
        end
        -- The same enemy, a 5th time.
        victimCount[me] = victimCount[me] or {}
        victimCount[me][enemy] = (victimCount[me][enemy] or 0) + 1
        if victimCount[me][enemy] == 1 then push(victims, me, k.t) end
        if victimCount[me][enemy] == GRUDGE_KILLS then push(grudge, me, k.t) end
        if victimCount[me][enemy] == 10 then push(grudge10, me, k.t) end
      end
      for _, a in ipairs(ns.Assists(k)) do push(assists, ns.Key(a), k.t) end
    end
  end
  for _, t in ipairs({ kills, assists, revenge, bounty, nemesis, double, night, zones, grudge, triple, quad, morning,
    weekend, day10, day20, victims, skull, bg, rivalKills, guilds, grudge10, vendetta, avenged,
    pvpDeaths, falls, drowns, fatigue, hunted }) do sortAll(t) end

  -- Champions: the leader of each finished month that had kills.
  local champion = {}
  local oldest = math.huge
  for _, k in ipairs(ns.db.killLog or {}) do oldest = math.min(oldest, k.t) end
  for offset = -1, -24, -1 do
    local fromT, toT = ns.MonthRange(offset)
    if toT <= oldest then break end
    local top = ns.KillStats(ns.QueryKills("all", fromT, toT), 2)
    if top[1] and top[1].count > 0 and not (top[2] and top[2].count == top[1].count) then
      push(champion, ns.Key(top[1].name), toT)
    end
  end
  sortAll(champion)
  return { kills = kills, assists = assists, revenge = revenge, bounty = bounty, nemesis = nemesis,
    double = double, night = night, zones = zones, grudge = grudge, champion = champion,
    triple = triple, quad = quad, morning = morning, weekend = weekend, day10 = day10, day20 = day20,
    victims = victims, skull = skull, bg = bg, rivalKills = rivalKills, guilds = guilds, grudge10 = grudge10,
    vendetta = vendetta, avenged = avenged, pvpDeaths = pvpDeaths, falls = falls, drowns = drowns,
    fatigue = fatigue, hunted = hunted }
end

local function buildIndex()
  local stamp = historyVersion .. "/" .. ns.LedgerStamp("KD", "WR") .. "/" .. (ns.EnemyGuildsVersion and ns.EnemyGuildsVersion() or 0)
  if not pvpIndex or pvpStamp ~= stamp then pvpIndex, pvpStamp = buildPvP(), stamp end
  local p = pvpIndex

  -- Loot.
  local loot, bigBuy, wonItem, rolls = {}, {}, {}, {}
  local bigBuy200, bigBuy500, council, lootNight, spent1000 = {}, {}, {}, {}, {}
  local lootDay, spent = {}, {}
  local history = ns.LootHistory()
  for i = #history, 1, -1 do -- oldest first
    local l = history[i]
    local k = ns.Key(l.winner)
    if l.council then push(council, k, l.t) end
    if not l.roll and l.amount >= 200 then push(bigBuy200, k, l.t) end
    if not l.roll and l.amount >= 500 then push(bigBuy500, k, l.t) end
    local day = k .. date("%Y-%m-%d", l.t)
    lootDay[day] = (lootDay[day] or 0) + 1
    if lootDay[day] == 5 then push(lootNight, k, l.t) end
    local before = spent[k] or 0
    spent[k] = before + (l.amount or 0)
    if before < 1000 and spent[k] >= 1000 then push(spent1000, k, l.t) end
  end
  for _, l in ipairs(history) do
    local k = ns.Key(l.winner)
    push(loot, k, l.t)
    if l.roll then push(rolls, k, l.t) end
    if not l.roll and l.amount >= 100 then push(bigBuy, k, l.t) end
    local id = ns.ItemID(l.item)
    if id then
      wonItem[k] = wonItem[k] or {}
      wonItem[k][id] = math.min(wonItem[k][id] or math.huge, l.t)
    end
  end
  sortAll(loot); sortAll(bigBuy); sortAll(rolls)

  -- Raids: standby, raid nights started, sign-ups accepted.
  local standby, raidsLed, signups, signed = {}, {}, {}, {}
  for _, e in ipairs(ns.LedgerEntries("AT")) do
    if e.how == "standby" then
      for name in (e.names or ""):gmatch("[^,]+") do push(standby, ns.Key(name), e.t) end
    end
  end
  for _, s in ipairs(ns.LedgerEntries("RS")) do push(raidsLed, ns.Key(s.a), s.t) end
  for _, e in ipairs(ns.LedgerEntries("SU")) do
    local tag = ns.Key(e.a) .. "\0" .. (e.ref or "")
    if e.status == "accept" and not signed[tag] then
      signed[tag] = true
      push(signups, ns.Key(e.a), e.t)
    end
  end
  -- The guild: events, profiles, titles, recruits.
  local events, eventKinds, planned, kindSeen = {}, {}, {}, {}
  for _, e in ipairs(ns.AllGuildEvents and ns.AllGuildEvents() or {}) do
    if e.start <= time() then
      push(planned, ns.Key(e.a), e.start)
      for k in pairs(ns.EventAttended(e.id) or {}) do
        push(events, k, e.start)
        kindSeen[k] = kindSeen[k] or {}
        local kind = e.etype or "other"
        if not kindSeen[k][kind] then kindSeen[k][kind] = true; push(eventKinds, k, e.start) end
      end
    end
  end
  local profile, titled, recruits, recruited = {}, {}, {}, {}
  for _, e in ipairs(ns.LedgerEntries("PF")) do
    local k = ns.Key(e.a)
    if not profile[k] then profile[k] = { e.t } end
  end
  for _, e in ipairs(ns.LedgerEntries("TI")) do
    local k = ns.Key(e.a)
    if e.title ~= "" and not titled[k] then titled[k] = { e.t } end
  end
  for _, e in ipairs(ns.LedgerEntries("RC")) do
    local who = ns.Key(e.name or "")
    if e.status == "joined" and not recruited[who] then
      recruited[who] = true
      push(recruits, ns.Key(e.a), e.t)
    end
  end
  for _, t in ipairs({ standby, raidsLed, signups, events, eventKinds, planned, recruits, council, bigBuy200,
    bigBuy500, lootNight, spent1000 }) do sortAll(t) end

  index = { kills = p.kills, assists = p.assists, revenge = p.revenge, bounty = p.bounty, nemesis = p.nemesis,
    double = p.double, night = p.night, zones = p.zones, grudge = p.grudge,
    champion = p.champion, loot = loot, bigBuy = bigBuy, rolls = rolls, wonItem = wonItem,
    standby = standby, raidsLed = raidsLed, signups = signups, events = events, eventKinds = eventKinds,
    planned = planned, profile = profile, titled = titled, recruits = recruits, council = council,
    bigBuy200 = bigBuy200, bigBuy500 = bigBuy500, lootNight = lootNight, spent1000 = spent1000 }
  for stat, list in pairs(p) do if not index[stat] then index[stat] = list end end
  return index
end

-- Raid nights per month: "YYYY-MM" -> { total, last }, kept until the record changes.
local monthsCache, monthsVersion
local function raidMonths()
  if monthsCache and monthsVersion == ns.LedgerVersion() then return monthsCache end
  local months = {}
  for _, s in ipairs(ns.LedgerEntries("RS")) do
    local m = date("%Y-%m", s.t)
    months[m] = months[m] or { total = 0, last = 0 }
    months[m].total = months[m].total + 1
    months[m].last = math.max(months[m].last, s.t)
  end
  monthsCache, monthsVersion = months, ns.LedgerVersion()
  return months
end

-- One member's stat: a sorted list of times.
local function statTimes(name, stat)
  local ix = index or buildIndex()
  local k = ns.Key(name)
  if ix[stat] then return ix[stat][k] or {} end
  if stat == "raids" then return ns.RaidNightsAttended(name) end
  if stat == "blades" then
    -- The Blades: Sathryus Wraithblade earns it by logging in. Guildmates see
    -- it once it's recorded with the guild.
    local at = ns.IsMe(name) and ns.db.bladesAt
    return at and { at } or {}
  end
  if stat == "bosses" then return ns.BossKillTimes(name) end
  if stat == "bossFirsts" then return ns.BossKillTimes(name, true) end
  if stat:find("^streak") then
    local t = ns.FirstStreakOf(name, tonumber(stat:match("%d+")))
    return t and { t } or {}
  end
  if stat == "wish" then
    local out = {}
    for _, w in ipairs(ns.Wishes and ns.Wishes(name) or {}) do
      local t = ix.wonItem[k] and ix.wonItem[k][w.id]
      if w.won and t then out[#out + 1] = t end
    end
    table.sort(out)
    return out
  end
  if stat == "perfect" then
    -- Months (finished ones) with at least PERFECT_MIN raid nights, all attended.
    local months = raidMonths()
    local here = {}
    for _, t in ipairs(ns.RaidNightsAttended(name)) do
      local m = date("%Y-%m", t)
      here[m] = (here[m] or 0) + 1
    end
    local current, out = date("%Y-%m"), {}
    for m, n in pairs(here) do
      local v = months[m]
      if v and m ~= current and v.total >= PERFECT_MIN and n >= v.total then out[#out + 1] = v.last end
    end
    table.sort(out)
    return out
  end
  if stat == "fullClear" then
    -- Every boss of a raid (where the count is known) within 7 days, with you there for each.
    local byRaid, out = {}, {}
    for _, kill in ipairs(ns.MemberBossKills and ns.MemberBossKills(name) or {}) do -- oldest first
      if ns.RAID_BOSSES[kill.raid] then
        byRaid[kill.raid] = byRaid[kill.raid] or {}
        table.insert(byRaid[kill.raid], kill)
      end
    end
    for raid, kills in pairs(byRaid) do
      -- A week-long window sliding over the kills, counting different bosses in it.
      local need, count, n, first = ns.RAID_BOSSES[raid], {}, 0, 1
      for j = 1, #kills do
        local b = kills[j].boss
        count[b] = (count[b] or 0) + 1
        if count[b] == 1 then n = n + 1 end
        while kills[j].t - kills[first].t > WEEK do
          local old = kills[first].boss
          count[old] = count[old] - 1
          if count[old] == 0 then n = n - 1 end
          first = first + 1
        end
        if n >= need then out[#out + 1] = kills[j].t break end
      end
    end
    table.sort(out)
    return out
  end
  if stat == "claims" then return ns.BountyClaimTimes and ns.BountyClaimTimes(name) or {} end
  if stat == "helpAnswered" or stat == "helpWeek" then
    local times = {}
    for _, t in ipairs(ns.HelpAnsweredTimes and ns.HelpAnsweredTimes(name) or {}) do times[#times + 1] = t end
    table.sort(times)
    if stat == "helpAnswered" then return times end
    -- 5 within a week: the first time it happened.
    for j = 5, #times do
      if times[j] - times[j - 4] <= WEEK then return { times[j] } end
    end
    return {}
  end
  if stat == "mentored" then
    return ns.MentoredTimes and ns.MentoredTimes(name) or {}
  end
  if stat == "bgWins" then
    return ns.BattlegroundWinTimes and ns.BattlegroundWinTimes(name) or {}
  end
  if stat == "thanked" then
    local times = {}
    for _, th in ipairs(ns.ThanksFor and ns.ThanksFor(name) or {}) do times[#times + 1] = th.t end
    table.sort(times)
    return times
  end
  if stat == "bigNight" or stat == "bigNight10" then
    -- Boss kills you were at on one day: 5 (or 10).
    local need, perDay, out = stat == "bigNight" and 5 or 10, {}, {}
    for _, t in ipairs(ns.BossKillTimes(name)) do
      local day = date("%Y-%m-%d", t)
      perDay[day] = (perDay[day] or 0) + 1
      if perDay[day] == need then out[#out + 1] = t end
    end
    return out
  end
  if stat == "dkp500" or stat == "dkp1000" then
    return ns.Balance(name) >= (stat == "dkp500" and 500 or 1000) and { 0 } or {}
  end
  if stat == "alt1" then return #ns.AltsOf(name) >= 1 and { 0 } or {} end
  if stat:find("^level%d") then
    local m = ns.Member(name)
    return (m and m.level >= tonumber(stat:match("%d+"))) and { 0 } or {}
  end
  if stat == "profs" or stat == "rank300" or stat == "recipes" then
    -- From the crafters directory: when each profession was shared.
    local c = ns.db.crafters and ns.db.crafters[k]
    local out = {}
    if c then
      local latest = 0
      for _, p in pairs(c.profs) do
        latest = math.max(latest, p.v or 0)
        if stat == "profs" then out[#out + 1] = p.v or 0 end
        if stat == "rank300" and (p.rank or 0) >= 300 then out[#out + 1] = p.v or 0 end
      end
      if stat == "recipes" then
        for _, p in pairs(c.profs) do for _ = 1, #p.ids do out[#out + 1] = latest end end
      end
      table.sort(out)
    end
    return out
  end
  if stat == "alts" then
    return #ns.AltsOf(name) >= 3 and { 0 } or {}
  end
  if stat == "maxLevel" then
    local m = ns.Member(name)
    if m and m.level >= MAX_LEVEL then return { 0 } end -- 0: earned, when unknown
    return {}
  end
  -- The 6.0 achievements are counted in Guild/Achievements60.lua.
  return ns.ExtraStatTimes and ns.ExtraStatTimes(name, stat) or {}
end

-- One member's stat as a sorted list of times (Guild/Rep.lua counts from these).
function ns.StatTimes(name, stat) return statTimes(name, stat) end
-- Goes up when the kill or death log changes.
function ns.HistoryVersion() return historyVersion end

------------------------------------------------------------------------
-- Earned achievements
------------------------------------------------------------------------
local earnedCache = {} -- key -> { id -> { t = time or 0, progress = n } }
local cacheStamp      -- what the cache was worked out from

-- Changes to anything achievements come from: the guild record, the kill and
-- death logs, and members' levels. When it differs from the cache's, the
-- cache is out of date and is worked out again the next time it's read, so
-- the Achievements tab, titles and player cards are right straight away.
local function freshness()
  return ns.LedgerVersion() .. ":" .. historyVersion .. ":" .. (ns.RosterLevelsVersion and ns.RosterLevelsVersion() or 0)
    .. ":" .. (ns.CraftersVersion and ns.CraftersVersion() or 0)
end

local BLADES_OWNER = "sathryus-wraithblade" -- full name: first name and surname

-- Is this character Sathryus Wraithblade? On WoW Forever, UnitName gives the
-- character's surname as its second value (there are no realms in the usual
-- sense); the realm is checked too, in case a client puts the name there.
function ns.IsBladesOwner()
  local name, surname = UnitName("player")
  name = tostring(name or ""):lower()
  local function clean(s) return (tostring(s or ""):gsub("[%s%-']", ""):lower()) end
  if name .. "-" .. clean(surname) == BLADES_OWNER then return true end
  local realm = GetRealmName and GetRealmName() or GetNormalizedRealmName and GetNormalizedRealmName() or ""
  return name .. "-" .. clean(realm) == BLADES_OWNER
end

ns.OnLoad(function()
  ns.db.achievements = ns.db.achievements or {}
  -- The Blades (secret): logging in as Sathryus Wraithblade (the character
  -- Sathryus on the realm Wraithblade, by full name) earns it.
  if ns.IsBladesOwner() and not ns.db.bladesAt then ns.db.bladesAt = time() end
end)

-- Achievements members have recorded with the guild (AE entries): key -> { id -> when }.
-- They're kept by everyone's addon, so they come back after a reinstall, on a
-- new computer, or if the game ever fails to keep Warcrest's saved data.
local aeCache, aeStamp
local aeVouchedByMe = {} -- key .. "\0" .. id -> true: ones you've already vouched for
local function guildRecorded()
  local stamp = ns.LedgerStamp("AE", "AG", "AW", "AB")
  if aeCache and aeStamp == stamp then return aeCache end
  aeCache, aeStamp = {}, stamp
  for _, e in ipairs(ns.LedgerEntries("AE")) do
    local k = ns.Key(e.a)
    aeCache[k] = aeCache[k] or {}
    if BY_ID[e.ach] then aeCache[k][e.ach] = tonumber(e.when) or 0 end
  end
  -- Several of your own at once (AB): "id.when,id.when".
  for _, e in ipairs(ns.LedgerEntries("AB")) do
    local k = ns.Key(e.a)
    aeCache[k] = aeCache[k] or {}
    for id, when in tostring(e.list or ""):gmatch("([%w_]+)%.(%d+)") do
      if BY_ID[id] and not aeCache[k][id] then aeCache[k][id] = tonumber(when) or 0 end
    end
  end
  -- Put back from what guildmates' addons had seen the member earn: one
  -- officer is enough (AG); otherwise two different guildmates must agree (AW).
  local vouches = {} -- key -> id -> { count, when }
  local function put(k, id, when)
    aeCache[k] = aeCache[k] or {}
    if BY_ID[id] and not aeCache[k][id] then aeCache[k][id] = tonumber(when) or 0 end
  end
  for _, e in ipairs(ns.LedgerEntries("AG")) do
    for id, when in tostring(e.list or ""):gmatch("([%w_]+)%.(%d+)") do put(ns.Key(e.who), id, when) end
  end
  local seenBy = {} -- key .. id -> { author -> true }
  for _, e in ipairs(ns.LedgerEntries("AW")) do
    local k, by = ns.Key(e.who), ns.Key(e.a)
    if k ~= by then
      for id, when in tostring(e.list or ""):gmatch("([%w_]+)%.(%d+)") do
        local tag = k .. "\0" .. id
        seenBy[tag] = seenBy[tag] or {}
        if not seenBy[tag][by] then
          seenBy[tag][by] = true
          vouches[k] = vouches[k] or {}
          local v = vouches[k][id] or { 0, tonumber(when) or 0 }
          v[1], v[2] = v[1] + 1, math.min(v[2], tonumber(when) or v[2])
          vouches[k][id] = v
        end
      end
    end
  end
  for k, ids in pairs(vouches) do
    for id, v in pairs(ids) do if v[1] >= 2 then put(k, id, v[2]) end end
  end
  aeVouchedByMe = {}
  local me = ns.Key(UnitName("player"))
  for tag, by in pairs(seenBy) do if by[me] then aeVouchedByMe[tag] = true end end
  return aeCache
end

local pool = {} -- key -> the member's result tables, reused each time they're worked out again
-- Nothing earned and no progress: not stored (in a big guild that's most of
-- them); reading one gives this shared entry. Don't change it.
local NONE = { progress = 0 }
local NONE_MT = { __index = function() return NONE end }
local function compute(name)
  local k = ns.Key(name)
  -- What's been earned before: recorded with the guild, and kept on this computer.
  local recorded = guildRecorded()[k]
  local kept = ns.db.achievements[k]
  local function saved(id) return (recorded and recorded[id]) or (kept and kept[id]) end
  -- (The same tables as last time, filled in again: a big guild makes a lot of these.)
  local out = pool[k]
  if not out then out = setmetatable({}, NONE_MT); pool[k] = out end
  local function set(id, t, progress)
    if t == nil and progress == 0 then out[id] = nil return end
    local e = rawget(out, id)
    if not e then e = {}; out[id] = e end
    e.t, e.progress = t, progress
  end
  local count = 0
  local byStat = {} -- each stat once: many achievements are tiers of the same one
  for _, a in ipairs(LIST) do
    if a.stat ~= "others" and a.stat ~= "titles" then
      local times = byStat[a.stat]
      if not times then times = statTimes(name, a.stat); byStat[a.stat] = times end
      local got = times[a.goal] or saved(a.id)
      if got then
        set(a.id, got, a.goal)
        count = count + 1
      else
        set(a.id, nil, #times)
      end
    end
  end
  -- Decorated and Guild Hero: earned once enough of the others are.
  local times, titleTimes = {}, {}
  for _, a in ipairs(LIST) do
    local e = a.stat ~= "others" and a.stat ~= "titles" and rawget(out, a.id)
    if e and e.t then
      times[#times + 1] = e.t
      if a.title then titleTimes[#titleTimes + 1] = e.t end
    end
  end
  table.sort(times)
  table.sort(titleTimes)
  for _, a in ipairs(LIST) do
    if a.stat == "others" then
      if count >= a.goal then
        set(a.id, saved(a.id) or times[a.goal], a.goal)
      else
        set(a.id, nil, count)
      end
    elseif a.stat == "titles" then
      -- Many Names and Title Hoarder: earned once enough titles are.
      local got = titleTimes[a.goal] or saved(a.id)
      if got then set(a.id, got, a.goal) else set(a.id, nil, #titleTimes) end
    end
  end
  -- Remember what's earned, so it stays even if history goes.
  for id, e in pairs(out) do
    if e.t and not (kept and kept[id]) then
      kept = kept or {}
      ns.db.achievements[k] = kept
      kept[id] = e.t
    end
  end
  earnedCache[k] = out
  return out
end

-- A member's achievements: id -> { t = when earned (0 if unknown) or nil, progress = n }.
-- (Only the ones earned or under way are stored; looking up any other gives
-- { progress = 0 }. Read-only.)
function ns.MemberAchievements(name)
  local stamp = freshness()
  if stamp ~= cacheStamp then earnedCache, index, cacheStamp = {}, nil, stamp end
  return earnedCache[ns.Key(name)] or compute(name)
end

function ns.HasAchievement(name, id)
  local e = ns.MemberAchievements(name)[id]
  return e ~= nil and e.t ~= nil
end

function ns.AchievementCount(name)
  local n = 0
  for _, e in pairs(ns.MemberAchievements(name)) do if e.t then n = n + 1 end end
  return n
end

-- Recently earned across the guild: { { name, id, t }, ... }, newest first.
-- (Kept until the history or the roster changes: Home, Achievements and the
-- goals all ask for it on every refresh. Callers mustn't change it.)
local feedCache, feedStamp, feedAt
function ns.GuildAchievements()
  local stamp = freshness()
  if feedCache and feedStamp == stamp and GetTime() - feedAt < 60 then return feedCache end
  local out = {}
  for _, m in ipairs(ns.GetRoster()) do
    local short = Ambiguate(m.name, "short")
    for id, e in pairs(ns.MemberAchievements(short)) do
      -- (Ones with no known date, like Max Level, aren't news.)
      if e.t and e.t > 0 then out[#out + 1] = { name = short, id = id, t = e.t, classFile = m.classFile } end
    end
  end
  table.sort(out, function(a, b)
    if a.t ~= b.t then return a.t > b.t end
    if a.name ~= b.name then return a.name < b.name end
    return BY_ID[a.id].order < BY_ID[b.id].order
  end)
  feedCache, feedStamp, feedAt = out, stamp, GetTime()
  return out
end

-- Members with the most achievements: { { name, count, classFile }, ... }.
function ns.AchievementLeaders(n)
  local out = {}
  for _, m in ipairs(ns.GetRoster()) do
    local short = Ambiguate(m.name, "short")
    local c = ns.AchievementCount(short)
    if c > 0 then out[#out + 1] = { name = short, count = c, classFile = m.classFile } end
  end
  table.sort(out, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.name < b.name
  end)
  while n and #out > n do table.remove(out) end
  return out
end

-- The achievements a member is closest to earning (started, not earned, not
-- secret): { { id, name, progress, goal } }, closest first, at most n.
function ns.NearlyDone(name, n)
  local mine, out = ns.MemberAchievements(name), {}
  for _, a in ipairs(LIST) do
    local e = mine[a.id]
    local goal = tonumber(a.goal) or 1
    if goal > 1 and not a.secret and e and not e.t and (e.progress or 0) > 0 and e.progress < goal then
      out[#out + 1] = { id = a.id, name = a.name, progress = e.progress, goal = goal }
    end
  end
  table.sort(out, function(x, y)
    local rx, ry = x.progress / x.goal, y.progress / y.goal
    if rx ~= ry then return rx > ry end
    return x.id < y.id
  end)
  while #out > (n or 3) do table.remove(out) end
  return out
end

-- How many members have each achievement: id -> count. Built once per change.
local holdersCache, holdersStamp
local function holderCounts()
  local stamp = freshness() .. ":" .. (GetNumGuildMembers() or 0)
  if holdersCache and holdersStamp == stamp then return holdersCache end
  local counts = {}
  for _, m in ipairs(ns.GetRoster()) do
    for id, e in pairs(ns.MemberAchievements(Ambiguate(m.name, "short"))) do
      if e.t then counts[id] = (counts[id] or 0) + 1 end
    end
  end
  holdersCache, holdersStamp = counts, stamp
  return counts
end

-- Compare two members' achievements: how many both have, only a has, only b has.
function ns.CompareAchievements(a, b)
  local ea, eb = ns.MemberAchievements(a), ns.MemberAchievements(b)
  local both, onlyA, onlyB = 0, 0, 0
  for _, def in ipairs(LIST) do
    local ha, hb = ea[def.id] and ea[def.id].t ~= nil, eb[def.id] and eb[def.id].t ~= nil
    if ha and hb then both = both + 1 elseif ha then onlyA = onlyA + 1 elseif hb then onlyB = onlyB + 1 end
  end
  return both, onlyA, onlyB
end

-- An achievement and someone's progress as one line for chat:
-- "[Warcrest] Rampage: 4 / 5" or "[Warcrest] Rampage: earned Dec 3".
function ns.AchievementShareText(id, name)
  local a = BY_ID[id]
  if not a then return nil end
  local e = ns.MemberAchievements(name or UnitName("player"))[id]
  local state
  if e and e.t then
    state = e.t > 0 and ns.TF("earned %s", date("%b %d", e.t)) or ns.T("earned")
  elseif a.goal > 1 then
    state = ("%d / %d"):format(math.min(e and e.progress or 0, a.goal), a.goal)
  else
    state = ns.T("not yet")
  end
  return ("[%s] %s: %s"):format(ns.BRAND or "Warcrest", ns.T(a.name), state)
end

-- Achievement alerts from friends only (/wc achfriends): yourself, your
-- buddy, and guildmates you've grouped with this week. Otherwise everyone.
function ns.AchievementFromFriend(name)
  if not ns.db.achFriendsOnly or ns.IsMe(name) then return true end
  local pair = ns.BuddyOf and ns.BuddyOf(UnitName("player"))
  if pair and ns.Key(pair.partner) == ns.Key(name) then return true end
  if ns.GroupedTogether then
    local fromT = ns.WeekRange(0)
    if ns.GroupedTogether(UnitName("player"), name, fromT, GetServerTime() + 1) > 0 then return true end
  end
  return false
end

-- Find achievements by a word in their name or what they ask for (in your
-- language): { ids }, in the list's order.
function ns.FindAchievements(word)
  word = strtrim(tostring(word or "")):lower()
  local out = {}
  if word == "" then return out end
  for _, a in ipairs(LIST) do
    if not a.secret and (ns.T(a.name):lower():find(word, 1, true) or ns.T(a.desc):lower():find(word, 1, true)
        or (a.title and ns.T(a.title):lower():find(word, 1, true))) then
      out[#out + 1] = a.id
    end
  end
  return out
end

-- /wc ach word: the matches in chat, with your progress.
function ns.SearchAchievements(word)
  local found = ns.FindAchievements(word)
  if #found == 0 then ns.Say(ns.TF("No achievement matches \"%s\".", strtrim(word or ""))) return found end
  ns.Say(ns.TP(#found, "1 achievement matches:", "%d achievements match:", #found))
  for i, id in ipairs(found) do
    if i > 8 then print("  " .. ns.TF("...and %d more.", #found - 8)) break end
    local a = BY_ID[id]
    print("  " .. ns.AchievementShareText(id):gsub("^%[.-%] ", "") .. "  |cff8b95a7" .. ns.T(a.desc) .. "|r")
  end
  return found
end

-- Shift-click an achievement: its line goes in the chat box (nothing is sent).
function ns.ShareAchievement(id, name)
  return ns.ShareToChatBox(ns.AchievementShareText(id, name), "ach", id)
end

-- How many titles a member has earned.
function ns.TitleCount(name)
  local n = 0
  for id, e in pairs(ns.MemberAchievements(name)) do
    if e.t and BY_ID[id] and BY_ID[id].title then n = n + 1 end
  end
  return n
end

-- How many members have an achievement, and how many members there are.
function ns.AchievementHolders(id)
  return holderCounts()[id] or 0, #ns.GetRoster()
end

-- Rare: earned by under 5% of a guild of 20 or more.
function ns.IsRareAchievement(id)
  local have, members = ns.AchievementHolders(id)
  return members >= 20 and have > 0 and have / members < 0.05
end

-- A member's showcase: their rarest achievements in the guild (fewest holders
-- first, then the newest): { { id, name, holders }, ... }, at most n. Worked out
-- from what the guild already shares, so nothing new is sent.
function ns.RarestAchievements(name, n)
  local counts, out = holderCounts(), {}
  for id, e in pairs(ns.MemberAchievements(name)) do
    local a = BY_ID[id]
    if e.t and a then out[#out + 1] = { id = id, name = a.name, holders = counts[id] or 1, t = e.t } end
  end
  table.sort(out, function(x, y)
    if x.holders ~= y.holders then return x.holders < y.holders end
    if x.t ~= y.t then return x.t > y.t end
    return x.id < y.id
  end)
  while #out > (n or 3) do table.remove(out) end
  return out
end

------------------------------------------------------------------------
-- Titles
------------------------------------------------------------------------
-- Each member's latest title choice: key -> achievement id ("" for none).
-- Rebuilt only when a title changes; looked up for every chat line.
local chosen, chosenStamp
local function titleChoices()
  local stamp = ns.LedgerStamp("TI")
  if chosen and chosenStamp == stamp then return chosen end
  chosen, chosenStamp = {}, stamp
  for _, e in ipairs(ns.LedgerEntries("TI")) do chosen[ns.Key(e.a)] = e.title end -- oldest first: the latest wins
  return chosen
end

-- The title a member chose (the achievement's id), if they've earned it.
function ns.TitleOf(name)
  local id = titleChoices()[ns.Key(name)]
  local a = id and BY_ID[id]
  if a and a.title and ns.HasAchievement(name, id) then return a.title, id end
end

-- "Lyra the Avenger", or just "Lyra".
function ns.TitledName(name)
  local short = Ambiguate(name, "short")
  local title = ns.TitleOf(short)
  return title and (short .. " " .. title) or short
end

-- /wc flex: an emote everyone nearby sees, with or without Warcrest.
local lastFlex = 0
function ns.FlexTitle()
  local title = ns.TitleOf(UnitName("player"))
  if not title then
    ns.Say(ns.T("You haven't picked a title yet. Choose one in My Character > Achievements > Titles."))
    return
  end
  if GetTime() - lastFlex < 10 then return end
  lastFlex = GetTime()
  ns.SendChat(ns.TF("shows off the title %s.", "\"" .. ns.T(title) .. "\""), "EMOTE")
end

-- A guildmate with Warcrest logged in: if they wear a title, say so (once
-- every half hour per member, so a /reload doesn't announce them again).
local helloSeen = {}
function ns.OnGuildmateHello(sender)
  if not sender or ns.IsMe(sender) or ns.db.titleLogins == false then return end
  local k = ns.Key(sender)
  if helloSeen[k] and GetTime() - helloSeen[k] < 1800 then return end
  helloSeen[k] = GetTime()
  C_Timer.After(8, function() -- their title choice reaches the ledger first
    if not ns.Member(sender) then return end
    local title = ns.TitleOf(sender)
    if not title then return end
    local text = ns.TF("%s is online.", Ambiguate(sender, "short") .. " " .. ns.T(title))
    ns.Notify(ns.COLOR .. text .. "|r", nil, nil, nil, "achievement", ns.T("Guildmate online"))
  end)
end

-- Every title, who has earned it and who wears it: rarest first, then the
-- ones nobody has yet. Secret titles only once someone has earned them.
local wall, wallStamp
function ns.TitleWall()
  local stamp = ns.LedgerVersion() .. "/" .. historyVersion .. "/" .. (GetNumGuildMembers() or 0)
  if wall and wallStamp == stamp then return wall end
  local roster = ns.GetRoster()
  local rows = {}
  for _, a in ipairs(LIST) do
    if a.title then
      local holders, wearers = {}, {}
      for _, m in ipairs(roster) do
        local e = ns.MemberAchievements(m.name)[a.id]
        if e and e.t then
          holders[#holders + 1] = m.name
          local _, id = ns.TitleOf(m.name)
          if id == a.id then wearers[#wearers + 1] = Ambiguate(m.name, "short") end
        end
      end
      if not a.secret or #holders > 0 then
        table.sort(wearers)
        rows[#rows + 1] = { id = a.id, title = a.title, achievement = a, holders = holders, wearers = wearers }
      end
    end
  end
  table.sort(rows, function(x, y)
    local hx, hy = #x.holders, #y.holders
    if (hx > 0) ~= (hy > 0) then return hx > 0 end
    if hx ~= hy then return hx < hy end
    return x.title < y.title
  end)
  wall, wallStamp = rows, stamp
  return rows
end

-- Pick your title (an achievement id), or "" for none.
function ns.SetTitle(id)
  id = id or ""
  if id ~= "" and not (BY_ID[id] and BY_ID[id].title and ns.HasAchievement(UnitName("player"), id)) then
    ns.Say("You haven't earned that title yet.")
    return
  end
  local _, current = ns.TitleOf(UnitName("player"))
  if (current or "") == id then return end
  return ns.LedgerAdd("TI", { title = id })
end

------------------------------------------------------------------------
-- Keeping up to date, and announcing new achievements
------------------------------------------------------------------------
local pending = false
local ready = false -- the first look after login only notes what's already earned

local postLater -- (below)

local function wanted()
  local c, show = ns.cfg, ns.db.show
  return c and c.enabled and c.types.achievement and show.achievement
end

-- Working everyone's achievements out again takes a moment in a big guild, so
-- it's done a few dozen members at a time instead of all in one frame. It's
-- only for announcing what's new: what each member had earned the last time
-- it looked is kept, and anything earned since is announced.
local CHUNK = 40
local run = 0          -- which recheck is current (a newer one stops an older one)
local seenEarned = {}  -- key -> { id -> true }, as of the last look

-- Your own new achievements, posted in guild chat (if the guild and you want
-- that), a moment after they're earned so several earned at once share a line.
local toPost = {}
local function postNow()
  local list = toPost
  toPost = {}
  if #list == 0 or not IsInGuild() then return end
  local c, show = ns.cfg, ns.db.show
  if not (c and c.enabled and c.types.achievement_chat and show.achievement_chat) then return end
  ns.db.postedAch = ns.db.postedAch or {}
  local names, titles = {}, {}
  for _, a in ipairs(list) do
    if not ns.db.postedAch[a.id] then
      ns.db.postedAch[a.id] = true
      names[#names + 1] = ns.T(a.name)
      if a.title then titles[#titles + 1] = ns.T(a.title) end
    end
  end
  if #names == 0 then return end
  local me = UnitName("player")
  local what = #names == 1 and names[1]
    or ns.TF("%s and %s", table.concat(names, ", ", 1, #names - 1), names[#names])
  local text = ns.TF("[%s] %s earned %s!", ns.BRAND or "Warcrest", me, what)
  if #titles > 0 then text = text .. " " .. ns.TF("New title: %s %s.", me, titles[#titles]) end
  ns.SendChat(text, "GUILD")
end
postLater = function(a)
  toPost[#toPost + 1] = a
  if #toPost == 1 then C_Timer.After(2, postNow) end
end

local function recheck()
  pending = false
  run = run + 1
  local mine = run
  local roster = ns.GetRoster()
  local now = GetServerTime()
  local i = 0
  local function step()
    if mine ~= run then return end
    for _ = 1, CHUNK do
      i = i + 1
      local m = roster[i]
      if not m then break end
      local short = Ambiguate(m.name, "short")
      local k = ns.Key(short)
      local was = seenEarned[k]
      local is = ns.MemberAchievements(short)
      local now_ = {}
      for _, a in ipairs(LIST) do
        local e = is[a.id]
        if e.t then
          now_[a.id] = true
          if ready and was and not was[a.id] and e.t > 0 and now - e.t <= ANNOUNCE_WITHIN then
            if wanted() and ns.AchievementFromFriend(short) then
              local text = ns.TF("%s earned %s!", short, ns.T(a.name))
              if a.title then text = text .. " " .. ns.TF("New title: %s %s.", short, ns.T(a.title)) end
              ns.Notify(ns.COLOR .. text .. "|r", ns.COLOR .. text .. "|r", nil, nil, "achievement", nil, short)
            end
            if ns.IsMe(short) then postLater(a) end
          end
        end
      end
      seenEarned[k] = now_
    end
    if roster[i + 1] then C_Timer.After(0.01, step) return end
    if #roster > 0 then ready = true end
    if ns.RecordMyAchievements then ns.RecordMyAchievements() end
    if ns.RestoreAchievementsLater then ns.RestoreAchievementsLater() end
    if ns.RefreshPanel then ns.RefreshPanel() end
    if ns.RefreshPlayerCard then ns.RefreshPlayerCard() end
  end
  step()
end

-- Record your achievements with the guild (a few at a time), so they're kept
-- by everyone's addon and not only in this computer's saved data.
local recording = false
local RECORD_MAX = 150 -- characters of "id.when" pairs per entry, to fit one message
function ns.RecordMyAchievements()
  if recording or not IsInGuild() then return end
  local me = UnitName("player")
  local have = guildRecorded()[ns.Key(me)] or {}
  -- Several to an entry, so earning a lot at once doesn't fill the record.
  local todo, parts, len = {}, {}, 0
  for _, a in ipairs(LIST) do
    local e = ns.MemberAchievements(me)[a.id]
    if e and e.t and not have[a.id] then
      local item = a.id .. "." .. math.floor(e.t)
      if len + #item + 1 > RECORD_MAX then
        todo[#todo + 1] = table.concat(parts, ",")
        parts, len = {}, 0
      end
      parts[#parts + 1] = item
      len = len + #item + 1
    end
  end
  if #parts > 0 then todo[#todo + 1] = table.concat(parts, ",") end
  if #todo == 0 then return end
  recording = true
  local i = 0
  local function nextOne()
    i = i + 1
    local list = todo[i]
    if not list then
      recording = false
      ns.RecordMyAchievements() -- anything earned while these were going out
      return
    end
    ns.LedgerAdd("AB", { list = list })
    C_Timer.After(1.5, nextOne)
  end
  nextOne()
end

-- Put back achievements guildmates have lost. Your addon remembers what every
-- guildmate has earned; anything it remembers that isn't in the guild's record
-- yet is added to it. From an officer that's enough; from anyone else, two
-- different guildmates have to agree before it counts (so nobody can hand out
-- achievements on their own). A few at a time, and everyone starts at a
-- different moment so it isn't all sent at once.
local restoring, restoreQueued = false, false
local LIST_MAX = 150    -- characters of "id.when" pairs per entry, to fit one message
local MEMBER_MAX = 12   -- entries a member sends per session (officers aren't limited)
local memberSent = 0
function ns.RestoreGuildAchievements()
  if restoring or not IsInGuild() then return end
  local officer = ns.IsAddonOfficer()
  if not officer and memberSent >= MEMBER_MAX then return end
  local me = ns.Key(UnitName("player"))
  guildRecorded()
  local todo = {}
  for k, mine in pairs(ns.db.achievements) do
    local member = ns.Member(k)
    if member and k ~= me then
      local have = guildRecorded()[k] or {}
      local parts, len = {}, 0
      for id, t in pairs(mine) do
        if BY_ID[id] and not have[id] and BY_ID[id].stat ~= "others"
            and (officer or not aeVouchedByMe[k .. "\0" .. id]) then
          local item = id .. "." .. math.floor(tonumber(t) or 0)
          if len + #item + 1 > LIST_MAX then
            todo[#todo + 1] = { k, table.concat(parts, ","), member.name }
            parts, len = {}, 0
          end
          parts[#parts + 1] = item
          len = len + #item + 1
        end
      end
      if #parts > 0 then todo[#todo + 1] = { k, table.concat(parts, ","), member.name } end
    end
  end
  if #todo == 0 then return end
  restoring = true
  local i = 0
  local function nextOne()
    i = i + 1
    local t = todo[i]
    if not t or (not officer and memberSent >= MEMBER_MAX) then restoring = false return end
    -- Someone else may have put these back in the meantime.
    local have = guildRecorded()[t[1]] or {}
    local missing = false
    for id in t[2]:gmatch("([%w_]+)%.") do
      if not have[id] and (officer or not aeVouchedByMe[t[1] .. "\0" .. id]) then missing = true break end
    end
    if missing then
      ns.LedgerAdd(officer and "AG" or "AW", { who = Ambiguate(t[3], "short"), list = t[2] })
      if not officer then memberSent = memberSent + 1 end
      C_Timer.After(2, nextOne)
    else
      nextOne()
    end
  end
  nextOne()
end

function ns.RestoreAchievementsLater()
  if restoreQueued or restoring then return end
  restoreQueued = true
  -- Officers go first; members follow later, by which time most is usually back.
  local wait = ns.IsAddonOfficer() and (30 + math.random(0, 90)) or (150 + math.random(0, 300))
  C_Timer.After(wait, function()
    restoreQueued = false
    ns.RestoreGuildAchievements()
  end)
end

-- A look over the whole guild costs more the bigger the guild, and the
-- history changes many times a second while it syncs: look a moment after
-- things settle, and in a big guild at most every so often (500 members:
-- every 25 seconds; a small guild: at once).
local SETTLE = 1
local lastCheck = -60
local function changed()
  if pending then return end
  pending = true
  local gap = math.min(30, #ns.GetRoster() * 0.05)
  local wait = math.max(SETTLE, lastCheck + gap - GetTime())
  C_Timer.After(wait, function()
    lastCheck = GetTime()
    recheck()
  end)
end

local previousHook = ns.OnHistoryChanged
function ns.OnHistoryChanged()
  historyVersion = historyVersion + 1
  changed()
  if previousHook then previousHook() end
end
ns.OnLedgerChanged(changed)
ns.AchievementsChanged = changed -- (the crafters directory changed)
ns.OnLevelsChanged = changed -- someone levelled up (Max Level)
table.insert(ns.OnGuildReady, changed)
-- Until the roster has loaded once, keep looking (that first look is the baseline).
ns.OnEvent("GUILD_ROSTER_UPDATE", function() if not ready then changed() end end)

------------------------------------------------------------------------
-- /warcrest check: why an achievement has or hasn't counted
------------------------------------------------------------------------
function ns.AchievementCheck(name)
  name = Ambiguate(name or UnitName("player"), "short")
  local k = ns.Key(name)
  local function line(text) print("  " .. text) end
  ns.Say(("Achievement check for %s (version %s):"):format(name, ns.version or "?"))
  local blows, assists, hidden, greys = 0, 0, 0, {}
  local latest
  for _, kill in ipairs(ns.db.killLog or {}) do
    local mine = false
    for _, n in ipairs(kill.killers or {}) do if ns.Key(n) == k then mine = true end end
    if mine then
      latest = latest or kill
      if ns.KillHidden(kill) then
        hidden = hidden + 1
        if #greys < 3 then greys[#greys + 1] = kill end
      elseif ns.Key(ns.KillingBlow(kill)) == k then
        blows = blows + 1
      else
        assists = assists + 1
      end
    end
  end
  line(("Kills in your log with %s: %d killing blow%s, %d assist%s, %d not counted (no honor)."):format(name,
    blows, blows == 1 and "" or "s", assists, assists == 1 and "" or "s", hidden))
  for _, kill in ipairs(greys) do
    local m = ns.Member(name)
    line(("  Not counted: %s (level %s), %s; %s is level %s now; honor reported: %s."):format(kill.victim,
      tostring(kill.level or "?"), ns.Date("%b %d %H:%M", kill.t), name, tostring(m and m.level or "?"), tostring(kill.honor)))
  end
  if latest then
    line(("Latest kill: %s at %s, by %s."):format(latest.victim, ns.Date("%H:%M %b %d", latest.t),
      table.concat(latest.killers or {}, ", ")))
  end
  if ns.IsMe(name) then
    local r = ns.lastReport
    if r then
      line(("Your last kill this session: %s (level %s, you %s) at %s: %s."):format(r.victim, tostring(r.level or "?"),
        tostring(r.mine or "?"), ns.Date("%H:%M", r.at), r.honor and "honorable, sent to the guild" or "grey, not sent"))
    else
      line("No kill seen yet this session.")
    end
    local heard = ns.lastOwnKillHeard
    line(heard and ("The guild got your last kill report (%s) at %s."):format(heard.victim, date("%H:%M:%S", heard.at))
      or "No kill report of yours has come back from the guild this session.")
    line(("Messages waiting to send: %d."):format(ns.QueueSize and ns.QueueSize() or 0))
  end
  local c, show = ns.cfg, ns.db.show
  line(("Achievement alerts: guild %s, you %s. Posting in guild chat: guild %s, you %s."):format(
    (c.enabled and c.types.achievement) and "on" or "off", show.achievement and "on" or "off",
    (c.enabled and c.types.achievement_chat) and "on" or "off", show.achievement_chat and "on" or "off"))
  local e = ns.MemberAchievements(name).kill1
  line(e and e.t and ("First Blood: earned %s."):format(e.t > 0 and ns.Date("%b %d %H:%M", e.t) or "")
    or "First Blood: not yet.")
  line(("Achievements earned: %d of %d. Recorded with the guild: %d."):format(ns.AchievementCount(name), #LIST,
    (function() local n = 0 for _ in pairs(guildRecorded()[k] or {}) do n = n + 1 end return n end)()))
  if #ns.loadErrors > 0 then line(("|cffff6060%d error%s this session; the first: %s|r"):format(#ns.loadErrors,
    #ns.loadErrors == 1 and "" or "s", ns.loadErrors[1])) end
end

