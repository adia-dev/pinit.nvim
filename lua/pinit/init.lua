local M = {}

local storage = require("pinit.storage")
local signs = require("pinit.signs")
local float = require("pinit.float")

local defaults = {
  sign_text = "",
  sign_hl = "PinitSign",
  float_width = 60,
  float_height = 10,
  peek_on_hold = true,
  keymaps = {
    add = "<leader>pn",
    peek = "<leader>pp",
    delete = "<leader>pd",
    find = "<leader>pf",
  },
}

local cfg = {}
local initialized = false

local function is_real_file(bufnr)
  if vim.api.nvim_get_option_value("buftype", { buf = bufnr }) ~= "" then return false end
  return vim.api.nvim_buf_get_name(bufnr) ~= ""
end

local function current_line()
  return vim.api.nvim_win_get_cursor(0)[1]
end

-- ── Public API ────────────────────────────────────────────────────────────────

function M.add_note(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not is_real_file(bufnr) then return end
  local line = current_line()
  local rel = storage.get_relative_path(bufnr)
  if not rel then return end
  local existing = storage.get_note(rel, line) or ""
  float.open_edit_float(bufnr, line, existing, function(text)
    storage.set_note(rel, line, text)
    if text ~= "" then
      signs.place(bufnr, line)
    else
      signs.unplace(bufnr, line)
    end
  end)
end

function M.peek_note(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not is_real_file(bufnr) then return end
  local line = current_line()
  local rel = storage.get_relative_path(bufnr)
  if not rel then return end
  local note = storage.get_note(rel, line)
  if not note then
    vim.notify("pinit: no note on this line", vim.log.levels.INFO)
    return
  end
  local out_of_range = line > vim.api.nvim_buf_line_count(bufnr)
  float.open_peek_float(note, out_of_range)
end

function M.delete_note(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not is_real_file(bufnr) then return end
  local line = current_line()
  local rel = storage.get_relative_path(bufnr)
  if not rel then return end
  local existing = storage.get_note(rel, line)
  if not existing then
    vim.notify("pinit: no note on this line", vim.log.levels.INFO)
    return
  end
  storage.set_note(rel, line, nil)
  signs.unplace(bufnr, line)
  vim.notify("pinit: note deleted", vim.log.levels.INFO)
end

function M.find_notes()
  require("pinit.telescope").find_notes(storage)
end

-- ── Internal ──────────────────────────────────────────────────────────────────

local function attach_buf(bufnr)
  if not is_real_file(bufnr) then return end
  local rel = storage.get_relative_path(bufnr)
  if not rel then return end

  -- Refresh signs
  signs.refresh(bufnr, storage.get_file_notes(rel))

  -- Buffer-local keymaps
  local km = cfg.keymaps
  local o = { noremap = true, silent = true, buffer = bufnr }
  vim.keymap.set("n", km.add,    function() M.add_note(bufnr) end,    o)
  vim.keymap.set("n", km.peek,   function() M.peek_note(bufnr) end,   o)
  vim.keymap.set("n", km.delete, function() M.delete_note(bufnr) end, o)
  vim.keymap.set("n", km.find,   function() M.find_notes() end,       o)
end

local function create_autocmds()
  local grp = vim.api.nvim_create_augroup("Pinit", { clear = true })

  vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
    group = grp,
    callback = function(ev) attach_buf(ev.buf) end,
  })

  -- Re-define highlight after colorscheme swaps (respects user overrides via `default = true`)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = grp,
    callback = function() signs.define_hl() end,
  })

  if cfg.peek_on_hold then
    vim.api.nvim_create_autocmd("CursorHold", {
      group = grp,
      callback = function()
        local bufnr = vim.api.nvim_get_current_buf()
        if not is_real_file(bufnr) then return end
        local rel = storage.get_relative_path(bufnr)
        if not rel then return end
        local line = current_line()
        local note = storage.get_note(rel, line)
        if note then
          local out_of_range = line > vim.api.nvim_buf_line_count(bufnr)
          float.open_peek_float(note, out_of_range)
        end
      end,
    })
  end

  -- Reset the root cache if the working directory changes
  vim.api.nvim_create_autocmd("DirChanged", {
    group = grp,
    callback = function() storage.reset_root_cache() end,
  })
end

-- ── Entry point ───────────────────────────────────────────────────────────────

function M.setup(opts)
  if initialized then return end
  initialized = true

  cfg = vim.tbl_deep_extend("force", defaults, opts or {})
  signs.setup(cfg)
  float.setup(cfg)
  signs.define_hl()
  create_autocmds()

  -- Attach to already-open buffers (e.g. when setup() is called after startup)
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) then
      attach_buf(bufnr)
    end
  end
end

return M
