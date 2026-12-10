-- Local AI autocomplete + chat for Neovim 0.9+, backed by Ollama.
--
-- Ghost-text completion: pauses in insert mode ask a fill-in-the-middle
-- model (qwen2.5-coder base) for what goes at the cursor. <Tab> accepts,
-- typing anything else discards it. Nothing leaves this machine.
--
-- Commands:
--   :LocalCompleteToggle   turn automatic suggestions on/off
--   :LocalChat [model]     open a chat with the chat model in a side split

local M = {}

M.config = {
  url = 'http://127.0.0.1:11434/api/generate',
  model = 'qwen2.5-coder:3b-base',
  -- defiant-fable with an 8K context, small enough to share the GPU with
  -- the autocomplete model (created from a two-line Modelfile).
  chat_model = 'defiant-fable-8k',
  debounce_ms = 300,
  max_tokens = 64,
  lines_before = 80,
  lines_after = 30,
  num_ctx = 4096, -- keep fixed: changing it makes Ollama reload the model
  keep_alive = '30m',
  enabled = true,
  exclude_ft = { 'help', 'TelescopePrompt', 'netrw', '' },
}

local ns = vim.api.nvim_create_namespace('local_complete')
local uv = vim.uv or vim.loop -- vim.loop is the 0.9 name, deprecated since 0.10
local timer = uv.new_timer()
local job = nil
local seq = 0
local current = nil -- { buf, row, col, text }

local function clear()
  if current then
    pcall(vim.api.nvim_buf_clear_namespace, current.buf, ns, 0, -1)
    current = nil
  end
end

local function cancel()
  timer:stop()
  if job then
    pcall(vim.fn.jobstop, job)
    job = nil
  end
end

local function excluded(buf)
  local ft = vim.bo[buf].filetype
  return vim.bo[buf].buftype ~= '' or vim.tbl_contains(M.config.exclude_ft, ft)
end

