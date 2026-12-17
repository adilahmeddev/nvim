-- Windows jobstart with a PTY can send Zig's stderr to the parent console.
-- Keep the runner protocol and diagnostics in one binary-safe output file.
return function(spec)
  local nio = require 'nio'
  nio.scheduler()
  local output = vim.fn.tempname()
  local file = assert(io.open(output, 'wb'))
  local done = nio.control.future()
  local function append(err, data)
    if data or err then
      file:write(data or err)
      file:flush()
    end
  end
  local ok, process = pcall(vim.system, spec.command, { cwd = spec.cwd, env = spec.env, stdout = append, stderr = append }, function(r)
    file:close()
    done.set(r.code)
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
        vim.cmd.view(vim.fn.fnameescape(output))
      end)
    end,
  }
end
