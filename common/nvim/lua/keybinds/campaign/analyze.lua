local util = require "keybinds.campaign.util"
local parse = require "keybinds.campaign.parse"
local state = require "keybinds.campaign.state"
local month_index, add = util.month_index, util.add
local parse_items, build_tree = parse.parse_items, parse.build_tree
local find_campaign, campaign_groups, parse_day = parse.find_campaign, parse.campaign_groups, parse.parse_day

local function analyze(src, first, last)
  local lines = vim.api.nvim_buf_get_lines(src, 0, -1, false)
  last = math.min(last, #lines)
  local tab = vim.bo[src].tabstop
  local days, fenced = {}, false
  for lnum = first, last do
    local line = lines[lnum]
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced then
      local d, m, y = line:match "^#+%s+(%d%d?)%-(%a+)%-(%d%d%d%d)"
      local mi = m and month_index[m:sub(1, 3):lower()]
      if mi then
        days[#days + 1] = {
          lnum = lnum,
          date = ("%s-%s-%s"):format(d, m, y),
          ts = os.time { year = tonumber(y), month = mi, day = tonumber(d), hour = 12 },
          errors = {},
          groups = {},
          order = {},
        }
      end
    end
  end
  local seen = {}
  for i, day in ipairs(days) do
    local ymd = os.date("%Y-%m-%d", day.ts)
    if seen[ymd] then
      add(day, day.lnum, ("duplicate header for this date (first at L%d)"):format(seen[ymd]))
    else
      seen[ymd] = day.lnum
    end
    local to = days[i + 1] and days[i + 1].lnum - 1 or last
    parse_day(day, lines, day.lnum + 1, to, tab)
  end

  local camp, declared = nil, nil
  local global = {}
  if #days > 0 and days[1].lnum > first then
    local pre = parse_items(lines, first, days[1].lnum - 1, tab)
    build_tree(pre)
    camp = find_campaign(pre)
  end
  for _, day in ipairs(days) do
    if day.camp then
      if camp then
        global[#global + 1] = { lnum = day.camp.lnum, level = "warning", msg = "extra " .. day.camp.name .. " section ignored" }
      else
        camp = day.camp
      end
    end
  end
  if not camp then
    global[#global + 1] = { lnum = first, level = "warning", msg = "no campaign-NN targets section in range; never-missed targets can't be listed" }
  else
    declared = campaign_groups(camp)
    if not declared then
      global[#global + 1] = { lnum = camp.lnum, level = "error", msg = "campaign section has no targets > repeated list" }
    end
  end

  local group_order, labels, seen_id = {}, {}, {}
  for _, day in ipairs(days) do
    for _, id in ipairs(day.order) do
      if not seen_id[id] then
        seen_id[id] = true
        group_order[#group_order + 1] = id
        labels[id] = id == "" and "repeated" or "repeated::" .. day.groups[id].label
      end
    end
  end

  local expected = {}
  for _, id in ipairs(group_order) do
    local tally = {}
    for _, day in ipairs(days) do
      local g = day.groups[id]
      if g and g.total then
        tally[g.total] = (tally[g.total] or 0) + 1
      end
    end
    local best, bc
    for total, c in pairs(tally) do
      if not bc or c > bc or (c == bc and total > best) then
        best, bc = total, c
      end
    end
    expected[id] = best
  end

  if declared then
    for _, id in ipairs(group_order) do
      if declared[id] then
        expected[id] = #declared[id].targets
      else
        global[#global + 1] = { lnum = camp.lnum, level = "warning", msg = ("group '%s' is used in days but not declared in the campaign"):format(labels[id]) }
      end
    end
    for id in pairs(declared) do
      if not seen_id[id] then
        global[#global + 1] = { lnum = camp.lnum, level = "warning", msg = ("campaign group '%s' appears in no day"):format(id == "" and "repeated" or id) }
      end
    end
  end

  for _, day in ipairs(days) do
    if day.rep then
      for _, id in ipairs(group_order) do
        local g = day.groups[id]
        if not g then
          add(day, day.rep.lnum, ("no '%s' group (other days have it)"):format(labels[id]))
        elseif g.total and expected[id] and g.total ~= expected[id] then
          add(day, g.done_lnum, ("%s: target total is %d, expected %d"):format(labels[id], g.total, expected[id]))
        end
      end
    end
  end

  if declared then
    local sets = {}
    for id, g in pairs(declared) do
      sets[id] = {}
      for _, t in ipairs(g.targets) do
        sets[id][t.key] = true
      end
    end
    for _, day in ipairs(days) do
      for id, g in pairs(day.groups) do
        if sets[id] then
          for _, m in ipairs(g.missing) do
            if not sets[id][m.key] then
              add(day, m.lnum, ("missing item '%s' is not in the campaign targets"):format(m.label))
            end
          end
        end
      end
    end
  end

  local gaps = {}
  if #days > 0 then
    local present, lo, hi = {}, days[1].ts, days[1].ts
    for _, day in ipairs(days) do
      present[os.date("%Y-%m-%d", day.ts)] = true
      lo, hi = math.min(lo, day.ts), math.max(hi, day.ts)
    end
    local t = lo + 86400
    while t < hi do
      local ymd = os.date("%Y-%m-%d", t)
      if not present[ymd] then
        local nxt
        for _, day in ipairs(days) do
          if day.ts > t and (not nxt or day.ts < nxt.ts) then
            nxt = day
          end
        end
        gaps[#gaps + 1] = { key = "gap:" .. ymd, date = os.date("%d-%B-%Y", t), lnum = nxt.lnum }
      end
      t = t + 86400
    end
  end

  local counted, excluded, ignored = {}, 0, 0
  for _, day in ipairs(days) do
    local bad = false
    for _, e in ipairs(day.errors) do
      if e.level == "error" then
        bad = true
      end
    end
    if state.ignored[day.date] then
      day.ignored = true
      ignored = ignored + 1
    elseif bad then
      excluded = excluded + 1
    else
      counted[#counted + 1] = day
    end
  end

  local stats = {}
  for _, id in ipairs(group_order) do
    stats[id] = { n = 0, done = 0, total = 0, targets = {}, order = {}, perfect = 0, worst = -1 }
  end
  local function register(S, key, label)
    local e = S.targets[key]
    if not e then
      e = { label = label, misses = 0 }
      S.targets[key] = e
      S.order[#S.order + 1] = key
    end
    return e
  end
  if declared then
    for _, id in ipairs(group_order) do
      if declared[id] then
        for _, t in ipairs(declared[id].targets) do
          register(stats[id], t.key, t.label)
        end
      end
    end
  end
  for _, day in ipairs(counted) do
    day.counted, day.misses = true, 0
    for _, id in ipairs(group_order) do
      local g, S = day.groups[id], stats[id]
      local m = g.total - g.done
      S.n, S.done, S.total = S.n + 1, S.done + g.done, S.total + g.total
      day.misses = day.misses + m
      if m == 0 then
        S.perfect = S.perfect + 1
      end
      if m > S.worst then
        S.worst, S.worst_date = m, day.date
      end
      for _, t in ipairs(g.done_items) do
        register(S, t.key, t.label)
      end
      for _, t in ipairs(g.missing) do
        local e = register(S, t.key, t.label)
        e.misses = e.misses + 1
      end
    end
  end

  return {
    first = first, last = last, days = days, counted = counted, excluded = excluded, ignored = ignored,
    gaps = gaps, group_order = group_order, labels = labels, expected = expected, stats = stats,
    camp = camp and camp.name, global = global,
  }
end

return analyze