local function show(buf, row, col, text)
  clear()
  local lines = vim.split(text, '\n', { plain = true })
  local opts = {
    virt_text = { { lines[1], 'Comment' } },
    virt_text_pos = 'overlay',
    hl_mode = 'combine',
  }
  if #lines > 1 then
    local extra = {}
    for i = 2, #lines do
      extra[#extra + 1] = { { lines[i], 'Comment' } }
    end
    opts.virt_lines = extra
  end
  vim.api.nvim_buf_set_extmark(buf, ns, row, col, opts)
  current = { buf = buf, row = row, col = col, text = text }
end

local function request()
  local buf = vim.api.nvim_get_current_buf()
  if not M.config.enabled or excluded(buf) or vim.fn.mode() ~= 'i' then
    return
  end
  local pos = vim.api.nvim_win_get_cursor(0)
  local row, col = pos[1] - 1, pos[2]
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ''
  -- Only suggest when the rest of the line is empty or just closers, so ghost
  -- text never has to be drawn over existing characters.
  if not line:sub(col + 1):match('^[%s%)%]%}"\'`,;]*$') then
    return
  end

  local total = vim.api.nvim_buf_line_count(buf)
  local first = math.max(0, row - M.config.lines_before)
  local last = math.min(total, row + 1 + M.config.lines_after)
  local before = vim.api.nvim_buf_get_lines(buf, first, row, false)
  local after = vim.api.nvim_buf_get_lines(buf, row + 1, last, false)
  table.insert(before, line:sub(1, col))
  table.insert(after, 1, line:sub(col + 1))
  local prompt = table.concat(before, '\n')
  local suffix = table.concat(after, '\n')
  if suffix == '' then
    suffix = '\n'
  end

  local body = vim.json.encode({
    model = M.config.model,
    prompt = prompt,
    suffix = suffix,
    stream = false,
    keep_alive = M.config.keep_alive,
    options = {
      num_predict = M.config.max_tokens,
      temperature = 0.2,
      top_p = 0.9,
      num_ctx = M.config.num_ctx,
    },
  })

  seq = seq + 1
  local my_seq = seq
  local out = {}
  job = vim.fn.jobstart({ 'curl', '-s', '--max-time', '10', '-H', 'Content-Type: application/json', '-d', '@-', M.config.url }, {
    stdout_buffered = true,
    on_stdout = function(_, data)
      out = data
    end,
    on_exit = function(_, code)
      job = nil
      if code ~= 0 or my_seq ~= seq then
        return
      end
      local ok, res = pcall(vim.json.decode, table.concat(out, '\n'))
      if not ok or type(res) ~= 'table' or type(res.response) ~= 'string' then
        return
      end
      local text = res.response:gsub('%s+$', '')
      if text == '' then
        return
      end
      vim.schedule(function()
        -- Discard if the user moved on while the model was thinking.
        if my_seq ~= seq or vim.fn.mode() ~= 'i' or vim.api.nvim_get_current_buf() ~= buf then
          return
        end
        local now = vim.api.nvim_win_get_cursor(0)
        if now[1] - 1 ~= row or now[2] ~= col then
          return
        end
        show(buf, row, col, text)
      end)
    end,
  })
  if job and job > 0 then
    vim.fn.chansend(job, body)
    vim.fn.chanclose(job, 'stdin')
  end
end

function M.schedule()
  clear()
  cancel()
  seq = seq + 1
  if not M.config.enabled then
    return
  end
  timer:start(M.config.debounce_ms, 0, vim.schedule_wrap(request))
end

function M.visible()
  return current ~= nil
end

function M.accept()
  if not current then
    return
  end
  local c = current
  clear()
  local lines = vim.split(c.text, '\n', { plain = true })
  vim.api.nvim_buf_set_text(c.buf, c.row, c.col, c.row, c.col, lines)
  local end_row = c.row + #lines - 1
  local end_col = (#lines == 1 and c.col or 0) + #lines[#lines]
  vim.api.nvim_win_set_cursor(0, { end_row + 1, end_col })
end

function M.toggle()
  M.config.enabled = not M.config.enabled
  clear()
  cancel()
  vim.notify('Local autocomplete ' .. (M.config.enabled and 'on' or 'off'))
end

function M.chat(model)
  vim.cmd('botright vsplit')
  vim.cmd('terminal ollama run ' .. vim.fn.shellescape(model ~= '' and model or M.config.chat_model))
  vim.cmd('startinsert')
end

function M.setup(opts)
  M.config = vim.tbl_deep_extend('force', M.config, opts or {})
  local group = vim.api.nvim_create_augroup('local_complete', { clear = true })
  vim.api.nvim_create_autocmd('TextChangedI', { group = group, callback = M.schedule })
  vim.api.nvim_create_autocmd({ 'InsertLeave', 'BufLeave' }, {
    group = group,
    callback = function()
      cancel()
      clear()
    end,
  })
  vim.api.nvim_create_autocmd('CursorMovedI', {
    group = group,
    callback = function()
      if current then
        local pos = vim.api.nvim_win_get_cursor(0)
        if pos[1] - 1 ~= current.row or pos[2] ~= current.col then
          clear()
        end
      end
    end,
  })

  -- <Tab> picks the item in an open completion menu (LSP, see plugin/ide.lua)
  -- first, then accepts a visible suggestion, otherwise behaves normally.
  vim.keymap.set('i', '<Tab>', function()
    if vim.fn.pumvisible() == 1 then
      return '<C-y>'
    end
    if M.visible() then
      return '<Cmd>lua require("local_complete").accept()<CR>'
    end
    return '<Tab>'
  end, { expr = true, replace_keycodes = true, desc = 'Accept local AI suggestion' })
  -- Alt-] asks for a suggestion right now; Alt-e dismisses one.
  vim.keymap.set('i', '<M-]>', function()
    cancel()
    request()
  end, { desc = 'Request local AI suggestion' })
  vim.keymap.set('i', '<M-e>', function()
    cancel()
    clear()
  end, { desc = 'Dismiss local AI suggestion' })

  vim.api.nvim_create_user_command('LocalCompleteToggle', M.toggle, {})
  vim.api.nvim_create_user_command('LocalChat', function(a)
    M.chat(a.args)
  end, { nargs = '?' })
end

return M
