local state = require "keybinds.campaign.state"
local analyze = require "keybinds.campaign.analyze"
local render = require "keybinds.campaign.render"

local ns = vim.api.nvim_create_namespace "campaign_report_range"

local function set_marks(src, first, last)
  vim.api.nvim_buf_clear_namespace(src, ns, 0, -1)
  local count = vim.api.nvim_buf_line_count(src)
  state.first_id = vim.api.nvim_buf_set_extmark(src, ns, first - 1, 0, {})
  state.to_end = last >= count
  state.last_id = (not state.to_end) and vim.api.nvim_buf_set_extmark(src, ns, last, 0, {}) or nil
end

local function get_range(src)
  local fpos = vim.api.nvim_buf_get_extmark_by_id(src, ns, state.first_id, {})
  if #fpos == 0 then
    return nil
  end
  if state.to_end then
    return fpos[1] + 1, vim.api.nvim_buf_line_count(src)
  end
  local lpos = vim.api.nvim_buf_get_extmark_by_id(src, ns, state.last_id, {})
  if #lpos == 0 then
    return nil
  end
  return fpos[1] + 1, lpos[1]
end

local function jump(lnum)
  local src = state.src
  if not src or not vim.api.nvim_buf_is_valid(src) then
    return
  end
  local win = vim.fn.bufwinid(src)
  if win == -1 then
    vim.cmd "topleft split"
    vim.api.nvim_win_set_buf(0, src)
  else
    vim.api.nvim_set_current_win(win)
  end
  vim.api.nvim_win_set_cursor(0, { math.min(lnum, vim.api.nvim_buf_line_count(src)), 0 })
  vim.cmd "normal! zvzz"
end

local rerun

local function ensure_buf()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
    return state.buf
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "markdown"
  pcall(vim.api.nvim_buf_set_name, buf, "CampaignReport")
  local function row_info()
    return state.rows[vim.api.nvim_win_get_cursor(0)[1]]
  end
  vim.keymap.set("n", "<CR>", function()
    local info = row_info()
    if info and info.lnum then
      jump(info.lnum)
    end
  end, { buffer = buf })
  vim.keymap.set("n", "i", function()
    local info = row_info()
    if info and info.key then
      state.ignored[info.key] = not state.ignored[info.key] or nil
      rerun()
    end
  end, { buffer = buf })
  vim.keymap.set("n", "I", function()
    state.ignored = {}
    rerun()
  end, { buffer = buf })
  vim.keymap.set("n", "r", function()
    rerun()
  end, { buffer = buf })
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })
  state.buf = buf
  return buf
end

local function show(src, first, last)
  local lines, rows = render(analyze(src, first, last))
  local buf = ensure_buf()
  local win = vim.fn.bufwinid(buf)
  local row = win ~= -1 and vim.api.nvim_win_get_cursor(win)[1] or 1
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  state.rows = rows
  if win == -1 then
    vim.cmd "botright 28split"
    vim.api.nvim_win_set_buf(0, buf)
  else
    vim.api.nvim_win_set_cursor(win, { math.min(row, #lines), 0 })
  end
end

rerun = function()
  local src = state.src
  if not src or not vim.api.nvim_buf_is_valid(src) then
    return
  end
  local first, last = get_range(src)
  if not first then
    vim.notify("CampaignReport: the original range was edited away, run it again", vim.log.levels.WARN)
    return
  end
  show(src, first, last)
end

local function start(src, first, last)
  state.src = src
  set_marks(src, first, last)
  show(src, first, last)
end

vim.api.nvim_create_user_command("CampaignReport", function(o)
  local src = vim.api.nvim_get_current_buf()
  local first, last = 1, vim.api.nvim_buf_line_count(src)
  if o.range > 0 then
    first, last = o.line1, o.line2
  end
  start(src, first, last)
end, { range = true, desc = "Count repeated targets over a range of day entries" })

vim.keymap.set("x", "<Leader>wcm", function()
  local first = vim.fn.line "v"
  local last = vim.fn.line "."
  if first > last then
    first, last = last, first
  end
  vim.cmd "normal! \27"
  start(vim.api.nvim_get_current_buf(), first, last)
end, { desc = "Campaign report for selected days" })

