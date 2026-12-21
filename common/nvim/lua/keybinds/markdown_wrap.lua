-- wrapping text
local function is_title(line)
  local body = line:match "^%s*(.-)%s*$"
  for _, mark in ipairs { "***", "___", "**", "__", "*", "_" } do
    local inner = body:match("^" .. vim.pesc(mark) .. "([^%*_]+)" .. vim.pesc(mark) .. "$")
    if inner and inner:match "%S" then
      return true
    end
  end
  return false
end

local title_ns = vim.api.nvim_create_namespace "centered_titles"

local function in_indented_code(root, row)
  local node = root:named_descendant_for_range(row, 4, row, 4)
  while node do
    if node:type() == "indented_code_block" then
      return true
    end
    node = node:parent()
  end
  return false
end

local function define_title_hl()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local base = { fg = normal.fg, bg = normal.bg }
  vim.api.nvim_set_hl(0, "CenteredTitleBold", vim.tbl_extend("force", base, { bold = true }))
  vim.api.nvim_set_hl(0, "CenteredTitleItalic", vim.tbl_extend("force", base, { italic = true }))
  vim.api.nvim_set_hl(0, "CenteredTitleBoldItalic", vim.tbl_extend("force", base, { bold = true, italic = true }))
end

define_title_hl()
vim.api.nvim_create_autocmd("ColorScheme", { callback = define_title_hl })

local function title_group(line)
  local body = line:match "^%s*(.-)%s*$"
  if body:match "^%*%*%*" or body:match "^___" then
    return "CenteredTitleBoldItalic"
  elseif body:match "^%*%*" or body:match "^__" then
    return "CenteredTitleBold"
  end
  return "CenteredTitleItalic"
end

local function conceal_markers(buf, row, line)
  local body = line:match "^%s*(.-)%s*$"
  local lead = #line:match "^%s*"
  for _, mark in ipairs { "***", "___", "**", "__", "*", "_" } do
    local n = #mark
    if #body > 2 * n and body:sub(1, n) == mark and body:sub(-n) == mark then
      vim.api.nvim_buf_set_extmark(buf, title_ns, row, lead, { end_col = lead + n, conceal = "" })
      vim.api.nvim_buf_set_extmark(buf, title_ns, row, lead + #body - n, { end_col = lead + #body, conceal = "" })
      return
    end
  end
end

local function mark_titles(buf)
  vim.api.nvim_buf_clear_namespace(buf, title_ns, 0, -1)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
  if not ok or not parser then
    return
  end
  local root = parser:parse()[1]:root()
  for i, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    if line:match "^%s%s%s%s" and is_title(line) and in_indented_code(root, i - 1) then
      vim.api.nvim_buf_set_extmark(buf, title_ns, i - 1, 0, {
        end_col = #line,
        hl_group = title_group(line),
        priority = 300,
      })
      conceal_markers(buf, i - 1, line)
    end
  end
end

vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "TextChanged" }, {
  callback = function(args)
    if vim.bo[args.buf].filetype == "markdown" then
      mark_titles(args.buf)
    end
  end,
})

local function is_prose(line)
  if line:match "^%s*$" then
    return false
  end
  if line:match "^%s*|" or line:match "^%s*#+%s" or line:match "^%s*>" or line:match "^%s*<" then
    return false
  end
  if line:match "^%s*([-*_])%s*%1%s*%1[%s%-%*_]*$" then
    return false
  end
  local body = line:match "^%s*[%*%-%+]%s+(.-)%s*$" or line:match "^%s*%d+[.)]%s+(.-)%s*$" or line
  return not is_title(body)
end

local function center_titles(first, last, width)
  local fenced = false
  for lnum, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, last, false)) do
    if line:match "^%s*```" or line:match "^%s*~~~" then
      fenced = not fenced
    elseif not fenced and lnum >= first then
      local is_target = is_title(line) and not line:match "^%s*[%*%-%+]%s" and not line:match "^%s*%d+[.)]%s"
      -- is_target = is_target or line:match "^%s*#+%s"
      if is_target then
        local text = line:match "^%s*(.-)%s*$"
        local pad = math.max(0, math.floor((width - vim.fn.strdisplaywidth(text)) / 2))
        vim.api.nvim_buf_set_lines(0, lnum - 1, lnum, false, { string.rep(" ", pad) .. text })
      end
    end
  end
end



local tw_range = { 70, 85 }

local function starts_block(w)
  return w:match "^[%*%+%-=]+$" ~= nil
    or w:match "^___+$" ~= nil
    or w:match "^%d+[.)]$" ~= nil
    or w:match "^#+$" ~= nil
    or w:match "^[>|<]" ~= nil
    or w:match "^```" ~= nil
    or w:match "^~~~" ~= nil
