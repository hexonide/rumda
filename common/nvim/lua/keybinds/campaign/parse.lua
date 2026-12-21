local util = require "keybinds.campaign.util"
local clean, add = util.clean, util.add

local function parse_items(lines, from, to, tab)
  local items, fenced = {}, false
  for lnum = from, to do
    local line = lines[lnum]
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced then
      local ws, text = line:match "^(%s*)[%*%-%+]%s+(.-)%s*$"
      if not ws then
        ws, text = line:match "^(%s*)%d+[.)]%s+(.-)%s*$"
      end
      if ws then
        local width = 0
        for ch in ws:gmatch "." do
          width = ch == "\t" and width + tab - (width % tab) or width + 1
        end
        items[#items + 1] = { lnum = lnum, indent = width, raw = text, key = clean(text):lower(), children = {} }
      end
    end
  end
  return items
end

local function build_tree(items)
  local stack = {}
  for _, it in ipairs(items) do
    while #stack > 0 and stack[#stack].indent >= it.indent do
      table.remove(stack)
    end
    if #stack > 0 then
      table.insert(stack[#stack].children, it)
    end
    stack[#stack + 1] = it
  end
end

local function kind_of(node)
  if node.key:match "^done%f[%A]" then
    return "done"
  end
  if node.key:match "^missing%f[%A]" then
    return "missing"
  end
end

local function parse_group(day, nodes, anchor)
  local g = { missing = {}, done_items = {} }
  local done_node, missing_node
  for _, n in ipairs(nodes) do
    local kind = kind_of(n)
    if kind == "done" then
      if done_node then
        add(day, n.lnum, "duplicate 'done' entry")
      else
        done_node = n
      end
    elseif kind == "missing" then
      if missing_node then
        add(day, n.lnum, "duplicate 'missing' entry")
      else
        missing_node = n
      end
    end
  end
  if done_node then
    g.done_lnum = done_node.lnum
    local x, y = done_node.key:match "(%d+)%s*/%s*(%d+)"
    if x then
      g.done, g.total = tonumber(x), tonumber(y)
      add(day, done_node.lnum, "count is on the same line as 'done'; put it on its own nested line", "warning")
    end
    local counts = {}
    for _, c in ipairs(done_node.children) do
      local cx, cy = c.key:match "^%(?%s*(%d+)%s*/%s*(%d+)%s*%)?$"
      if cx then
        counts[#counts + 1] = { tonumber(cx), tonumber(cy), c.lnum }
      elseif c.key ~= "" then
        g.done_items[#g.done_items + 1] = { key = c.key, label = clean(c.raw) }
      end
    end
    if #counts > 1 then
      add(day, counts[2][3], "more than one count under 'done'")
    elseif #counts == 1 then
      if g.done then
        add(day, counts[1][3], "count given both on the 'done' line and below it")
      else
        g.done, g.total = counts[1][1], counts[1][2]
      end
    elseif not g.done then
      add(day, done_node.lnum, "'done' has no count")
    end
    if g.done and #g.done_items > 0 and #g.done_items ~= g.done then
      add(day, done_node.lnum, ("'done' lists %d items but the count says %d"):format(#g.done_items, g.done))
    end
  end
  if missing_node then
    local rest = vim.trim((missing_node.key:gsub("^missing", "")))
    if rest ~= "" then
      add(day, missing_node.lnum, "text after 'missing' on the same line; nest the items below it")
    end
    local seen = {}
    for _, c in ipairs(missing_node.children) do
      if c.key ~= "" then
        if seen[c.key] then
          add(day, c.lnum, "duplicate missing item '" .. clean(c.raw) .. "'")
        end
        seen[c.key] = true
        g.missing[#g.missing + 1] = { key = c.key, label = clean(c.raw), lnum = c.lnum }
      end
    end
  end
  if not done_node and not missing_node then
    add(day, anchor.lnum, "no 'done' or 'missing' entry")
  elseif not done_node then
    add(day, missing_node.lnum, "'missing' present but no 'done' entry")
  elseif g.done then
    if g.done > g.total then
      add(day, done_node.lnum, ("done count %d is larger than the total %d"):format(g.done, g.total))
    elseif missing_node then
      if #g.missing ~= g.total - g.done then
        add(day, missing_node.lnum, ("'missing' lists %d items but done says %d/%d (expected %d)"):format(#g.missing, g.done, g.total, g.total - g.done))
      end
    elseif g.done < g.total then
      add(day, done_node.lnum, ("no 'missing' entry, but done says %d/%d"):format(g.done, g.total))
    end
  end
  return g
end

local function mark_skip(node, skip)
  skip[node] = true
  for _, c in ipairs(node.children) do
    mark_skip(c, skip)
  end
end

local function find_campaign(items)
  local camp, skip = nil, {}
  for _, it in ipairs(items) do
    local num = it.key:match "^campaign%-(%w+)"
    if num and not skip[it] then
      mark_skip(it, skip)
      if not camp then
        camp = { name = "campaign-" .. num, lnum = it.lnum, node = it }
      end
    end
  end
  return camp, skip
end

local function campaign_groups(camp)
  local targets, rep
  for _, c in ipairs(camp.node.children) do
    if c.key == "targets" then
      targets = c
    end
  end
  if targets then
    for _, c in ipairs(targets.children) do
      if c.key == "repeated" then
        rep = c
      end
    end
  end
  if not rep then
    return nil
  end
  local groups, direct = {}, {}
  for _, c in ipairs(rep.children) do
    if #c.children > 0 then
      local list = {}
      for _, t in ipairs(c.children) do
        list[#list + 1] = { key = t.key, label = clean(t.raw) }
      end
      groups[c.key] = { label = clean(c.raw), targets = list }
    else
      direct[#direct + 1] = { key = c.key, label = clean(c.raw) }
    end
  end
  if #direct > 0 then
    groups[""] = { label = "", targets = direct }
  end
  return groups
end

local function parse_day(day, lines, from, to, tab)
  local items = parse_items(lines, from, to, tab)
  build_tree(items)
  local camp, skip = find_campaign(items)
  day.camp = camp
  for _, it in ipairs(items) do
    if it.key == "repeated" and not skip[it] then
      if day.rep then
        add(day, it.lnum, "more than one 'repeated' entry")
      else
        day.rep = it
      end
    end
  end
  if not day.rep then
    add(day, day.lnum, "no 'repeated' entry for this day")
    return
  end
  local function put(id, g, label)
    g.label = label
    day.groups[id] = g
    day.order[#day.order + 1] = id
  end
  local direct = false
  for _, c in ipairs(day.rep.children) do
    if kind_of(c) then
      direct = true
    end
  end
  if direct then
    put("", parse_group(day, day.rep.children, day.rep), "")
  end
  for _, c in ipairs(day.rep.children) do
    if not kind_of(c) then
      local has = false
      for _, cc in ipairs(c.children) do
        if kind_of(cc) then
          has = true
        end
      end
      if has then
        put(c.key, parse_group(day, c.children, c), clean(c.raw))
      else
        add(day, c.lnum, "unrecognised entry '" .. c.key .. "' under 'repeated'", "warning")
      end
    end
  end
  if #day.order == 0 then
    add(day, day.rep.lnum, "'repeated' has no done/missing entries")
  end
end

return {
  parse_items = parse_items,
  build_tree = build_tree,
  find_campaign = find_campaign,
  campaign_groups = campaign_groups,
  parse_day = parse_day,
}
