local quiet_nesting = true

local function define_leafdiff_hl()
  local ok, colors = pcall(function()
    return require("base46").get_theme_tb "base_16"
  end)
  colors = ok and colors or {}
  vim.api.nvim_set_hl(0, "LeafDiffMod", { fg = colors.base0D or "#325666", bold = true })
  vim.api.nvim_set_hl(0, "LeafDiffDel", { fg = colors.base08 or "#943528", bold = true })
  vim.api.nvim_set_hl(0, "LeafDiffOldBit", { fg = colors.base08 or "#943528", bold = true })
  vim.api.nvim_set_hl(0, "LeafDiffNew", { fg = colors.base0B or "#365A1E", bold = true })
  vim.api.nvim_set_hl(0, "LeafDiffNewBit", { fg = colors.base0B or "#365A1E", bold = true })
  vim.api.nvim_set_hl(0, "LeafDiffLink", { underline = true })
  -- vim.api.nvim_set_hl(0, "LeafDiffOldBit", { fg = colors.darker_black or "#E9C193", bg = colors.red or "#943528", bold = true })
  -- vim.api.nvim_set_hl(0, "LeafDiffNewBit", { fg = colors.darker_black or "#E9C193", bg = colors.green or "#365A1E", bold = true })
end

define_leafdiff_hl()
vim.api.nvim_create_autocmd("ColorScheme", { callback = define_leafdiff_hl })

local function alnum(s)
  return (s:lower():gsub("[^%w]", ""))
end

local function unstrike(text)
  local inner = text:match "^~~(.-)~~$"
  if inner then
    return inner
  end
  if text:match "^~~" and not text:find("~~", 3, true) then
    return (text:gsub("^~~", ""))
  end
  return text
end

local function normalize(text)
  text = unstrike(text)
  text = text:lower():gsub("%s+", " ")
  return vim.trim(text)
end

local function leaves(lines, tab)
  local entries, stack, fenced = {}, {}, false
  for lnum, line in ipairs(lines) do
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced then
      local text = line:match "^%s*[%*%-%+]%s+(.-)%s*$" or line:match "^%s*%d+[.)]%s+(.-)%s*$"
      if text then
        local width = 0
        for ch in line:match("^%s*"):gmatch "." do
          width = ch == "\t" and width + tab - (width % tab) or width + 1
        end
        while #stack > 0 and stack[#stack].indent >= width do
          table.remove(stack)
        end
        local parents, pnorm = {}, {}
        for _, p in ipairs(stack) do
          table.insert(parents, p.text)
          table.insert(pnorm, alnum(p.text))
        end
        table.insert(stack, { indent = width, text = text })
        table.insert(entries, {
          indent = width,
          text = text,
          norm = normalize(text),
          lnum = lnum,
          parents = parents,
          pnorm = pnorm,
        })
      end
    end
  end
  local result, parent_set = {}, {}
  for i, e in ipairs(entries) do
    local nxt = entries[i + 1]
    if not nxt or nxt.indent <= e.indent then
      table.insert(result, e)
    else
      parent_set[e.norm] = true
    end
  end
  return result, parent_set
end

