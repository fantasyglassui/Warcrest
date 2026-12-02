--[[
  Warcrest
  Looking after Warcrest's saved data (WarcrestDB).

  The game writes saved data when you log out. Two things are done here so
  your history is never lost:

    - Before the game writes it, anything it can't save is taken out. (Newer
      game clients have "secret" values, like some names in instances, that
      can't be written to saved data; one of those could stop the whole save.)

    - A small second record (WarcrestState) notes how much history there was.
      If Warcrest starts and its data is gone though there was some last time
      (the game didn't keep it), you're told, and your addon asks the guild
      for everything it can send back: the guild record (raids, DKP, sign-ups,
      achievements) comes back from officers, and up to 60 days of kills and
      deaths from any guildmate.
]]

local _, ns = ...

local function count(t)
  local n = 0
  if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
  return n
end

-- How much history there is right now.
local function sizes(db)
  return { kills = count(db.killLog), deaths = count(db.deathLog), ledger = count(db.ledger),
    achievements = count(db.achievements) }
end

ns.OnLoad(function()
  for _, key in ipairs({"ledger","killLog","deathLog","achievements","wipes","audit"}) do
    if ns.db[key] ~= nil and type(ns.db[key]) ~= "table" then
      ns.db.devDataQuarantine = type(ns.db.devDataQuarantine) == "table" and ns.db.devDataQuarantine or {}
      ns.db.devDataQuarantine[key] = ns.db[key]; ns.db[key] = {}
      ns.RecordIssue("invalid saved table quarantined")
    end
  end
  local last = type(WarcrestState) == "table" and WarcrestState or nil
  local now = sizes(ns.db)
  local function prior(key) return last and tonumber(last[key]) or 0 end
  local had = prior("kills") + prior("deaths") + prior("ledger")
  local has = now.kills + now.deaths + now.ledger
  if had > 0 and has == 0 then
    -- The saved data didn't come back.
    ns.db.lostDataAt = time()
    ns.dataWasLost = true
    C_Timer.After(12, function()
      ns.Say("Warcrest's saved history didn't load this time (the game didn't keep it). "
        .. "Asking your guild to send it back; it fills in over the next few minutes.")
      if ns.RequestHistory then ns.RequestHistory(false, true) end
      if ns.RequestLedger then ns.RequestLedger() end
    end)
  elseif last and not ns.isNewInstall and (now.kills < prior("kills") or now.deaths < prior("deaths") or now.ledger < prior("ledger")) then
    -- A wipe or season compaction can legitimately reduce counts. Report, do not restore automatically.
    ns.RecordIssue("saved history count decreased; verify wipe or compaction")
  end
end)

-- Take out anything the game can't write (secret values, functions), so the save never fails.
local function clean(root)
  local active, done = {}, {}
  local function visit(t)
    active[t] = true
    for k,v in pairs(t) do
      local kt, vt = type(k), type(v)
      local bad = (issecretvalue and (issecretvalue(k) or issecretvalue(v)))
        or (kt ~= "string" and kt ~= "number" and kt ~= "boolean")
        or (vt ~= "string" and vt ~= "number" and vt ~= "boolean" and vt ~= "table")
        or (vt == "number" and not ns.Finite(v))
      if bad or (vt == "table" and active[v]) then
        t[k]=nil; ns.RecordIssue("unsavable data removed")
      elseif vt=="table" and not done[v] then visit(v) end
    end
    active[t]=nil; done[t]=true
  end
  visit(root)
end
ns.CleanSavedData = clean

ns.OnEvent("PLAYER_LOGOUT", function()
  if not ns.db then return end
  ns.SafeCall("saved data sanitation", clean, ns.db)
  local s = sizes(ns.db)
  s.savedAt, s.version = time(), ns.version
  WarcrestState = s
end)
