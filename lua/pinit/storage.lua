local M = {}

local root_cache = nil

local function find_root()
  local cwd = vim.fn.getcwd()
  local current = cwd

  while true do
    if vim.fn.isdirectory(current .. "/.git") == 1 then
      return current
    end
    for _, pattern in ipairs({ "*.sln", "*.csproj", "package.json" }) do
      if #vim.fn.glob(current .. "/" .. pattern, false, true) > 0 then
        return current
      end
    end
    local parent = vim.fn.fnamemodify(current, ":h")
    if parent == current then break end
    current = parent
  end

  return cwd
end

function M.get_root()
  if not root_cache then
    root_cache = find_root()
  end
  return root_cache
end

-- Reset root cache when cwd changes (for session edge cases)
function M.reset_root_cache()
  root_cache = nil
end

function M.get_sidecar_path()
  return M.get_root() .. "/.pinit.json"
end

function M.load()
  local path = M.get_sidecar_path()
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok or not lines or #lines == 0 then return {} end
  local json_str = table.concat(lines, "\n")
  local ok2, data = pcall(vim.json.decode, json_str)
  if not ok2 or type(data) ~= "table" then return {} end
  return data
end

function M.save(data)
  local path = M.get_sidecar_path()
  local ok, encoded = pcall(vim.json.encode, data)
  if not ok then
    vim.notify("pinit: failed to encode notes: " .. tostring(encoded), vim.log.levels.ERROR)
    return
  end
  local ok2, err = pcall(vim.fn.writefile, { encoded }, path)
  if not ok2 then
    vim.notify("pinit: failed to write sidecar: " .. tostring(err), vim.log.levels.ERROR)
  end
end

function M.get_relative_path(bufnr)
  bufnr = bufnr or 0
  local abs = vim.api.nvim_buf_get_name(bufnr)
  if abs == "" then return nil end
  local root = M.get_root()
  local prefix = root .. "/"
  if abs:sub(1, #prefix) == prefix then
    return abs:sub(#prefix + 1)
  end
  return abs
end

function M.get_note(rel_path, line)
  local data = M.load()
  local file_data = data[rel_path]
  if not file_data then return nil end
  return file_data[tostring(line)]
end

function M.set_note(rel_path, line, text)
  local data = M.load()
  if not data[rel_path] then data[rel_path] = {} end
  if text == nil or text:match("^%s*$") then
    data[rel_path][tostring(line)] = nil
    if vim.tbl_isempty(data[rel_path]) then data[rel_path] = nil end
  else
    data[rel_path][tostring(line)] = text
  end
  M.save(data)
end

function M.get_all_notes()
  return M.load()
end

function M.get_file_notes(rel_path)
  local data = M.load()
  return data[rel_path] or {}
end

return M
