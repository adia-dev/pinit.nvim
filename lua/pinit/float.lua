local M = {}

local cfg = {}
local peek_state = { win = nil, buf = nil }

function M.setup(opts)
  cfg = opts
end

local function float_title()
  local icon = cfg.sign_text or ""
  return " " .. icon .. " Note "
end

local function screen_centered(width, height)
  local ui = vim.api.nvim_list_uis()[1] or { width = 80, height = 24 }
  return {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((ui.width - width) / 2),
    row = math.floor((ui.height - height) / 2),
    style = "minimal",
    border = "rounded",
    title = float_title(),
    title_pos = "left",
  }
end

local function make_scratch(filetype, modifiable)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_option_value("buftype", "nofile", { buf = buf })
  vim.api.nvim_set_option_value("filetype", filetype, { buf = buf })
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
  if modifiable ~= nil then
    vim.api.nvim_set_option_value("modifiable", modifiable, { buf = buf })
  end
  return buf
end

function M.open_edit_float(bufnr, line, existing_note, on_save)
  local width = cfg.float_width or 60
  local height = cfg.float_height or 10

  local fbuf = vim.api.nvim_create_buf(false, true)
  -- acwrite: Neovim delegates :w to BufWriteCmd instead of writing to a real file.
  -- nofile would silently drop :w because the buffer has no name.
  vim.api.nvim_set_option_value("buftype", "acwrite", { buf = fbuf })
  vim.api.nvim_buf_set_name(fbuf, "pinit://note-" .. bufnr .. "-" .. line)
  vim.api.nvim_set_option_value("filetype", "markdown", { buf = fbuf })
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = fbuf })

  if existing_note and existing_note ~= "" then
    vim.api.nvim_buf_set_lines(fbuf, 0, -1, false, vim.split(existing_note, "\n", { plain = true }))
    -- Treat pre-filled content as unmodified so :w feels deliberate
    vim.api.nvim_set_option_value("modified", false, { buf = fbuf })
  end

  local fwin = vim.api.nvim_open_win(fbuf, true, screen_centered(width, height))
  vim.api.nvim_set_option_value("wrap", true, { win = fwin })

  local saved = false
  local function save_and_close()
    if saved or not vim.api.nvim_buf_is_valid(fbuf) then return end
    saved = true
    local lines = vim.api.nvim_buf_get_lines(fbuf, 0, -1, false)
    while #lines > 0 and lines[#lines]:match("^%s*$") do
      table.remove(lines)
    end
    local text = table.concat(lines, "\n")
    -- Clear modified flag before closing so Neovim doesn't prompt "save changes?"
    vim.api.nvim_set_option_value("modified", false, { buf = fbuf })
    if vim.api.nvim_win_is_valid(fwin) then
      vim.api.nvim_win_close(fwin, true)
    end
    on_save(text)
  end

  local function discard_and_close()
    if vim.api.nvim_win_is_valid(fwin) then
      vim.api.nvim_set_option_value("modified", false, { buf = fbuf })
      vim.api.nvim_win_close(fwin, true)
    end
  end

  local kopts = { noremap = true, silent = true, buffer = fbuf }
  vim.keymap.set("n", "<C-s>", save_and_close, kopts)
  vim.keymap.set("i", "<C-s>", function()
    vim.cmd("stopinsert")
    save_and_close()
  end, kopts)
  vim.keymap.set("n", "q", discard_and_close, kopts)
  vim.keymap.set("n", "<Esc>", discard_and_close, kopts)

  -- :w fires BufWriteCmd (works because buftype=acwrite + buffer has a name)
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = fbuf,
    callback = function()
      save_and_close()
    end,
  })
end

function M.close_peek()
  if peek_state.win and vim.api.nvim_win_is_valid(peek_state.win) then
    vim.api.nvim_win_close(peek_state.win, true)
  end
  peek_state.win = nil
  peek_state.buf = nil
end

function M.open_peek_float(note_text, out_of_range)
  M.close_peek()

  local raw_lines = out_of_range
    and { "[pinit] Note exists but line is beyond current buffer length" }
    or vim.split(note_text, "\n", { plain = true })

  local width = cfg.float_width or 60
  -- Word-wrap long lines for display
  local display_lines = {}
  for _, raw in ipairs(raw_lines) do
    if #raw == 0 then
      table.insert(display_lines, "")
    else
      local start = 1
      while start <= #raw do
        table.insert(display_lines, raw:sub(start, start + width - 1))
        start = start + width
      end
    end
  end

  local height = math.min(#display_lines, cfg.float_height or 10)
  local pbuf = make_scratch("markdown", false)

  vim.api.nvim_set_option_value("modifiable", true, { buf = pbuf })
  vim.api.nvim_buf_set_lines(pbuf, 0, -1, false, display_lines)
  vim.api.nvim_set_option_value("modifiable", false, { buf = pbuf })

  local win_opts = {
    relative = "cursor",
    row = 1,
    col = 0,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = float_title(),
    title_pos = "left",
    focusable = false,
    zindex = 50,
  }

  -- Flip above cursor if too close to bottom
  local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
  local win_height = vim.api.nvim_win_get_height(0)
  if cursor_row + height + 2 > win_height then
    win_opts.row = -(height + 1)
  end

  peek_state.buf = pbuf
  peek_state.win = vim.api.nvim_open_win(pbuf, false, win_opts)

  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave", "InsertEnter" }, {
    once = true,
    callback = function()
      M.close_peek()
    end,
  })
end

return M
