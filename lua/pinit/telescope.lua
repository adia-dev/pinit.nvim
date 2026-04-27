local M = {}

function M.find_notes(storage)
  local has_telescope, telescope = pcall(require, "telescope")
  if not has_telescope then
    vim.notify("pinit: Telescope is not installed", vim.log.levels.WARN)
    return
  end
  -- Ensure extensions are loaded
  _ = telescope

  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")

  local all_notes = storage.get_all_notes()
  local entries = {}

  for rel_path, file_notes in pairs(all_notes) do
    for line_str, note_text in pairs(file_notes) do
      local first_line = vim.split(note_text, "\n", { plain = true })[1] or ""
      local line_num = tonumber(line_str) or 0
      table.insert(entries, {
        rel_path = rel_path,
        line = line_num,
        text = note_text,
        -- display shown in picker list
        display = string.format("%-40s %4d  %s", rel_path, line_num, first_line),
        ordinal = rel_path .. "\0" .. line_str .. "\0" .. note_text,
      })
    end
  end

  table.sort(entries, function(a, b)
    if a.rel_path ~= b.rel_path then return a.rel_path < b.rel_path end
    return a.line < b.line
  end)

  if #entries == 0 then
    vim.notify("pinit: no notes in this project", vim.log.levels.INFO)
    return
  end

  pickers.new({}, {
    prompt_title = "Pinit Notes",
    finder = finders.new_table({
      results = entries,
      entry_maker = function(entry)
        local root = storage.get_root()
        return {
          value = entry,
          display = entry.display,
          ordinal = entry.ordinal,
          -- Telescope built-in previewers look for these
          filename = root .. "/" .. entry.rel_path,
          lnum = entry.line,
          col = 0,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = conf.grep_previewer({}),
    attach_mappings = function(prompt_bufnr)
      actions.select_default:replace(function()
        actions.close(prompt_bufnr)
        local sel = action_state.get_selected_entry()
        if not sel then return end
        local abs_path = storage.get_root() .. "/" .. sel.value.rel_path
        vim.cmd("edit " .. vim.fn.fnameescape(abs_path))
        -- pcall in case the line is beyond buffer after edits
        pcall(vim.api.nvim_win_set_cursor, 0, { sel.value.line, 0 })
        vim.cmd("normal! zz")
      end)
      return true
    end,
  }):find()
end

return M
