-- Guard: require Neovim 0.10+
if vim.fn.has("nvim-0.10") == 0 then
  vim.notify("pinit.nvim requires Neovim >= 0.10", vim.log.levels.ERROR)
  return
end

-- Expose user commands so the plugin is useful even before setup() is called
-- via lazy.nvim's cmd-based lazy loading.
vim.api.nvim_create_user_command("PinitAdd",    function() require("pinit").add_note() end,    { desc = "Add/edit note on current line" })
vim.api.nvim_create_user_command("PinitPeek",   function() require("pinit").peek_note() end,   { desc = "Peek at note on current line" })
vim.api.nvim_create_user_command("PinitDelete", function() require("pinit").delete_note() end, { desc = "Delete note on current line" })
vim.api.nvim_create_user_command("PinitFind",   function() require("pinit").find_notes() end,  { desc = "Browse all notes (Telescope)" })
