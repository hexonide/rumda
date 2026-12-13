-- Markdown formatting keymaps (accessed via <Leader>w)
vim.keymap.set("v", "<Leader>wb", 'c**<C-r>"**<Esc>', { desc = "Bold selection" })
vim.keymap.set("v", "<Leader>wi", 'c*<C-r>"*<Esc>', { desc = "Italic selection" })
vim.keymap.set("v", "<Leader>wu", 'c_<C-r>"_<Esc>', { desc = "Underline/emphasis selection" })
vim.keymap.set("v", "<Leader>wl", '"zc[<C-r>z]()<Esc>i', { desc = "Create link (add URL)" })
vim.keymap.set("v", "<Leader>ws", 'c~~<C-r>"~~<Esc>', { desc = "Strikethrough" })

-- Text wrappers (accessed via <Leader>w)
vim.keymap.set("v", "<Leader>w[", 'c_[<C-r>"]_<Esc>', { desc = "Wrap in _[text]_" })
vim.keymap.set("v", "<Leader>w(", 'c(<C-r>")<Esc>', { desc = "Wrap in (text)" })
vim.keymap.set("v", "<Leader>w{", 'c{<C-r>"}<Esc>', { desc = "Wrap in {text}" })
vim.keymap.set("v", "<Leader>w]", 'c[<C-r>"]<Esc>', { desc = "Wrap in [text]" })
vim.keymap.set("v", '<Leader>w"', 'c"<C-r>""<Esc>', { desc = 'Wrap in "text"' })
vim.keymap.set("v", "<Leader>w'", "c'<C-r>\"'<Esc>", { desc = "Wrap in 'text'" })
vim.keymap.set("v", "<Leader>w<", 'c<<C-r>"><Esc>', { desc = "Wrap in <text>" })
vim.keymap.set("v", "<Leader>w`", 'c`<C-r>"`<Esc>', { desc = "Wrap in `text`" })

-- unwrap strikethrough
vim.keymap.set("v", "<Leader>wS", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  for lnum = first, last do
    local line = vim.fn.getline(lnum)
    local stripped = line:gsub("~~(.-)~~", "%1")
    if stripped ~= line then
      vim.fn.setline(lnum, stripped)
    end
  end
end, { desc = "Remove strikethrough from selected lines" })

-- strikethrough on block
vim.keymap.set("x", "<Leader>ws", function()
  local mode = vim.fn.mode()
  if mode == "v" then
    vim.cmd('normal! c~~\18"~~\27')
    return
  end
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  for lnum = first, last do
    local line = vim.fn.getline(lnum)
    local prefix, text = line:match "^(%s*[%*%-%+]%s+)(.-)%s*$"
    if not prefix then
      prefix, text = line:match "^(%s*%d+[.)]%s+)(.-)%s*$"
    end
    if prefix and text ~= "" and not text:match "^~~.*~~$" then
      vim.fn.setline(lnum, prefix .. "~~" .. text .. "~~")
    end
  end
end, { desc = "Strikethrough selection, or list items in line mode & block mode" })

-- count strikethrough
local function strike_count(first, last)
  local lines = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
  local units, cur, cur_indent = {}, nil, nil
  for _, line in ipairs(lines) do
    if line:match "%S" then
      local indent = #line:match "^%s*"
      local is_item = line:match "^%s*[%*%-%+]%s" or line:match "^%s*%d+[.)]%s"
      if cur and cur_indent and not is_item and indent > cur_indent then
        cur[#cur + 1] = line
      else
        cur = { line }
        cur_indent = is_item and indent or nil
        units[#units + 1] = cur
      end
    else
      cur, cur_indent = nil, nil
    end
  end
  local struck = 0
  for _, unit in ipairs(units) do
    if table.concat(unit, "\n"):find "~~.-~~" then
      struck = struck + 1
    end
  end
  print(("[%d/%d]"):format(struck, #units))
end

vim.keymap.set("v", "<Leader>wcs", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  strike_count(first, last)
end, { desc = "Count strikethrough lines in selection" })

-- Code block
vim.keymap.set("n", "<Leader>wcb", "i```<CR>```<Esc>O", { desc = "Code block" })

-- Subscript and superscript
vim.keymap.set("v", "<Leader>wd", 'c<sub><C-r>"</sub><Esc>', { desc = "Subscript (wrap in <sub>)" })
vim.keymap.set("v", "<Leader>wD", 'c<sup><C-r>"</sup><Esc>', { desc = "Superscript (wrap in <sup>)" })

-- Collapsible details block (selection becomes hidden)
vim.keymap.set(
  "v",
  "<Leader>wx",
  'c<details><CR><summary>collapsible</summary><CR><C-r>"<CR></details><Esc>',
  { desc = "Wrap in <details> (selection is collapsed)" }
)
