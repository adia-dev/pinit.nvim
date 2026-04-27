local M = {}

local ns = vim.api.nvim_create_namespace("pinit_signs")
local cfg = {}

function M.setup(opts)
  cfg = opts
end

function M.define_hl()
  vim.api.nvim_set_hl(0, "PinitSign", { fg = "#f9a825", default = true })
end

function M.place(bufnr, line)
  local line0 = line - 1
  if line0 < 0 or line0 >= vim.api.nvim_buf_line_count(bufnr) then return end

  -- Skip if already placed on this line
  local existing = vim.api.nvim_buf_get_extmarks(bufnr, ns, { line0, 0 }, { line0, -1 }, {})
  if #existing > 0 then return end

  vim.api.nvim_buf_set_extmark(bufnr, ns, line0, 0, {
    sign_text = cfg.sign_text or "",
    sign_hl_group = cfg.sign_hl or "PinitSign",
    priority = 10,
  })
end

function M.unplace(bufnr, line)
  local line0 = line - 1
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, ns, { line0, 0 }, { line0, -1 }, {})
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_del_extmark(bufnr, ns, mark[1])
  end
end

function M.refresh(bufnr, file_notes)
  vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
  for line_str, _ in pairs(file_notes) do
    local line = tonumber(line_str)
    if line then M.place(bufnr, line) end
  end
end

return M
