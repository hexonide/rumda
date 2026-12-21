-- markdown list reference construction / searching
local function list_item_text(lnum)
  local line = vim.fn.getline(lnum)
  return line:match "^%s*[%*%-%+]%s+(.-)%s*$" or line:match "^%s*%d+[.)]%s+(.-)%s*$"
end

local function buf_indent(buf, line)
  local ws = line:match "^%s*"
  local width = 0
  local tab = vim.bo[buf].tabstop
  for ch in ws:gmatch "." do
    if ch == "\t" then
      width = width + tab - (width % tab)
    else
      width = width + 1
    end
  end
  return width
end

local function item_of_line(line)
  return line:match "^%s*[%*%-%+]%s+(.-)%s*$" or line:match "^%s*%d+[.)]%s+(.-)%s*$"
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

local function find_scope(buf, segments, prefix_last)
  local stack = {}
  local fenced = false
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for lnum, line in ipairs(lines) do
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced then
      local text = item_of_line(line)
      if text then
        text = unstrike(text)
      end
      if text then
        local indent = buf_indent(buf, line)
        while #stack > 0 and stack[#stack].indent >= indent do
          table.remove(stack)
        end
        table.insert(stack, { indent = indent, text = (text:gsub("%s+", "_")), raw = text })
        if #stack >= #segments then
          local ok = true
          for k = 1, #segments do
            local entry = stack[#stack - #segments + k]
            local want = segments[k]
            if k == #segments then
              if prefix_last then
                ok = entry.raw:sub(1, #want) == want
              else
                ok = entry.raw == want or entry.text == want
              end
            else
              ok = entry.text == want
            end
            if not ok then
              break
            end
          end
          if ok then
            return lnum
          end
        end
      end
    end
  end
end

local function search_buffers(segments, prefix_last)
  local current = vim.api.nvim_get_current_buf()
  local order = { current }
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if buf ~= current and vim.bo[buf].buflisted and vim.api.nvim_buf_get_name(buf):match "%.md$" then
      if not vim.api.nvim_buf_is_loaded(buf) then
        vim.fn.bufload(buf)
      end
      table.insert(order, buf)
    end
  end
  for _, buf in ipairs(order) do
    local lnum = find_scope(buf, segments, prefix_last)
    if lnum then
      return buf, lnum
    end
  end
end

local ref_pattern = "[%w_%-]+::[%w_%-:]*[%w_%-]"

local function parse_refs(line)
  line = (line:gsub("%s+//.*$", ""))
  local refs = {}
  local body_start = line:match "^%s*[%*%-%+]%s+()" or line:match "^%s*%d+[.)]%s+()"
  if body_start and line:sub(body_start, body_start + 1) == "~~" then
    body_start = body_start + 2
  end
  local init = 1
  while true do
    local s, e = line:find(ref_pattern, init)
    if not s then
      break
    end
    local tail_end = e
    if body_start == s then
      local trimmed = line:gsub("%s+$", "")
      trimmed = trimmed:gsub("~~$", "")
      tail_end = #trimmed
    end
    local segments, starts = {}, {}
    local pos = s
    for seg in line:sub(s, e):gmatch "[^:]+" do
      table.insert(segments, seg)
      table.insert(starts, pos)
      pos = pos + #seg + 2
    end
    local candidates = {}
    local rest = vim.trim(line:sub(starts[#starts]))
    rest = vim.trim(rest:gsub("~~%s*$", ""))
    local words = vim.split(rest, "%s+")
    for n = #words, 1, -1 do
      table.insert(candidates, table.concat(words, " ", 1, n))
    end
    if candidates[#candidates] ~= segments[#segments] then
      table.insert(candidates, segments[#segments])
    end
    table.insert(refs, { s = s, e = tail_end, segments = segments, starts = starts, candidates = candidates })
    init = math.max(e, tail_end) + 1
  end
  return refs
end

local function scope_at_cursor()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  for _, ref in ipairs(parse_refs(line)) do
    if col >= ref.s and col <= ref.e then
      local chosen = #ref.segments
      for k = 1, #ref.segments - 1 do
        if col <= ref.starts[k] + #ref.segments[k] + 1 then
          chosen = k
          break
        end
      end
      local trimmed = {}
      for k = 1, chosen do
        trimmed[k] = ref.segments[k]
      end
      return trimmed, chosen == #ref.segments, ref.candidates
    end
  end
end

local function resolve_ref(segments, is_last, candidates, strict)
  if not is_last then
    return search_buffers(segments, false)
  end
  local probe = vim.deepcopy(segments)
  for _, cand in ipairs(candidates) do
    local variants = { cand }
    if strict then
      local stripped = (cand:gsub("[%.,;:!%?%)]+$", ""))
      if stripped ~= cand and stripped ~= "" then
        table.insert(variants, stripped)
      end
    end
    for _, v in ipairs(variants) do
      probe[#probe] = v
      local buf, lnum = search_buffers(probe, false)
      if buf then
        return buf, lnum
      end
    end
  end
  if strict then
    return nil
  end
  probe[#probe] = candidates[#candidates]
  return search_buffers(probe, true)
end

vim.api.nvim_set_hl(0, "UnresolvedRef", { undercurl = true, sp = "#a23a2b", fg = "#a23a2b" })
local ref_ns = vim.api.nvim_create_namespace "unresolved_refs"

local function norm(s)
  return (s:lower():gsub("[^%w]", ""))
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

local function tokens(s)
  local t = {}
  for w in s:lower():gmatch "%w+" do
    t[#t + 1] = w
  end
  return t
end

local function similarity(a, b)
  local ta, tb = tokens(a), tokens(b)
  if #ta == 0 or #tb == 0 then
    return 0
  end
  local used, matched = {}, 0
  local pending = {}
  for _, x in ipairs(ta) do
    local hit
    for j, y in ipairs(tb) do
      if not used[j] and x == y then
        hit = j
        break
      end
    end
    if hit then
      used[hit] = true
      matched = matched + 1
    else
      pending[#pending + 1] = x
    end
  end
  for _, x in ipairs(pending) do
    for j, y in ipairs(tb) do
      if not used[j] and #x >= 4 and #y >= 4 and lev(x, y) <= 1 then
        used[j] = true
        matched = matched + 1
        break
      end
    end
  end
  local p, r = matched / #ta, matched / #tb
  if p + r == 0 then
    return 0
  end
  return 2 * p * r / (p + r)
end

local function build_index()
  local items = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buflisted and vim.api.nvim_buf_get_name(buf):match "%.md$" then
      local stack, fenced = {}, false
      for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
        if line:match "^%s*```" or line:match "^%s*~~~" then
          fenced = not fenced
        elseif not fenced then
          local text = item_of_line(line)
          if text then
            text = unstrike(text)
            local indent = buf_indent(buf, line)
            while #stack > 0 and stack[#stack].indent >= indent do
              table.remove(stack)
            end
            table.insert(stack, { indent = indent, raw = text })
            local path = {}
            for _, entry in ipairs(stack) do
              table.insert(path, entry.raw)
            end
            table.insert(items, { buf = buf, lnum = lnum, path = path })
          end
        end
      end
    end
  end
  return items
end

local function suggest(ref, index)
  local full_words = #vim.split(ref.candidates[1], "%s+")
  local full_norm = norm(ref.candidates[1])
  local want = {}
  for k = 1, #ref.segments - 1 do
    want[k] = norm(ref.segments[k])
  end
  local found, seen = {}, {}
  for _, item in ipairs(index) do
    local path = item.path
    local leaf = path[#path]
    local leaf_norm = norm(leaf)
    if leaf_norm ~= "" then
      local parents_match = #path - 1 >= #want
      if parents_match then
        for k = 1, #want do
          if norm(path[#path - #want + k - 1]) ~= want[k] then
            parents_match = false
            break
          end
        end
      end
      local best = 0
      for _, cand in ipairs(ref.candidates) do
        local n = #vim.split(cand, "%s+")
        local s = similarity(cand, leaf) * (0.5 + 0.5 * n / full_words)
        if s > best then
          best = s
        end
      end
      local exact = full_norm == leaf_norm
      local score = exact and 1 or best
      if exact or (score >= 0.5 and (parents_match or score >= 0.8)) then
        local reason
        if exact and parents_match then
          reason = "case or underscore mismatch"
        elseif exact then
          reason = "same item under a different path"
        elseif parents_match then
          reason = "similar item in the same parent"
        else
          reason = "similar item under a different path"
        end
        local parts = {}
        for k = 1, #path - 1 do
          table.insert(parts, (path[k]:gsub("%s+", "_")))
        end
        table.insert(parts, leaf)
        local text = table.concat(parts, "::")
        if not seen[text] then
          seen[text] = true
          table.insert(found, {
            text = text,
            reason = reason,
            rank = score + (parents_match and 0.1 or 0),
            leaf = leaf,
          })
        end
      end
    end
  end
  table.sort(found, function(a, b)
    return a.rank > b.rank
  end)
  local limited = {}
  for i = 1, math.min(#found, 5) do
    limited[i] = found[i]
  end
  return limited
end

local fix_win
local fix_ns = vim.api.nvim_create_namespace "ref_fixes"

local function close_fixes()
  if fix_win and vim.api.nvim_win_is_valid(fix_win) then
    vim.api.nvim_win_close(fix_win, true)
  end
  fix_win = nil
end

local function pick_fix(choices, on_choice)
  close_fixes()
  local ld = require "keybinds.leafdiff"
  local prev = vim.api.nvim_get_current_win()
  local lines = {}
  for i, c in ipairs(choices) do
    lines[i] = ("L%d  %s  ->  %s  (%s)"):format(c.u.lnum, c.u.text, c.s.text, c.s.reason)
  end
  local fbuf = vim.api.nvim_create_buf(false, true)
  vim.bo[fbuf].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(fbuf, 0, -1, false, lines)
  for i, c in ipairs(choices) do
    local old, new = c.u.text, c.s.text
    local head = #("L%d  "):format(c.u.lnum)
    local new_off = head + #old + 6
    local ta, tb = ld.tokenize(old), ld.tokenize(new)
    local ca, cb = ld.diff_tokens(ta, tb)
    for _, r in ipairs(ld.changed_ranges(ta, ca, old)) do
      vim.api.nvim_buf_set_extmark(fbuf, fix_ns, i - 1, head + r[1] - 1, { end_col = head + r[2], hl_group = "LeafDiffOldBit" })
    end
    for _, r in ipairs(ld.changed_ranges(tb, cb, new)) do
      vim.api.nvim_buf_set_extmark(fbuf, fix_ns, i - 1, new_off + r[1] - 1, { end_col = new_off + r[2], hl_group = "LeafDiffNewBit" })
    end
  end
  vim.bo[fbuf].modifiable = false
  vim.cmd("botright " .. math.min(#lines, 12) .. "split")
  fix_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(fix_win, fbuf)
  vim.wo[fix_win].cursorline = true
  vim.wo[fix_win].number = false
  vim.wo[fix_win].signcolumn = "no"
  local function leave()
    close_fixes()
    if vim.api.nvim_win_is_valid(prev) then
      vim.api.nvim_set_current_win(prev)
    end
  end
  vim.keymap.set("n", "<CR>", function()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    leave()
    on_choice(choices[row])
  end, { buffer = fbuf })
  vim.keymap.set("n", "q", leave, { buffer = fbuf })
  vim.keymap.set("n", "<Esc>", leave, { buffer = fbuf })
end

local function offer_fixes(buf, unresolved, rerun)
  local index = build_index()
  local choices = {}
  for _, u in ipairs(unresolved) do
    for _, s in ipairs(suggest(u.ref, index)) do
      table.insert(choices, { u = u, s = s })
    end
  end
  if #choices == 0 then
    return
  end
  pick_fix(choices, function(choice)
    if not choice or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local ref, lnum = choice.u.ref, choice.u.lnum
    local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1]
    local words = vim.split(choice.s.leaf, "%s+")
    local stop = ref.e
    local used = {}
    for _ = 2, #words do
      local ws, we = line:find("^%s+%S+", stop + 1)
      if not ws then
        break
      end
      local tok = vim.trim(line:sub(ws, we))
      local core = tok:match "^(.-)[%.,;:!%?%)]*$"
      local a = norm(core)
      local hit
      for j, w in ipairs(words) do
        local b = norm(w)
        if not used[j] and (a == b or (#a >= 4 and #b >= 4 and lev(a, b) <= 1)) then
          hit = j
          break
        end
      end
      if not hit then
        break
      end
      used[hit] = true
      stop = we - (#tok - #core)
    end
    vim.api.nvim_buf_set_text(buf, lnum - 1, ref.s - 1, lnum - 1, stop, { choice.s.text })
    rerun()
  end)
end

local function find_md_file(name)
  local target = name .. ".md"
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    local p = vim.api.nvim_buf_get_name(b)
    if p ~= "" and vim.fn.fnamemodify(p, ":t") == target then
      return p
    end
  end
  local dir = vim.fn.expand "%:p:h"
  for _, base in ipairs { dir, vim.fn.getcwd() } do
    local direct = base .. "/" .. target
    if vim.uv.fs_stat(direct) then
      return direct
    end
    local found = vim.fn.findfile(target, base .. "/**")
    if found ~= "" then
      return vim.fn.fnamemodify(found, ":p")
    end
  end
end

local function file_ref_exists(ref)
  if #ref.segments < 2 then
    return false
  end
  local path = find_md_file(ref.segments[1])
  if not path then
    return false
  end
  local marker = table.concat(ref.segments, "::", 2)
  local lines
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
    lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  else
    local ok, read = pcall(vim.fn.readfile, path)
    lines = ok and read or {}
  end
  for _, text in ipairs(lines) do
    if text:find(marker, 1, true) then
      return true
    end
  end
  return false
end

local function file_ref_exists(ref)
  if #ref.segments < 2 then
    return false
  end
  local path = find_md_file(ref.segments[1])
  if not path then
    return false
  end
  local marker = table.concat(ref.segments, "::", 2)
  local lines
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
    lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  else
    local ok, read = pcall(vim.fn.readfile, path)
    lines = ok and read or {}
  end
  for _, text in ipairs(lines) do
    if text:find(marker, 1, true) then
      return true
    end
  end
  return false
end

vim.api.nvim_set_hl(0, "UnresolvedRef", { undercurl = true, sp = "#a23a2b", fg = "#a23a2b" })
local ref_ns = vim.api.nvim_create_namespace "unresolved_refs"

local function check_refs(first, last, with_fixes)
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_clear_namespace(buf, ref_ns, 0, -1)
  local fenced = false
  local total, found = 0, 0
  local unresolved = {}
  for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, last, false)) do
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced and lnum >= first then
      for _, ref in ipairs(parse_refs(line)) do
        total = total + 1
        if resolve_ref(ref.segments, true, ref.candidates, true) or file_ref_exists(ref) then
          found = found + 1
        else
          table.insert(unresolved, { lnum = lnum, ref = ref, text = line:sub(ref.s, ref.e) })
          vim.api.nvim_buf_set_extmark(buf, ref_ns, lnum - 1, ref.s - 1, {
            end_col = ref.e,
            hl_group = "UnresolvedRef",
            priority = 400,
          })
        end
      end
    end
  end
  if found < total then
    vim.api.nvim_create_autocmd("TextChanged", {
      buffer = buf,
      once = true,
      callback = function()
        vim.api.nvim_buf_clear_namespace(buf, ref_ns, 0, -1)
      end,
    })
  end
  print(("[%d/%d]"):format(found, total))
  if with_fixes then
    if #unresolved > 0 then
      local qf = {}
      for _, u in ipairs(unresolved) do
        local text = vim.api.nvim_buf_get_lines(buf, u.lnum - 1, u.lnum, false)[1] or ""
        qf[#qf + 1] = { bufnr = buf, lnum = u.lnum, col = u.ref.s, text = vim.trim(text) }
      end
      vim.fn.setqflist({}, " ", { title = "Unresolved references", items = qf })
      vim.schedule(function()
        offer_fixes(buf, unresolved, function()
          check_refs(first, last, true)
        end)
      end)
    elseif vim.fn.getqflist({ title = 1 }).title == "Unresolved references" then
      vim.cmd "cclose"
    end
  end
end

local function define_used_hl()
  local ok, colors = pcall(function()
    return require("base46").get_theme_tb "base_30"
  end)
  colors = ok and colors or {}
  vim.api.nvim_set_hl(0, "ReferencedItem", { undercurl = true, sp = colors.pink or "#AB4637" })
end

define_used_hl()
vim.api.nvim_create_autocmd("ColorScheme", { callback = define_used_hl })

local used_ns = vim.api.nvim_create_namespace "referenced_items"

local function clear_used()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then
      vim.api.nvim_buf_clear_namespace(b, used_ns, 0, -1)
    end
  end
end

local function mark_used(first, last)
  clear_used()
  local buf = vim.api.nvim_get_current_buf()
  local fenced = false
  local refs, seen, items = 0, {}, 0
  for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, last, false)) do
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced and lnum >= first then
      for _, ref in ipairs(parse_refs(line)) do
        refs = refs + 1
        local tbuf, tlnum = resolve_ref(ref.segments, true, ref.candidates)
        if tbuf then
          local key = tbuf .. ":" .. tlnum
          if not seen[key] then
            seen[key] = true
            items = items + 1
            local target = vim.api.nvim_buf_get_lines(tbuf, tlnum - 1, tlnum, false)[1] or ""
            local start = target:match "^%s*[%*%-%+]%s+()" or target:match "^%s*%d+[.)]%s+()" or 1
            vim.api.nvim_buf_set_extmark(tbuf, used_ns, tlnum - 1, start - 1, {
              end_col = #target,
              hl_group = "ReferencedItem",
              priority = 400,
            })
          end
        end
      end
    end
  end
  print(("[%d/%d]"):format(items, refs))
end

vim.keymap.set("n", "<Leader>wcu", function()
  mark_used(1, vim.api.nvim_buf_line_count(0))
end, { desc = "Underline referenced list items for file" })

vim.keymap.set("x", "<Leader>wcu", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  mark_used(first, last)
end, { desc = "Underline referenced list items for selection" })

vim.keymap.set("n", "<Leader>wcc", function()
  clear_used()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then
      vim.api.nvim_buf_clear_namespace(b, ref_ns, 0, -1)
    end
  end
end, { desc = "Clear reference underlines" })

vim.keymap.set("n", "<Leader>wcr", function()
  check_refs(1, vim.api.nvim_buf_line_count(0))
end, { desc = "Count resolvable list references in file" })

vim.keymap.set("x", "<Leader>wcr", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  check_refs(first, last)
end, { desc = "Count resolvable list references in selection" })

vim.keymap.set("n", "<Leader>wch", function()
  check_refs(1, vim.api.nvim_buf_line_count(0), true)
end, { desc = "Check references and suggest fixes in file" })

vim.keymap.set("x", "<Leader>wch", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  check_refs(first, last, true)
end, { desc = "Check references and suggest fixes in selection" })


local function jump_file_ref()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  for _, ref in ipairs(parse_refs(line)) do
    if col >= ref.s and col <= ref.e then
      local path = find_md_file(ref.segments[1])
      if path then
        local marker = table.concat(ref.segments, "::", 2)
        local buf = vim.fn.bufadd(path)
        vim.fn.bufload(buf)
        vim.cmd "normal! m'"
        vim.api.nvim_set_current_buf(buf)
        local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
        local fenced = false
        local header_hit, any_hit
        for lnum, text in ipairs(lines) do
          if text:match "^%s*```" or text:match "^%s*~~~" then
            fenced = not fenced
          end
          local s = text:find(marker, 1, true)
          if s then
            if not fenced and text:match "^#+%s" then
              header_hit = { lnum, s - 1 }
              break
            end
            any_hit = any_hit or { lnum, s - 1 }
          end
        end
        local hit = header_hit or any_hit
        if hit then
          vim.api.nvim_win_set_cursor(0, hit)
          vim.cmd "normal! zvzz"
          return true
        end
        vim.notify("Marker not found in " .. path .. ": " .. marker, vim.log.levels.WARN)
        return true
      end
    end
  end
  return false
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(args)
    vim.keymap.set("n", "gd", function()
      local segments, is_last, candidates = scope_at_cursor()
      if not segments then
        vim.cmd "normal! gd"
        return
      end
      local buf, lnum
      if is_last then
        local probe = vim.deepcopy(segments)
        for _, cand in ipairs(candidates) do
          probe[#probe] = cand
          buf, lnum = search_buffers(probe, false)
          if buf then
            break
          end
        end
        if not buf then
          probe[#probe] = candidates[#candidates]
          buf, lnum = search_buffers(probe, true)
        end
      else
        buf, lnum = search_buffers(segments, false)
      end
      if not buf then
        if jump_file_ref() then
          return
        end
        vim.notify("Scope not found: " .. table.concat(segments, "::"), vim.log.levels.WARN)
        return
      end
      vim.cmd "normal! m'"
      if buf ~= vim.api.nvim_get_current_buf() then
        vim.api.nvim_set_current_buf(buf)
      end
      local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1]
      vim.api.nvim_win_set_cursor(0, { lnum, line:find "%S" - 1 })
      vim.cmd "normal! zvzz"
    end, { buffer = args.buf, desc = "Jump to list item for scope" })
  end,
})

local function item_path(row)
  local current = list_item_text(row)
  if not current then
    return nil
  end
  local parts = {}
  local level = vim.fn.indent(row)
  for lnum = row - 1, 1, -1 do
    if level == 0 then
      break
    end
    local text = list_item_text(lnum)
    if text then
      local indent = vim.fn.indent(lnum)
      if indent < level then
        table.insert(parts, 1, (text:gsub("%s+", "_")))
        level = indent
      end
    end
  end
  table.insert(parts, current)
  return table.concat(parts, "::")
end

vim.keymap.set("n", "yc", function()
  local result = item_path(vim.api.nvim_win_get_cursor(0)[1])
  if not result then
    return
  end
  vim.fn.setreg('"', result)
  vim.fn.setreg("+", result)
  vim.notify(result)
end, { desc = "Copy list item path" })

vim.keymap.set("x", "<Leader>yc", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  local rows = {}
  for lnum = first, last do
    if list_item_text(lnum) then
      rows[#rows + 1] = lnum
    end
  end
  local lines = {}
  for i, lnum in ipairs(rows) do
    local nxt = rows[i + 1]
    if not (nxt and vim.fn.indent(nxt) > vim.fn.indent(lnum)) then
      lines[#lines + 1] = "* " .. item_path(lnum)
    end
  end
  if #lines == 0 then
    return
  end
  local result = table.concat(lines, "\n")
  vim.fn.setreg('"', result, "l")
  vim.fn.setreg("+", result, "l")
  vim.notify(("Copied %d references"):format(#lines))
end, { desc = "Copy list item paths for selection" })



local function md_buffers()
  local current = vim.api.nvim_get_current_buf()
  local order = { current }
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if buf ~= current and vim.bo[buf].buflisted and vim.api.nvim_buf_get_name(buf):match "%.md$" then
      if not vim.api.nvim_buf_is_loaded(buf) then
        vim.fn.bufload(buf)
      end
      table.insert(order, buf)
    end
  end
  return order
end

local function ref_hits_target(ref, target_buf, target_lnum, target_raw)
  local n = #ref.segments
  for k = 1, n do
    local possible
    if k < n then
      possible = (target_raw:gsub("%s+", "_")) == ref.segments[k]
    else
      possible = target_raw:sub(1, #ref.segments[n]) == ref.segments[n]
    end
    if possible then
      local trimmed = {}
      for i = 1, k do
        trimmed[i] = ref.segments[i]
      end
      local buf, lnum
      if k < n then
        buf, lnum = search_buffers(trimmed, false)
      else
        buf, lnum = resolve_ref(trimmed, true, ref.candidates)
      end
      if buf == target_buf and lnum == target_lnum then
        return true
      end
    end
  end
  return false
end

local function find_references()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local text = list_item_text(row)
  if not text then
    return nil
  end
  text = unstrike(text)
  local target_buf = vim.api.nvim_get_current_buf()
  local items = {}
  for _, buf in ipairs(md_buffers()) do
    local fenced = false
    for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
      if line:match "^%s*```" or line:match "^%s*~~~" then
        fenced = not fenced
      elseif not fenced then
        for _, ref in ipairs(parse_refs(line)) do
          if ref_hits_target(ref, target_buf, row, text) then
            table.insert(items, { bufnr = buf, lnum = lnum, col = ref.s, text = vim.trim(line) })
            break
          end
        end
      end
    end
  end
  return items, text
end

-- note to self: this only gets references to the children of the list item hovered, not
-- references the item itself. this behaviour makes sense, as standing at the root node
-- of a tree which is usually 1 word, should get references to all intermediates and leaves
-- rather than references to that single word, which could be unrelated to the list itself
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(args)
    vim.keymap.set("n", "grr", function()
      local items, text = find_references()
      if not items then
        vim.lsp.buf.references()
        return
      end
      if #items == 0 then
        vim.notify("No references to: " .. text, vim.log.levels.WARN)
        return
      end
      vim.fn.setqflist({}, " ", { title = "References: " .. text, items = items })
      vim.cmd "copen"
    end, { buffer = args.buf, desc = "Display references to list item" })
  end,
})
