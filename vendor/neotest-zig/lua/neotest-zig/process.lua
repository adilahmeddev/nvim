-- Windows jobstart with a PTY can send Zig's stderr to the parent console.
-- Keep the runner protocol and diagnostics in one binary-safe output file.
return function(spec)
  local nio = require 'nio'
  nio.scheduler()
  local output = vim.fn.tempname()
  local file = assert(io.open(output, 'wb'))
  local done = nio.control.future()
  local panel
  local function refresh()
    if not panel or not vim.api.nvim_win_is_valid(panel.win) then
      return
    end
    local lines = vim.fn.readfile(output)
    local groups = { passed = 'DiagnosticOk', failed = 'DiagnosticError', skipped = 'DiagnosticWarn' }
    local highlights = {}
    for i, line in ipairs(lines) do
      line = line:gsub('\n', ' '):gsub('\27%[[%d;]*m', '')
      local name = line:match '^NEOTEST%-BEGIN (.+)'
      local status, ns = line:match '^NEOTEST%-END (%w+) (%d+)'
      if name then
        line, highlights[i] = name, 'Title'
      elseif status then
        line, highlights[i] = ('%s · %.2f ms'):format(status, tonumber(ns) / 1e6), groups[status]
      elseif line:find 'error:' then
        highlights[i] = 'DiagnosticError'
      end
      lines[i] = line
    end
    panel:render(lines)
    for i, group in pairs(highlights) do
      panel:highlight(i, 0, #lines[i], group)
    end
  end
  local function append(err, data)
    if data or err then
      file:write(data or err)
      file:flush()
    end
  end
  local ok, process = pcall(vim.system, spec.command, { cwd = spec.cwd, env = spec.env, stdout = append, stderr = append }, function(r)
    file:close()
    done.set(r.code)
    if panel then
      vim.schedule(refresh)
    end
  end)
  if not ok then
    file:write(tostring(process))
    file:close()
    done.set(1)
  end
  return {
    output = function()
      return output
    end,
    result = function()
      return done.wait()
    end,
    is_complete = done.is_set,
    stop = function()
      if ok and not done.is_set() then
        process:kill(15)
      end
    end,
    attach = function()
      vim.schedule(function()
        if panel then
          panel:close()
        end
        panel = require('custom.panel').open { title = 'Zig test output', ft = 'log' }
        refresh()
      end)
    end,
  }
end
