-- Shared diagnostics for /warcrest report, and bulk replies (history,
-- ledger catch-up) fed into the send queue a little at a time, in order,
-- so a big reply never overfills it.
local _, ns = ...
local issues, jobs = {}, {}
local MAX_JOBS, MAX_ROWS, MAX_AGE = 8, 25000, 7200
local unpack = unpack
function ns.RecordIssue(reason)
  reason = tostring(reason)
  if not issues[reason] then issues[reason] = 0 end
  issues[reason] = issues[reason] + 1
end
function ns.ReliabilityStats()
  local copy = {}; for k,v in pairs(issues) do copy[k]=v end
  return copy, #jobs
end
function ns.Finite(v)
  return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
-- Snapshot the rows, enqueue gradually, preserve FIFO order within each job.
-- A job is not a delivery acknowledgement; periodic reconciliation remains necessary.
function ns.QueueBatch(target, rows)
  if #jobs >= MAX_JOBS or #rows > MAX_ROWS then
    ns.RecordIssue("bulk job rejected"); return false
  end
  -- Avoid repeatedly enqueuing an already-active history response.
  if rows[#rows] and rows[#rows][1] == "HE" then
    for _, j in ipairs(jobs) do
      if j.target == target and j.history then return false end
    end
  end
  jobs[#jobs+1]={history=rows[#rows] and rows[#rows][1] == "HE", target=target, rows=rows, next=1, at=GetTime(), guild=GetGuildInfo("player")}
  return true
end
function ns.PumpBulkJobs()
  local budget=24
  while budget>0 and #jobs>0 and ns.BulkCapacity()>0 do
    local j=jobs[1]
    if ns.GuildChanged(j.guild) or not IsInGuild() or GetTime()-j.at>MAX_AGE then
      ns.RecordIssue("bulk job expired or guild changed"); table.remove(jobs,1)
    elseif j.next>#j.rows then table.remove(jobs,1)
    else
      if not ns.QueueTo(j.target, unpack(j.rows[j.next])) then return end
      j.rows[j.next]=false; j.next=j.next+1; budget=budget-1
    end
  end
end
ns.OnLoad(function() C_Timer.NewTicker(0.5, function() ns.SafeCall("bulk producer",ns.PumpBulkJobs) end) end)
