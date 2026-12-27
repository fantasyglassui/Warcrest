--[[
  Warcrest
  The help window: short answers about every part of Warcrest, by topic.
  Opened with /warcrest help, the ? in the guild window, or from the welcome.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local WIDTH, HEIGHT = 640, 560
local LIST_W = 170
local win
local current = 1

local function B(text) return UI.Code("accent") .. text .. "|r" end
local T, TF = ns.T, ns.TF
-- A paragraph that starts with a highlighted heading: "Heading: the rest."
local function P(head, body) return B(T(head)) .. " " .. T(body) end
-- A command and what it does.
local function CMD(cmd, what) return B(cmd) .. "  " .. T(what) end
local function join(list, sep) return table.concat(list, sep or "\n\n") end

local TOPICS = {
  { "Getting started", function()
    -- The guild's own rules first, when officers have written them.
    local rules = ns.GuildText and ns.GuildText("rules")
    local head = rules and (B(T("Guild rules:")) .. " " .. rules.text .. "\n" .. UI.Code("muted")
      .. TF("Written by %s on %s.", rules.by, ns.Date("%b %d, %Y", rules.t)) .. "|r\n\n") or ""
    return head .. join({
    T("Warcrest shares raids, DKP, kills and history between everyone in your guild who has it. There's nothing to set up for members: install it and it starts syncing."),
    TF("Open it with %s (or %s), the crest by your minimap, or Options > AddOns > Warcrest.", B("/warcrest"), B("/wc")),
    T("The more guildmates who have it, the better it works: only players with Warcrest share what they see. Guild > Who has Warcrest shows who has it."),
    T("Click any guild member's name, almost anywhere, to open their player card."),
    TF("New here? %s opens a short checklist that ticks itself off as you go: sign up for a raid, fill in your profile, share your recipes and pick a title.", B("/warcrest start")),
    TF("Officers: the guild setup (%s) sets who manages Warcrest, whether the guild uses DKP, and the guild's alerts.", B("/warcrest setup")),
    TF("Officers: %s writes the guild rules (shown here and with /warcrest rules), and %s a welcome message new members see once on Home.",
      B("/warcrest rules set ..."), B("/warcrest welcome set ...")),
  }) end },
  { "Raids and sign-ups", function() return join({
    P("Signing up:", "pick a raid in Raids, choose Tank, Healer or DPS, then Accept, Tentative or Decline. You can change your answer any time."),
    P("Reminders:", "you're reminded before raids you signed up for. Officers are warned when a raid is short of tanks or healers."),
    P("Raids > Calendar:", "the month's raids (gold), raid nights held (green), bosses killed and guild events. Click a raid or an event to open it."),
    P("Progress:", "the bosses the guild has killed in each raid, with first kills. A kill counts when 5 or more guild members, at least half the raid, kill a raid boss. The first kill of each boss is announced."),
    P("Plan:", "officers put the sign-ups into groups 1 to 8 or on the bench, by clicking a name and then a group, or with Auto-fill (tanks in group 1, a healer in each group). Everyone can see the plan. At raid time, Invite sign-ups invites only the planned groups, and Arrange raid moves everyone into their group (raid leader or assistant)."),
    P("Raid night recap:", "when an officer clicks End raid, the whole guild gets a summary in chat: the bosses killed, the loot and who won it, how many attended, and the DKP you earned. /warcrest raidrecap shows the last one again."),
    P("Officers:", "New raid schedules one. Start raid on raid night records who's there (and gives DKP, if the guild uses it). Invite sign-ups invites everyone who accepted."),
    P("Wipes and kill times:", "every boss pull in a guild raid is recorded, kill or wipe. Progress shows the wipes and the best kill time for each boss, and the raid hears when it beats its best."),
    P("Attunements:", "the Attunements button on Progress shows who's attuned for Molten Core, Onyxia, Blackwing Lair and Naxxramas, and who has the Upper Blackrock Spire and Scholomance keys. Sign-ups who aren't attuned are flagged."),
    P("Assignments:", "officers write who does what on each boss with the Assignments button on Progress, and can post it to raid chat. When the boss is pulled, you're told your job."),
  }) end },
  { "Loot council", function() return join({
    T("A way to hand out loot by vote instead of DKP, and it works whether or not the guild uses DKP."),
    B(T("Starting a vote:")) .. " " .. TF("an officer in the raid opens %s (or the Loot council button in Raids > Wishlist), Shift-clicks the item in, and clicks Start vote.", B("/warcrest council")),
    P("Everyone in the raid:", "a small window asks Need, Greed or Pass. You can change your answer until time runs out."),
    P("Officers:", "see everyone who said Need or Greed, with their wishlist, raid attendance, items won lately and DKP, and click a name to vote. The officer who started it awards the item; it's recorded in the loot history, free of charge."),
  }) end },
  { "DKP and loot", function()
    if not ns.UsesDKP() then
      return T("Your guild doesn't use DKP, so DKP standings and loot auctions are hidden. Officers can turn DKP on in Settings > Alerts (Use DKP for loot).")
    end
    return join({
      P("Earning DKP:", "for being on time, each hour of a raid night and each boss killed, as your officers set it. Alts share their main's DKP."),
      P("Auctions:", "when an officer auctions an item, a window opens for everyone in the raid. Type a bid and click Bid. If nobody bids, there's a free roll."),
      P("Your DKP:", "Raids > Loot shows your total, and All changes every change. Click a name in the standings for their player card."),
      P("Officers:", "award or remove DKP, run auctions, set decay, and start a new season in Raids > Loot. Any change can be undone."),
    })
  end },
  { "Wishlists", function() return join({
    TF("Mark the loot you're after in Raids > Wishlist: Shift-click an item into the box, pick %s (a big upgrade) or %s (nice to have), and click Add.", B(T("Need")), B(T("Want"))),
    T("Everyone sees the guild's wishlist. In my raid shows only the people in your raid right now."),
    T("When an item on your wishlist is auctioned, you're told in chat, and the auction window shows who wants it."),
    T("Click one of your items to switch Need and Want, or the X to remove it. Items you win are marked Won."),
  }) end },
  { "PvP and the Wanted list", function() return join({
    P("Kills:", "when a guild member kills an enemy player, the guild hears about it, and it goes in the shared kill log. Grey kills never count."),
    P("Top Head Hunters:", "the monthly leaderboard in PvP > Kills. The champion is announced on the 1st."),
    P("Streaks and revenge:", "the guild hears about kill streaks, when a big streak is ended, and when someone kills a guildmate's killer."),
    P("Wanted:", "enemy players who keep killing guild members. When anyone spots one, everyone is alerted and the spot is marked on the map."),
    P("Rival guilds:", "PvP > Guild wars shows the score against every enemy guild. Officers mark rivals: the guild is alerted when a group of them is seen, and the weekly recap says how the war went."),
    P("Bounties:", "off until an officer turns them on (Settings > Alerts > Bounties). Then officers can put a reward on an enemy player's head in PvP > Bounties, and the first guild member to kill them in 30 days claims it, paid in DKP if the guild uses it."),
    P("Calls for help:", "jumped in the open world? /warcrest sos (or Call for help on PvP > Kills, Ctrl-click the minimap button, or a key you bind) shows guildmates with Warcrest where you are. They click the banner to say they're coming, and earn rep when they get there. Never from or into a dungeon, raid or battleground."),
    P("Escorts:", "while levelling, /warcrest escort (or Guild > Levelling) asks guildmates at max level to come and see you through a dangerous zone."),
    P("Battles:", "kills and deaths close together in one zone make one battle. Everyone in it gets a short report, and PvP > Battles keeps them, with Copy for Discord and a timeline."),
    P("War campaigns:", "officers declare war on an enemy guild for a week, two weeks or a month (PvP > War campaigns). Every kill on them is a point for us, every guildmate they kill a point for them; they don't need Warcrest. There's a report each week, the top fighters, and a result. Fighting on the winning side earns the Victorious, and the top fighter of a won war earns the Warbringer."),
  }) end },
  { "Legacy: the guild's story", function() return join({
    T("Warcrest keeps a small summary of every month: kills, raid nights, bosses, first kills, rep, achievements and who did what. It only goes up, so it lasts after the kill and death logs have aged out. Nothing new is sent to anyone."),
    P("Chronicle:", "a chapter for every month, written from that summary, with a title from the month's biggest moment and its heroes. Being named a hero earns the Chronicled."),
    P("Wrapped:", "the guild's year in review, and yours, as big cards. It's on Home from December 15 to January 31; any time with /warcrest wrapped."),
    P("Seasons:", "three months each, from January 1, 2027. Four boards (Head Hunter, Raider, Loyal, Achiever) start fresh each season. Top a board for Season Champion; the recap is on Legacy > Seasons."),
    P("Renown:", "one level for the whole guild, from everything you do together. Levels unlock crest frames, an epithet under the guild's name, quick bar skins and a victory banner."),
  }) end },
  { "Achievements and titles", function() return join({
    T("Achievements shows what you've earned and your progress on the rest, for PvP, raids, bosses and loot. They come from the guild's shared history, so they count what you did before you installed Warcrest."),
    TF("Some achievements come with a %s. Click the Title button at the top right of Achievements to see every title and pick one you've earned. It shows after your name on your player card.", B(T("title"))),
    T("The Guild view shows what's been earned lately, the guild's goals and who has the most. Officers set goals for the week or month there, like killing 50 enemy players."),
    P("Guild rep:", "Standing with the guild, earned only by playing together: 10 for every 10 minutes grouped with a guildmate who has Warcrest, 100 for a raid night, 25 for a guild boss kill, 50 for a guild event, 5 for helping with a kill, 15 for a revenge kill and 25 for a crafting order you finish for a guildmate. Up to 1,000 a day. Nobody can give it out or take it away, and it never goes down. Friendly at 3,000, Honored at 9,000, Revered at 21,000 and Exalted at 42,000. It shows on Home, the Roster and player cards."),
  }) end },
  { "Polls and orders", function() return join({
    P("Polls:", "Guild > Events > Polls. Ask the guild a question with a few answers, and everyone with Warcrest votes. Officers can always start one; they can let members start them too (Settings > Alerts)."),
    P("Buddies:", "tick I'll be a buddy in Settings > General. When someone new joins, the volunteers who play at the most similar times are asked on Home; the first to say yes looks after them for two weeks, with twice the rep for playing together."),
    P("Crafting orders:", "find a recipe in Guild > Crafters (/warcrest craft), click it, pick a crafter and place an order, saying if you're bringing the materials. The crafter accepts, declines or marks it done, and you hear when it changes. Orders shows yours."),
  }) end },
  { "Alerts and settings", function() return join({
    P("Alerts:", "Settings > Alerts lists every alert. The Guild column is set by officers for everyone; the You column is just for you."),
    P("On screen:", "alerts drop in as a banner at the top of the screen, with a colour and icon for each kind. Click one to open what it's about, right-click to dismiss it, Shift-drag to move them. Settings > Alerts can switch to the game's raid warning text, or chat only."),
    P("Sounds:", "each kind of alert has its own sound. Settings > Sounds lets you pick another for any of them, from Warcrest's sounds, the game's, SharedMedia's or your own (put .ogg or .mp3 files in Interface\\AddOns\\WarcrestSounds and restart the game)."),
    P("Quiet mode:", "hold alerts in dungeons, raids or combat. Held alerts are listed in chat once you're out."),
    P("Language:", "Warcrest follows your game's language (English, German, French or Spanish). Pick another in Settings > General, then /reload."),
    P("The window:", "drag the bottom-right corner to make it bigger, or use the Size slider in Settings > General."),
  }) end },
  { "For officers", function() return join({
    P("Roster:", "notes, promote, demote and remove, invites and the Message of the Day. Warcrest can only do what your guild rank allows."),
    P("Officer log:", "promotions, joins, leaves and note changes, recorded while you're online."),
    P("Guild settings:", "which alerts the guild hears, who counts as an officer, and whether the guild uses DKP: Settings > Alerts, then Save for whole guild."),
    P("Who has Warcrest:", "who has Warcrest, who's out of date, and Check now to ask everyone online."),
    P("Inactive members:", "Officers > Officer log, Inactive, lists who hasn't logged in for 14, 30, 60 or 90 days, with their rank and last raid."),
    P("Recruits:", "Officers > Recruit: the shared list, trials with their checklist, Reply to whispers about joining, and the recruiting message."),
    P("Raids and loot:", "New raid in Raids; on raid night, Start raid, standby and DKP; Loot for awards, auctions, Big changes and the Alts window."),
    P("Promotions:", "set your rules with Promotion rules on the Roster, then pick Ready for promotion."),
    P("Guild texts:", "/wc welcome set and /wc rules set for new members; /wc quote pins a guild chat line to Home."),
    P("To-do and notes:", "Officers > To-do: a shared to-do list and private notes on members, only between officers."),
    P("Reliability:", "Officers > Reliability: who comes when they say yes, who doesn't answer, and who cancels at the last minute."),
    P("Bank needs:", "Guild > Bank > Needs: what the bank is short of. It shows on those items' tooltips for everyone."),
    P("Tactics and contests:", "write a tactic card for each boss in Raids > Tactics; start a contest in Guild > Contests."),
  }) end },
  { "Commands", function() return join({
    CMD("/warcrest  /wc", "open Warcrest"),
    B("/warcrest raids") .. ", " .. B("dkp") .. ", " .. B("kills") .. ", " .. B("wanted") .. ", " .. B("wishlist") .. ", " .. B("achievements") .. ", " .. B("events") .. ", " .. B("recruit") .. "  " .. T("open that page"),
    CMD("/warcrest card Name", "a guild member's player card"),
    CMD("/warcrest profile", "your profile: spec, when you play, birthday"),
    CMD("/warcrest profiles", "everyone's profiles, with item levels"),
    CMD("/warcrest craft [search]", "who in the guild can craft what"),
    CMD("/warcrest auction [item] [min bid]", "auction an item to your raid (officers)"),
    CMD("/warcrest council  /warcrest lc", "the loot council vote"),
    CMD("/warcrest calendar", "Raids > Calendar"),
    CMD("/warcrest raidrecap", "the last raid night's recap"),
    CMD("/warcrest attune", "who in the guild is attuned for each raid"),
    CMD("/warcrest assign", "raid assignments for each boss"),
    CMD("/warcrest polls", "guild polls"),
    CMD("/warcrest levelling", "guildmates online near your level, and a dungeon that suits you both"),
    CMD("/warcrest chars", "your characters: gold, bags, lockouts and cooldowns"),
    CMD("/warcrest tactics", "the guild's tactic card for each boss"),
    CMD("/warcrest nights", "each raid night as it happened: pulls, wipes, kills and loot"),
    CMD("/warcrest contests", "guild contests: most kills, or a fishing derby"),
    CMD("/warcrest bgs", "the guild's battleground record"),
    CMD("/warcrest wrapped", "the guild's year in review, and yours"),
    CMD("/warcrest chronicle", "the guild's history, a chapter a month"),
    CMD("/warcrest season", "this season's boards; /warcrest renown the guild's level"),
    CMD("/warcrest wars", "war campaigns on enemy guilds"),
    CMD("/warcrest newmember", "the welcome window for new members, with the rules"),
    CMD("/warcrest guilddiscord set link", "the guild's Discord invite, shown to new members (officers)"),
    CMD("/warcrest todo", "the officers' to-do list and notes (officers)"),
    CMD("/warcrest sos", "call guildmates for help where you are; /warcrest coming answers a call"),
    CMD("/warcrest pull 10", "a pull countdown for everyone in the raid with Warcrest (raid leader, assistants, officers); 0 cancels"),
    CMD("/warcrest ach word", "find achievements by name or what they ask for, with your progress"),
    CMD("/warcrest quiet weekdays", "quiet hours only on weekday nights, or every night again"),
    CMD("/warcrest wantedgap 5", "how long before the same Wanted player can alert you again: 1, 5 or 15 minutes"),
    CMD("/warcrest achfriends", "achievement alerts only from your buddy and guildmates you've grouped with this week, or from everyone"),
    CMD("/warcrest monday", "the calendar's weeks start on Monday, or on Sunday"),
    CMD("/warcrest clock", "times on a 12-hour or a 24-hour clock"),
    CMD("/warcrest size mine", "this character keeps its own window size (size shared to undo)"),
    CMD("/warcrest afk", "hold alerts while you're away from the keyboard (on), or not"),
    CMD("/warcrest wishtips", "guild wishlists on item tooltips, on or off"),
    CMD("/warcrest rules", "the guild rules, if your officers have written them"),
    CMD("/warcrest feed", "a small window with the guild's last ten kills; it stays open until you close it"),
    CMD("/warcrest quote", "the guild quotes; officers pin a guild chat line with /warcrest quote and its number"),
    CMD("/warcrest bring", "what you're short of for the next raid, and who in the guild makes it"),
    CMD("/warcrest escort", "while levelling, ask guildmates at max level to escort you"),
    CMD("/warcrest thanks Name [what for]", "thank a guildmate; it shows on their player card"),
    CMD("/warcrest stats", "your own numbers in chat: PvP, rep, raids, loot"),
    CMD("/warcrest last", "the last few alerts again, if a banner went by too fast"),
    CMD("/warcrest unmute", "right-click a banner about a guildmate to mute them for today; this brings them back"),
    CMD("/warcrest orders", "your crafting orders"),
    CMD("/warcrest talents", "everyone's talent builds and the guild's builds"),
    CMD("/warcrest bank", "what's in the guild bank, and asking for an item"),
    CMD("/warcrest flex", "show your title off to everyone nearby"),
    CMD("/warcrest inactive", "members who haven't logged in lately (officers)"),
    CMD("/warcrest recap", "last week's guild recap"),
    CMD("/warcrest quiet", "hold alerts during combat on or off"),
    CMD("/warcrest test", "show a test alert"),
    CMD("/warcrest sync", "fetch recent history from guildmates"),
    CMD("/warcrest minimap", "show or hide the minimap button"),
    CMD("/warcrest share", "a short message about Warcrest, to copy and send"),
    CMD("/warcrest invite", "invite guildmates to get Warcrest"),
    CMD("/warcrest start", "the Getting started checklist"),
    CMD("/warcrest access", "accessibility: text size, colours and alert banners"),
    CMD("/warcrest updates", "what's new"),
    CMD("/warcrest bosses", "the last raid bosses that died, and whether each counted"),
    CMD("/warcrest check [name]", "why achievements have or haven't counted (kills, honor, the guild record)"),
    CMD("/warcrest debug", "show error details (and boss checks) in chat"),
    CMD("/warcrest website", "the website: your guild's pages, guides and a contact form"),
    CMD("/warcrest discord", "the Warcrest Discord invite"),
    CMD("/warcrest report", "a bug report to copy into the Discord or the contact form"),
    CMD("/warcrest setup", "set Warcrest up for your guild (officers)"),
  }, "\n") end },
}

local function show(i)
  current = i
  for n, b in ipairs(win.topics) do UI.SetRowSelected(b, n == i) end
  win.heading:SetText(TOPICS[i][1])
  if win.checklist then win.checklist:SetShown(i == 1) end
  win.text:SetText(TOPICS[i][2]())
  win.scroll:SetVerticalScroll(0)
  win.content:SetHeight(math.max(1, win.text:GetStringHeight() + 20))
end

local function Build()
  win = UI.Window("WarcrestHelp", WIDTH, HEIGHT, "Warcrest help")
  local side = win:CreateTexture(nil, "BACKGROUND", nil, 1)
  side:SetPoint("TOPLEFT", 0, -29)
  side:SetPoint("BOTTOMLEFT")
  side:SetWidth(LIST_W)
  side:SetColorTexture(C.sidebar[1], C.sidebar[2], C.sidebar[3], 1)

  win.topics = {}
  for i, t in ipairs(TOPICS) do
    local b = CreateFrame("Button", nil, win)
    b:SetPoint("TOPLEFT", 0, -40 - (i - 1) * 28)
    b:SetSize(LIST_W, 28)
    UI.RowSelection(b)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.06)
    local label = UI.Label(b, t[1], "Body")
    label:SetPoint("LEFT", 16, 0)
    label:SetWidth(LIST_W - 24)
    label:SetWordWrap(false)
    b:SetScript("OnClick", function() show(i) end)
    win.topics[i] = b
  end

  -- The website and the Discord, to copy (the game can't open links).
  local function copyBox(text, bottom, title, tip)
    local box = UI.CopyBox(win, LIST_W - 24, text)
    box:SetPoint("BOTTOMLEFT", 12, bottom)
    UI.Tooltip(box, title, tip)
    return box
  end
  local links = UI.Label(win, "WEBSITE AND DISCORD", "Label")
  links:SetPoint("BOTTOMLEFT", 16, 76)
  links:SetWidth(LIST_W - 24)
  links:SetWordWrap(false)
  win.site = copyBox(ns.WEBSITE, 46, "Warcrest website",
    "Guides, every achievement, and a form to send bugs and ideas to the developer. Click, then press Ctrl+C to copy the address.")
  win.discord = copyBox(ns.DISCORD, 16, "Warcrest Discord",
    "Help with setting it up, news about new versions, and other guilds using Warcrest. Click, then press Ctrl+C to copy the invite.")
  win.share = UI.Button(win, "Share Warcrest", LIST_W - 24)
  win.share:SetHeight(22)
  win.share:SetPoint("BOTTOMLEFT", 12, 102)
  win.share:SetScript("OnClick", function() ns.ShowShare() end)
  UI.Tooltip(win.share, "Share Warcrest", "Opens a short message about Warcrest to copy and send to a friend or another guild.")
  -- 6.0: the walk around the new window, and what's new.
  win.around = UI.Button(win, "Show me around", LIST_W - 24, "primary")
  win.around:SetHeight(22)
  win.around:SetPoint("BOTTOMLEFT", 12, 158)
  win.around:SetScript("OnClick", function() win:Hide(); ns.StartTour() end)
  UI.Tooltip(win.around, "Show me around", "A short tour of the window: each place in the menu and what lives there.")
  win.news = UI.Button(win, "What's new", LIST_W - 24)
  win.news:SetHeight(22)
  win.news:SetPoint("BOTTOMLEFT", 12, 130)
  win.news:SetScript("OnClick", function() if ns.ShowUpdates then ns.ShowUpdates() end end)
  UI.Tooltip(win.news, "What's new", "What changed in the latest versions of Warcrest.")

  win.heading = UI.Label(win, "", "Title")
  win.heading:SetPoint("TOPLEFT", LIST_W + 24, -44)
  -- On Getting started: the checklist.
  win.checklist = UI.Button(win, "Open the checklist", 150, "primary")
  win.checklist:SetHeight(26)
  win.checklist:SetPoint("TOPRIGHT", -24, -42)
  win.checklist:SetScript("OnClick", function() win:Hide(); ns.ShowGettingStarted() end)
  local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", LIST_W + 24, -80)
  sf:SetSize(WIDTH - LIST_W - 24 - 30, HEIGHT - 80 - 20)
  UI.SkinScrollBar(sf)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(WIDTH - LIST_W - 24 - 34, 1)
  sf:SetScrollChild(content)
  win.text = UI.Label(content, "", "Body")
  win.text:SetPoint("TOPLEFT")
  win.text:SetWidth(WIDTH - LIST_W - 24 - 40)
  win.text:SetSpacing(4)
  win.scroll, win.content = sf, content
end

-- Open the help, on a topic (its number or its title) if given.
-- copy: "discord" (or true, for the website) selects that address, ready to copy.
function ns.ShowHelp(topic, copy)
  if not win then Build() end
  local i = tonumber(topic) or current
  if type(topic) == "string" then
    for n, t in ipairs(TOPICS) do if t[1]:lower():find(topic:lower(), 1, true) then i = n break end end
  end
  show(i)
  win:Show()
  local box = copy == "discord" and win.discord or (copy and win.site)
  if box then box:SetFocus(); box:HighlightText() end
end