local function lev(a, b)
  local prev = {}
  for j = 0, #b do
    prev[j] = j
  end
  for i = 1, #a do
    local cur = { [0] = i }
    for j = 1, #b do
      local cost = a:byte(i) == b:byte(j) and 0 or 1
      cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
    end
    prev = cur
  end
  return prev[#b]
end

local function word_sim(a, b)
  local ta, tb = {}, {}
  for w in a:gmatch "%w+" do
    ta[#ta + 1] = w
  end
  for w in b:gmatch "%w+" do
    tb[#tb + 1] = w
  end
  if #ta == 0 or #tb == 0 then
    return 0
  end
  local used, matched = {}, 0
  for _, x in ipairs(ta) do
    for j, y in ipairs(tb) do
      if not used[j] and (x == y or (#x >= 4 and #y >= 4 and lev(x, y) <= 1)) then
        used[j] = true
        matched = matched + 1
        break
      end
    end
  end
  local p, r = matched / #ta, matched / #tb
  return p + r == 0 and 0 or 2 * p * r / (p + r)
end

local function similarity(a, b)
  local char = 1 - lev(a, b) / math.max(#a, #b, 1)
  return math.max(word_sim(a, b), char)
end

local function pair_edits(missing, added)
  local scored = {}
  for i, m in ipairs(missing) do
    for j, a in ipairs(added) do
      local s = similarity(m.norm, a.norm)
      if table.concat(m.pnorm, "\0") == table.concat(a.pnorm, "\0") then
        s = s + 0.05
      end
      if s >= 0.65 then
        scored[#scored + 1] = { i = i, j = j, s = s }
      end
    end
  end
  table.sort(scored, function(x, y)
    return x.s > y.s
  end)
  local used_m, used_a, pairs_out = {}, {}, {}
  for _, p in ipairs(scored) do
    if not used_m[p.i] and not used_a[p.j] then
      used_m[p.i], used_a[p.j] = true, true
      pairs_out[#pairs_out + 1] = { old = missing[p.i], new = added[p.j] }
    end
  end
  local rest_m, rest_a = {}, {}
  for i, m in ipairs(missing) do
    if not used_m[i] then
      rest_m[#rest_m + 1] = m
    end
  end
  for j, a in ipairs(added) do
    if not used_a[j] then
      rest_a[#rest_a + 1] = a
    end
  end
  return pairs_out, rest_m, rest_a
end

local function is_prefix(a, b)
  if #a > #b then
    a, b = b, a
  end
  for i = 1, #a do
    if a[i] ~= b[i] then
      return false
    end
  end
  return true
end

local function match_same_text(before, after)
  local exact = {}
  for j, a in ipairs(after) do
    local k = a.norm .. "\1" .. table.concat(a.pnorm, "\0")
    exact[k] = exact[k] or {}
    table.insert(exact[k], j)
  end
  local used_b, used_a = {}, {}
  for i, b in ipairs(before) do
    local q = exact[b.norm .. "\1" .. table.concat(b.pnorm, "\0")]
    if q and #q > 0 then
      used_b[i] = true
      used_a[table.remove(q, 1)] = true
    end
  end
  local by_norm = {}
  for j, a in ipairs(after) do
    if not used_a[j] then
      by_norm[a.norm] = by_norm[a.norm] or {}
      table.insert(by_norm[a.norm], j)
    end
  end
  local moved = {}
  for i, b in ipairs(before) do
    if not used_b[i] then
      local q = by_norm[b.norm]
      if q and #q > 0 then
        local j = table.remove(q, 1)
        used_b[i], used_a[j] = true, true
        local a = after[j]
        local nesting = is_prefix(b.pnorm, a.pnorm)
        if not (quiet_nesting and nesting) then
          moved[#moved + 1] = { old = b, new = a }
        end
      end
    end
  end
  local rest_b, rest_a = {}, {}
  for i, b in ipairs(before) do
    if not used_b[i] then
      rest_b[#rest_b + 1] = b
    end
  end
  for j, a in ipairs(after) do
    if not used_a[j] then
      rest_a[#rest_a + 1] = a
    end
  end
  return moved, rest_b, rest_a
end

local function path_of(e)
  return #e.parents > 0 and table.concat(e.parents, "::") .. "::" or ""
end

local diff_ns = vim.api.nvim_create_namespace "leafdiff_bits"

local function tokenize(s)
  local toks, pos = {}, 1
  while pos <= #s do
    local a, b = s:find("^%w+", pos)
    if not a then
      a, b = pos, pos
    end
    local t = s:sub(a, b)
    if not t:match "^%s$" then
      toks[#toks + 1] = { text = t, s = a, e = b }
    end
    pos = b + 1
  end
  return toks
end

local function diff_tokens(a, b)
  local n, m = #a, #b
  local L = {}
  for i = 0, n + 1 do
    L[i] = {}
    for j = 0, m + 1 do
      L[i][j] = 0
    end
  end
  for i = n, 1, -1 do
    for j = m, 1, -1 do
      if a[i].text == b[j].text then
        L[i][j] = L[i + 1][j + 1] + 1
      else
        L[i][j] = math.max(L[i + 1][j], L[i][j + 1])
      end
    end
  end
  local ca, cb = {}, {}
  local i, j = 1, 1
  while i <= n and j <= m do
    if a[i].text == b[j].text then
      i, j = i + 1, j + 1
    elseif L[i + 1][j] >= L[i][j + 1] then
      ca[i] = true
      i = i + 1
    else
      cb[j] = true
      j = j + 1
    end
  end
  while i <= n do
    ca[i] = true
    i = i + 1
  end
  while j <= m do
    cb[j] = true
    j = j + 1
  end
  return ca, cb
end

local function changed_ranges(toks, changed, str)
  local out, last_idx = {}, nil
  for i, t in ipairs(toks) do
    if changed[i] then
      local prev = out[#out]
      if prev and last_idx == i - 1 and str:sub(prev[2] + 1, t.s - 1):match "^%s*$" then
        prev[2] = t.e
      else
        out[#out + 1] = { t.s, t.e }
      end
      last_idx = i
    end
  end
  return out
end

local function paint(buf)
  vim.api.nvim_buf_clear_namespace(buf, diff_ns, 0, -1)
  local items = vim.fn.getqflist({ id = 0, items = 1 }).items
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, it in ipairs(items) do
    local line = lines[i]
    if line and it.text:sub(1, 5) == "MOD  " then
      local base = #line - #it.text
      local body = it.text:sub(6)
      local s, e = body:find("  ->  ", 1, true)
      if s then
        local old, new = body:sub(1, s - 1), body:sub(e + 1)
        local ta, tb = tokenize(old), tokenize(new)
        if type(it.user_data) == "table" and it.user_data.path_len then
          local trimmed = {}
          for _, t in ipairs(ta) do
            if t.e <= it.user_data.path_len then
              trimmed[#trimmed + 1] = t
            end
          end
          ta = trimmed
        end
        local ca, cb = diff_tokens(ta, tb)
        for _, r in ipairs(changed_ranges(ta, ca, old)) do
          vim.api.nvim_buf_set_extmark(buf, diff_ns, i - 1, base + 5 + r[1] - 1, {
            end_col = base + 5 + r[2],
            hl_group = "LeafDiffOldBit",
            priority = 200,
          })
        end
        for _, r in ipairs(changed_ranges(tb, cb, new)) do
          vim.api.nvim_buf_set_extmark(buf, diff_ns, i - 1, base + 5 + e + r[1] - 1, {
            end_col = base + 5 + e + r[2],
            hl_group = "LeafDiffNewBit",
            priority = 200,
          })
        end
      end
    end
  end
  local win = vim.fn.bufwinid(buf)
  if win ~= -1 then
    vim.wo[win].conceallevel = 2
    vim.wo[win].concealcursor = "nvic"
  end
  for i, line in ipairs(lines) do
    local init = 1
    while true do
      local s, e = line:find("%[[^%]]*%]%([^)]*%)", init)
      if not s then
        break
      end
      local close = line:find("](", s, true)
      vim.api.nvim_buf_set_extmark(buf, diff_ns, i - 1, s - 1, {
        end_col = close,
        hl_group = "LeafDiffLink",
        priority = 250,
      })
      vim.api.nvim_buf_set_extmark(buf, diff_ns, i - 1, close, {
        end_col = e,
        conceal = "",
      })
      init = e + 1
    end
  end
end

vim.api.nvim_create_user_command("LeafDiff", function(opts)
  local rev = opts.args ~= "" and opts.args or "HEAD"
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  local dir = vim.fn.fnamemodify(file, ":h")
  local old = vim.fn.systemlist { "git", "-C", dir, "show", rev .. ":./" .. vim.fn.fnamemodify(file, ":t") }
  if vim.v.shell_error ~= 0 then
    vim.notify("LeafDiff: could not read " .. rev .. " version: " .. table.concat(old, " "), vim.log.levels.ERROR)
    return
  end
  local tab = vim.bo[buf].tabstop
  local before_all, before_parents = leaves(old, tab)
  local after_all, after_parents = leaves(vim.api.nvim_buf_get_lines(buf, 0, -1, false), tab)
  local before, after = {}, {}
  for _, e in ipairs(before_all) do
    if not after_parents[e.norm] then
      table.insert(before, e)
    end
  end
  for _, e in ipairs(after_all) do
    if not before_parents[e.norm] then
      table.insert(after, e)
    end
  end
  local mods, rest_b, rest_a = match_same_text(before, after)
  local edited
  edited, rest_b, rest_a = pair_edits(rest_b, rest_a)
  for _, p in ipairs(edited) do
    table.insert(mods, p)
  end
  print(("[%d -> %d] %d MOD, %d DEL, %d NEW (vs %s)"):format(#before, #after, #mods, #rest_b, #rest_a, rev))
  if #mods == 0 and #rest_b == 0 and #rest_a == 0 then
    return
  end
  local oldbuf
  if #rest_b > 0 then
    local tail = vim.fn.fnamemodify(file, ":t")
    local full = dir .. "/" .. tail .. "@" .. rev
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_get_name(b) == full then
        vim.api.nvim_buf_delete(b, { force = true })
      end
    end
    oldbuf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(oldbuf, 0, -1, false, old)
    vim.api.nvim_buf_set_name(oldbuf, full)
    vim.bo[oldbuf].filetype = "markdown"
    vim.bo[oldbuf].modifiable = false
  end
  local items = {}
  for _, p in ipairs(mods) do
    local new_side
    if p.old.text == p.new.text then
      new_side = path_of(p.new):gsub("::$", "")
      if new_side == "" then
        new_side = "(top level)"
      end
    else
      new_side = path_of(p.new) .. p.new.text
    end
    table.insert(items, {
      bufnr = buf,
      lnum = p.new.lnum,
      col = 1,
      text = ("MOD  %s%s  ->  %s"):format(path_of(p.old), p.old.text, new_side),
      user_data = { path_len = p.old.text == p.new.text and #path_of(p.old) or nil },
    })
  end
  for _, e in ipairs(rest_b) do
    table.insert(items, { bufnr = oldbuf, lnum = e.lnum, col = 1, text = "DEL  " .. path_of(e) .. e.text })
  end
  for _, e in ipairs(rest_a) do
    table.insert(items, { bufnr = buf, lnum = e.lnum, col = 1, text = "NEW  " .. path_of(e) .. e.text })
  end
  local hash = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--short", rev })[1]
  if vim.v.shell_error ~= 0 or not hash or hash == "" then
    hash = rev
  end
  local function format(info)
    local list = vim.fn.getqflist({ id = info.id, items = 1 }).items
    local name_w, line_w = #"now", 1
    for i = info.start_idx, info.end_idx do
      line_w = math.max(line_w, #tostring(list[i].lnum))
    end
    name_w = math.max(name_w, #hash)
    local out = {}
    for i = info.start_idx, info.end_idx do
      local it = list[i]
      local name = it.bufnr == oldbuf and hash or "now"
      out[#out + 1] = ("%-" .. name_w .. "s|%" .. line_w .. "d col %d| %s"):format(name, it.lnum, it.col, it.text)
    end
    return out
  end
  vim.fn.setqflist({}, " ", { title = "LeafDiff vs " .. rev, items = items, quickfixtextfunc = format })
  vim.cmd "copen"
  paint(vim.api.nvim_get_current_buf())
  for _, m in ipairs(vim.fn.getmatches()) do
    if m.group:match "^LeafDiff" then
      vim.fn.matchdelete(m.id)
    end
  end
  vim.fn.matchadd("LeafDiffNew", [[^.\{-}col \d\+|\s*\zsNEW\ze\s]])
  vim.fn.matchadd("LeafDiffMod", [[^.\{-}col \d\+|\s*\zsMOD\ze\s]])
  vim.fn.matchadd("LeafDiffDel", [[^.\{-}col \d\+|\s*\zsDEL\ze\s]])
end, { nargs = "?", desc = "Compare leaf list items against a git revision" })

local function qf_notify(id)
  local info = vim.fn.getqflist { id = id, title = 1, items = 1 }
  local mods, dels, news = 0, 0, 0

  for _, item in ipairs(info.items) do
    if item.text:match "^MOD" then
      mods = mods + 1
    elseif item.text:match "^DEL" then
      dels = dels + 1
    elseif item.text:match "^NEW" then
      news = news + 1
    end
  end

  local rev = info.title:match "^LeafDiff vs (.*)$" or "?"
  vim.notify(("[%d -> %d] %d MOD, %d DEL, %d NEW (vs %s)"):format(mods + dels, mods + news, mods, dels, news, rev))
end

local removed_stack = {}

local function qf_remove(first, last)
  local info = vim.fn.getqflist { id = 0, title = 1, items = 1 }
  if not info.title:match "^LeafDiff" then
    return
  end
  local keep, dropped = {}, {}
  for i, item in ipairs(info.items) do
    if i >= first and i <= last then
      dropped[#dropped + 1] = { index = i, item = item }
    else
      keep[#keep + 1] = item
    end
  end
  if #dropped == 0 then
    return
  end
  removed_stack[info.id] = removed_stack[info.id] or {}
  table.insert(removed_stack[info.id], dropped)
  vim.fn.setqflist({}, "r", { id = info.id, items = keep })
  vim.schedule(function()
    paint(vim.api.nvim_get_current_buf())
  end)
  qf_notify(info.id)
  if #keep == 0 then
    vim.cmd "cclose"
    vim.notify "LeafDiff: all items handled"
    return
  end
  vim.api.nvim_win_set_cursor(0, { math.min(first, #keep), 0 })
  -- vim.notify(("LeafDiff: %d left"):format(#keep))
end

local function qf_restore()
  local info = vim.fn.getqflist { id = 0, title = 1, items = 1 }
  local stack = removed_stack[info.id]
  if not info.title:match "^LeafDiff" or not stack or #stack == 0 then
    return
  end
  local dropped = table.remove(stack)
  local items = info.items
  for _, d in ipairs(dropped) do
    table.insert(items, math.min(d.index, #items + 1), d.item)
  end
  vim.fn.setqflist({}, "r", { id = info.id, items = items })
  vim.schedule(function()
    paint(vim.api.nvim_get_current_buf())
  end)
  qf_notify(info.id)
  vim.api.nvim_win_set_cursor(0, { math.min(dropped[1].index, #items), 0 })
  -- vim.notify(("LeafDiff: %d left"):format(#items))
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "qf",
  callback = function(args)
    local function is_leafdiff()
      return vim.fn.getqflist({ id = 0, title = 1 }).title:match "^LeafDiff" ~= nil
    end
    vim.keymap.set("n", "dd", function()
      if not is_leafdiff() then
        return vim.cmd "normal! dd"
      end
      local row = vim.api.nvim_win_get_cursor(0)[1]
      qf_remove(row, row)
    end, { buffer = args.buf, desc = "Mark LeafDiff item as done" })
    vim.keymap.set("x", "d", function()
      if not is_leafdiff() then
        return
      end
      local first = vim.fn.line "v"
      local last = vim.fn.line "."
      if first > last then
        first, last = last, first
      end
      vim.cmd "normal! \27"
      qf_remove(first, last)
    end, { buffer = args.buf, desc = "Mark selected LeafDiff items as done" })
    vim.keymap.set("n", "u", function()
      if not is_leafdiff() then
        return vim.cmd "normal! u"
      end
      qf_restore()
    end, { buffer = args.buf, desc = "Restore last removed LeafDiff item" })
  end,
})

return { tokenize = tokenize, diff_tokens = diff_tokens, changed_ranges = changed_ranges }
