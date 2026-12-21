local month_index = { jan = 1, feb = 2, mar = 3, apr = 4, may = 5, jun = 6, jul = 7, aug = 8, sep = 9, oct = 10, nov = 11, dec = 12 }

local function clean(s)
  s = s:gsub("%s+//.*$", "")
  s = s:gsub("~~", ""):gsub("%*%*", ""):gsub("__", ""):gsub("`", "")
  s = s:gsub("%s+", " ")
  s = vim.trim(s)
  s = s:gsub("[:%s]+$", "")
  return s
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

local function add(day, lnum, msg, level)
  day.errors[#day.errors + 1] = { lnum = lnum, msg = msg, level = level or "error" }
end

local function pct(x, y)
  return y > 0 and ("%.1f%%"):format(100 * x / y) or "n/a"
end

local function fmt(x, y)
  return ("`(%d/%d)`"):format(x, y)
end

local function pad(s, w)
  return s .. string.rep(" ", w - vim.fn.strdisplaywidth(s))
end

return { month_index = month_index, clean = clean, lev = lev, add = add, pct = pct, fmt = fmt, pad = pad }
