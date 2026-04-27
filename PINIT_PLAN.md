# Build a Neovim plugin: line-attached notes with sign-column pins

## What I want

A Neovim plugin (pure Lua, lazy.nvim compatible) that lets me attach private
notes to specific lines of code. Notes are stored in a sidecar file — never
touching the source code itself. A pin icon appears in the sign column on any
annotated line. Pressing a keymap on a pinned line opens a small floating
buffer to read or edit the note.

## Plugin name

`pinit.nvim` (or suggest a better one)

## Core features

### 1. Add / edit a note on the current line
- Keymap (default `<leader>pn`) opens a floating window with an editable
  buffer pre-filled with any existing note for that line.
- `:w` or `<C-s>` inside the float saves the note and closes the window.
- `<Esc>` / `q` discards changes and closes.
- If the note text is empty on save, the note is deleted.

### 2. Sign-column pin icon
- Any line that has a note shows a pin icon (e.g. `󰐃` or ``) in the
  sign column.
- Sign updates live: appears immediately after saving a note, disappears
  immediately after deleting one.
- Sign highlight group: `PinitSign` (user can override via colorscheme).

### 3. Hover peek
- Keymap (default `<leader>pp`) or `CursorHold` autocmd: if the cursor is on
  a pinned line, open a small read-only floating window showing the note text.
  Auto-closes when the cursor moves away (`CursorMoved` autocmd).

### 4. Delete note on current line
- Keymap (default `<leader>pd`) removes the note and the sign instantly.

### 5. Browse all notes (Telescope)
- Keymap (default `<leader>pf`) opens a Telescope picker listing every note
  in the current project. Each entry shows: relative file path, line number,
  first line of the note. Selecting an entry jumps to that file+line.
- Gracefully no-ops (with a `vim.notify` warning) if Telescope is not
  installed.

### 6. Persistence
- Notes are stored per-project in a JSON sidecar file at
  `<project-root>/.pinit.json` (project root = first ancestor dir containing
  `.git`, `*.sln`, `*.csproj`, or `package.json`; fallback to `cwd`).
- Format:
  ```json
  {
    "relative/path/to/file.cs": {
      "42": "This logic assumes the user is authenticated — see AuthMiddleware",
      "87": "TODO: replace with async overload once the SDK is updated"
    }
  }
  ```
- Load on `BufReadPost` for any buffer whose file has entries in the sidecar.
- Save immediately on every note add/edit/delete (no deferred writes).
- `.pinit.json` should be gitignored by default (mention this in the README).

## Technical constraints

- **Neovim ≥ 0.10** (use `vim.api`, `vim.uv` not `vim.loop`).
- No external dependencies other than optional Telescope.
- Written entirely in Lua under `lua/pinit/`.
- Expose a `require("pinit").setup(opts)` entry point that accepts:
  ```lua
  {
    sign_text   = "",        -- override pin icon
    sign_hl     = "PinitSign",
    float_width = 60,         -- columns
    float_height = 10,        -- rows
    peek_on_hold = true,      -- auto-peek on CursorHold
    keymaps = {
      add    = "<leader>pn",
      peek   = "<leader>pp",
      delete = "<leader>pd",
      find   = "<leader>pf",
    },
  }
  ```
- Keymaps are buffer-local, set on `BufReadPost` / `BufNewFile` for every
  buffer (not just .cs files — this is language-agnostic).

## Float window style

- `border = "rounded"`, `title = " Note "` (centred), Neovim 0.10 float title API.
- The edit float uses a scratch buffer (`buftype=nofile`, `filetype=markdown`
  so the user gets basic formatting in notes).
- The peek float is non-focusable (`focusable = false`) and styled with a
  dimmer highlight (`NormalFloat` / `FloatBorder`).

## File structure expected

```
pinit.nvim/
├── lua/
│   └── pinit/
│       ├── init.lua       -- setup(), public API
│       ├── storage.lua    -- read/write .pinit.json
│       ├── signs.lua      -- sign_define, place, unplace helpers
│       ├── float.lua      -- open_edit_float(), open_peek_float()
│       └── telescope.lua  -- optional picker
├── plugin/
│   └── pinit.lua          -- autoload: require("pinit")._init()
└── README.md
```

## What to deliver

1. All Lua source files fully implemented (no stubs, no TODOs left behind).
2. A `README.md` with setup instructions, default keymaps table, and a note
   to add `.pinit.json` to `.gitignore`.
3. Call out any known edge cases you handled (e.g. line numbers shifting after
   edits, buffers that aren't real files, notes surviving a `:e!` reload).

## Edge cases to handle

- Buffer has no backing file (`buftype != ""` or `bufname == ""`): silently
  skip sign placement and keymap registration.
- Line number drift: notes are keyed by line number at the time of writing.
  Do NOT try to track line movements — just display a warning in the peek
  float if the stored line is beyond the current buffer length.
- Multiple windows on the same buffer: signs and peeks should work correctly
  regardless of which window is active.
- The sidecar file is deleted externally: reload gracefully (treat as empty,
  don't error).