end

local function chunk(words)
  local out = {}
  for _, w in ipairs(words) do
    if #out > 0 and starts_block(w) then
      out[#out] = out[#out] .. " " .. w
    else
      out[#out + 1] = w
    end
  end
  return out
end

local function wrap_block(block, width)
  local words = chunk(block.raw)
  local first = block.indent .. (block.marker and (block.marker .. " ") or "")
  local rest = block.marker and (block.indent .. string.rep(" ", #block.marker + 1)) or block.indent
  if #words == 0 then
    return { (first:gsub("%s+$", "")) }
  end
  local out, cur = {}, first
  local curw, restw = vim.fn.strdisplaywidth(first), vim.fn.strdisplaywidth(rest)
  local fresh = true
  for _, w in ipairs(words) do
    local ww = vim.fn.strdisplaywidth(w)
    if fresh then
      cur, curw, fresh = cur .. w, curw + ww, false
    elseif curw + 1 + ww <= width then
      cur, curw = cur .. " " .. w, curw + 1 + ww
    else
      out[#out + 1] = cur
      cur, curw = rest .. w, restw + ww
    end
  end
  out[#out + 1] = cur
  return out
end

local function wrap_lines(lines, width)
  local blocks = {}
  for _, line in ipairs(lines) do
    local indent, marker, text = line:match "^(%s*)([%*%-%+])%s+(.*)$"
    if not indent then
      indent, marker, text = line:match "^(%s*)(%d+[.)])%s+(.*)$"
    end
    local cur
    if indent then
      cur = { indent = indent, marker = marker, raw = {} }
      blocks[#blocks + 1] = cur
    else
      cur = blocks[#blocks]
      if not cur then
        cur = { indent = line:match "^%s*", raw = {} }
        blocks[1] = cur
      end
      text = line
    end
    for w in text:gmatch "%S+" do
      cur.raw[#cur.raw + 1] = w
    end
  end
  local out, total, count = {}, 0, 0
  for _, block in ipairs(blocks) do
    local wrapped = wrap_block(block, width)
    for i, l in ipairs(wrapped) do
      out[#out + 1] = l
      if i < #wrapped then
        local gap = width - vim.fn.strdisplaywidth(l)
        total = total + gap * gap
        count = count + 1
      end
    end
  end
  return out, total, count
end

local function wrap_selection(count, center)
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  local lines = vim.api.nvim_buf_get_lines(0, 0, last, false)
  local fenced = false
  local ranges = {}
  local open
  for lnum, line in ipairs(lines) do
    local is_fence = line:match "^%s*```" or line:match "^%s*~~~"
    local ok = false
    if is_fence then
      fenced = not fenced
    elseif not fenced and lnum >= first then
      ok = is_prose(line)
    end
    if ok then
      open = open or lnum
    elseif open then
      table.insert(ranges, { open, lnum - 1 })
      open = nil
    end
  end
  if open then
    table.insert(ranges, { open, last })
  end

  local width = count
  if #ranges > 0 then
    local originals = {}
    for i, r in ipairs(ranges) do
      originals[i] = vim.api.nvim_buf_get_lines(0, r[1] - 1, r[2], false)
    end
    if count == 0 then
      local best
      for w = tw_range[2], tw_range[1], -1 do
        local total, n = 0, 0
        for _, old in ipairs(originals) do
          local _, t, c = wrap_lines(old, w)
          total, n = total + t, n + c
        end
        local score = n > 0 and total / n or 0
        if not best or score < best then
          best, width = score, w
        end
      end
      vim.notify("Wrapped at " .. width)
    end
    for i = #ranges, 1, -1 do
      local new = wrap_lines(originals[i], width)
      if not vim.deep_equal(new, originals[i]) then
        vim.api.nvim_buf_set_lines(0, ranges[i][1] - 1, ranges[i][2], false, new)
      end
      last = last + #new - #originals[i]
    end
  elseif width == 0 then
    width = math.floor((tw_range[1] + tw_range[2]) / 2)
  end

  if center then
    center_titles(first, last, width)
  end
  vim.api.nvim_win_set_cursor(0, { first, 0 })
end

vim.keymap.set("x", "tw", function()
  wrap_selection(vim.v.count, false)
end, { desc = "Rewrap/align text prose in selected lines" })

vim.keymap.set("x", "taw", function()
  wrap_selection(vim.v.count, true)
end, { desc = "Rewrap/align text prose & then center titles" })
