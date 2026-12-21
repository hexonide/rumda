local util = require "keybinds.campaign.util"
local state = require "keybinds.campaign.state"
local lev, pct, fmt, pad = util.lev, util.pct, util.fmt, util.pad
local function grid(r, id)
  local S = r.stats[id]
  if #S.order == 0 then
    return nil
  end
  local by_date, lo, hi = {}, nil, nil
  for _, day in ipairs(r.days) do
    local ymd = os.date("%Y-%m-%d", day.ts)
    if not by_date[ymd] then
      by_date[ymd] = day
    end
    lo = lo and math.min(lo, day.ts) or day.ts
    hi = hi and math.max(hi, day.ts) or day.ts
  end
  if not lo then
    return nil
  end
  local cols, t = {}, lo
  while t <= hi do
    cols[#cols + 1] = { ts = t, day = by_date[os.date("%Y-%m-%d", t)] }
    t = t + 86400
  end

  local keys = vim.deepcopy(S.order)
  table.sort(keys, function(a, b)
    local ta, tb = S.targets[a], S.targets[b]
    if ta.misses ~= tb.misses then
      return ta.misses > tb.misses
    end
    return ta.label < tb.label
  end)

  local lw = 0
  for _, k in ipairs(keys) do
    lw = math.max(lw, vim.fn.strdisplaywidth(S.targets[k].label))
  end

  local tens, ones = {}, {}
  for i, c in ipairs(cols) do
    local dd = os.date("%d", c.ts)
    local show = i == 1 or dd:sub(2, 2) == "0"
    tens[#tens + 1] = show and dd:sub(1, 1) or " "
    ones[#ones + 1] = dd:sub(2, 2)
  end
  local blank = string.rep(" ", lw + 2)
  local out = {
    blank .. table.concat(tens, " "),
    blank .. table.concat(ones, " "),
  }

  for _, k in ipairs(keys) do
    local cells = {}
    for _, c in ipairs(cols) do
      local ch = " "
      if c.day then
        if not c.day.counted then
          ch = "?"
        else
          local g = c.day.groups[id]
          local missed = false
          if g then
            for _, m in ipairs(g.missing) do
              if m.key == k then
                missed = true
              end
            end
          end
          ch = missed and "·" or "█"
        end
      end
      cells[#cells + 1] = ch
    end
    local t = S.targets[k]
    out[#out + 1] = ("%s  %s  %s"):format(pad(t.label, lw), table.concat(cells, " "), fmt(S.n - t.misses, S.n))
  end
  out[#out + 1] = ""
  out[#out + 1] = "█ done   · missed   ? day excluded (errors) or ignored   blank: no day header"
  return out
end

local function render(r)
  local out, rows = {}, {}
  local function push(text, row)
    out[#out + 1] = text
    rows[#out] = row
  end
  local order, labels, stats = r.group_order, r.labels, r.stats

  push "# Campaign report"
  push ""
  push(("*%s · lines %d-%d · %d days found · %d counted · %d excluded (errors) · %d ignored*"):format(r.camp or "no campaign section", r.first, r.last, #r.days, #r.counted, r.excluded, r.ignored))
  push "*keys: `<CR>` jump to line · `i` ignore/unignore · `I` clear ignores · `r` re-run · `q` close*"
  push ""

  local problems = {}
  for _, day in ipairs(r.days) do
    if not day.ignored then
      for _, e in ipairs(day.errors) do
        problems[#problems + 1] = { lnum = e.lnum, level = e.level, date = day.date, msg = e.msg, key = day.date }
      end
    end
  end
  for _, gap in ipairs(r.gaps) do
    if not state.ignored[gap.key] then
      problems[#problems + 1] = { lnum = gap.lnum, level = "gap", date = gap.date, msg = "no day header for this date (expected before this line)", key = gap.key }
    end
  end
  for _, g in ipairs(r.global) do
    problems[#problems + 1] = { lnum = g.lnum, level = g.level, date = r.camp or "campaign", msg = g.msg }
  end
  table.sort(problems, function(a, b)
    if a.lnum ~= b.lnum then
      return a.lnum < b.lnum
    end
    return a.msg < b.msg
  end)

  if #problems > 0 then
    local e, w, g = 0, 0, 0
    for _, p in ipairs(problems) do
      if p.level == "error" then
        e = e + 1
      elseif p.level == "warning" then
        w = w + 1
      else
        g = g + 1
      end
    end
    push(("> **%d problems** (%d errors, %d warnings, %d missing days). Days with errors are excluded from every number below. See **Problems**."):format(#problems, e, w, g))
    push ""
  end

  if #order == 0 then
    push "No repeated entries found in the selected range."
    push ""
  else
    local multi = #order > 1 or order[1] ~= ""
    local tot_done, tot_total = 0, 0
    for _, id in ipairs(order) do
      tot_done, tot_total = tot_done + stats[id].done, tot_total + stats[id].total
    end
    if multi then
      local w = #"overall:"
      for _, id in ipairs(order) do
        w = math.max(w, #labels[id])
      end
      push "* **success:**"
      for _, id in ipairs(order) do
        local S = stats[id]
        push(("    * %s%s %s"):format(labels[id], string.rep(" ", w - #labels[id]), fmt(S.done, S.total)))
      end
      push(("    * %s%s %s"):format("overall:", string.rep(" ", w - #"overall:"), fmt(tot_done, tot_total)))
    else
      push(("* **success:** %s"):format(fmt(tot_done, tot_total)))
    end
    push ""
    push "## Details"
    push ""
    push(("* **total successes:** %d"):format(tot_done))
    push(("* **total misses:** %d"):format(tot_total - tot_done))
    push ""
    for _, id in ipairs(order) do
      local S = stats[id]
      push(("### %s · %d days"):format(labels[id], S.n))
      push ""
      push(("* successes: %s"):format(fmt(S.done, S.total)))
      push(("* misses: %d"):format(S.total - S.done))
      push "* per target:"
      local keys = vim.deepcopy(S.order)
      table.sort(keys, function(a, b)
        local ta, tb = S.targets[a], S.targets[b]
        if ta.misses ~= tb.misses then
          return ta.misses > tb.misses
        end
        return ta.label < tb.label
      end)
      local lw2 = 0
      for _, k in ipairs(keys) do
        lw2 = math.max(lw2, vim.fn.strdisplaywidth(S.targets[k].label))
      end
      for _, k in ipairs(keys) do
        local t = S.targets[k]
        push(("    * %s %s"):format(pad(t.label, lw2), fmt(S.n - t.misses, S.n)))
      end
      push ""
    end
  end
  if #order > 0 then
    push "## Grid"
    push ""
    for _, id in ipairs(order) do
      local lines = grid(r, id)
      if lines then
        push("### " .. labels[id])
        push ""
        push "```"
        for _, l in ipairs(lines) do
          push(l)
        end
        push "```"
        push ""
      end
    end
  end
  push "## Problems"
  push ""
  if #problems == 0 then
    push "No problems found."
  end
  local dw, lw = 0, 1
  for _, p in ipairs(problems) do
    dw = math.max(dw, #p.date)
    lw = math.max(lw, #tostring(p.lnum))
  end
  local pf = "* %-7s L%-" .. lw .. "d  %-" .. dw .. "s  %s"
  for _, p in ipairs(problems) do
    push(pf:format(p.level, p.lnum, p.date, p.msg), { lnum = p.lnum, key = p.key })
  end
  push ""

  local ignored_keys = vim.tbl_keys(state.ignored)
  if #ignored_keys > 0 then
    table.sort(ignored_keys)
    push "## Ignored"
    push ""
    for _, k in ipairs(ignored_keys) do
      push("* " .. k, { key = k })
    end
    push ""
  end

  if #order > 0 then
    push "## Extras"
    push ""
    local streak, cur = 0, 0
    for _, day in ipairs(r.days) do
      if day.counted and day.misses == 0 then
        cur = cur + 1
        streak = math.max(streak, cur)
      else
        cur = 0
      end
    end
    push(("* longest streak of days with no misses at all: %d"):format(streak))
    push ""
    for _, id in ipairs(order) do
      local S = stats[id]
      push("### " .. labels[id])
      push ""
      local kv = {}
      kv[#kv + 1] = { "success rate", pct(S.done, S.total) }
      kv[#kv + 1] = { "perfect days", ("%d/%d"):format(S.perfect, S.n) }
      if S.worst > 0 then
        kv[#kv + 1] = { "worst day", ("%s (%d misses)"):format(S.worst_date, S.worst) }
      end
      local keys = vim.deepcopy(S.order)
      table.sort(keys, function(a, b)
        return S.targets[a].misses < S.targets[b].misses
      end)
      if #keys > 0 then
        local best, worst = S.targets[keys[1]], S.targets[keys[#keys]]
        kv[#kv + 1] = { "best target", ("%s %s"):format(best.label, fmt(S.n - best.misses, S.n)) }
        kv[#kv + 1] = { "worst target", ("%s %s"):format(worst.label, fmt(S.n - worst.misses, S.n)) }
      end
      local unseen = (r.expected[id] or 0) - #S.order
      if unseen > 0 then
        kv[#kv + 1] = { "targets never missed", ("about %d (not named anywhere, so not listed above)"):format(unseen) }
      end
      for i = 1, #keys do
        for j = i + 1, #keys do
          local a, b = keys[i], keys[j]
          if #a >= 5 and #b >= 5 and lev(a, b) <= 2 then
            kv[#kv + 1] = { "possible typo", ("'%s' ~ '%s'"):format(S.targets[a].label, S.targets[b].label) }
          end
        end
      end
      local kw = 0
      for _, e in ipairs(kv) do
        kw = math.max(kw, #e[1])
      end
      for _, e in ipairs(kv) do
        push(("* %s %s"):format(pad(e[1] .. ":", kw + 1), e[2]))
      end
      push ""
    end
  end

  return out, rows
end

return render
