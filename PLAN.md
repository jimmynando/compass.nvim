# compass.nvim: a keyboard map of Neovim navigation

> **Do now, then stop:** create `~/repos/compass.nvim/` and save this plan
> there as `PLAN.md`. No other files, no `git init`, no commits. The steps
> below start only when you say go.

## Context

You want a small Neovim plugin that opens a modal (floating window) showing
navigation commands, in a visual way. You rejected the first design (the
compass rose was cramped) and picked a **keyboard map**: a QWERTY keyboard
drawn in the popup, with the navigation keys lit up and colored by what they
do, and a legend beside it. It's a reference card that you open, read and
close; it doesn't run commands for you.

- Name: `compass.nvim`, command `:Compass`, key `<leader>nn` (currently free)
- Location: `~/repos/compass.nvim` (new folder). Your lazy.nvim `dev` setting
  already loads `~/repos/<name>` for plugins marked `dev = true`.
- Style: copy `dye.nvim`, your smallest plugin: same file layout, same popup
  look (rounded border, ` compass ` title on the left, editor background).
- No name clash: eina's file is `eina.compass`, and this one is plain `compass`.

## What it looks like (target; spacing tuned while building)

```
╭─ compass ──────────────────────────────────────────────────────────────────────────────╮
│ ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮                                      │
│ │ 1 ││ 2 ││ 3 ││ 4 ││ 5 ││ 6 ││ 7 ││ 8 ││ 9 ││ 0 │      step    h j k l   ← ↓ ↑ →      │
│ ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                                      │
│   ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮      word  w b e  next · back · end │
│   │ q ││ w ││ e ││ r ││ t ││ y ││ u ││ i ││ o ││ p ││ [ ││ ] │                            │
│   ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯      line  0 ^ $  start · first · end │
│    ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮                    f t  find · till char  │
│    │ a ││ s ││ d ││ f ││ g ││ h ││ j ││ k ││ l │                screen  H M L  top · mid · bottom │
│    ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                    { }  paragraph up · down  │
│      ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮                         ^d ^u  half page down · up   │
│      │ z ││ x ││ c ││ v ││ b ││ n ││ m │                     file  gg G  top · end            │
│      ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                          %  matching bracket       │
╰────────────────────────────────────────────────────────────────────────────────────────╯
```
(The ASCII here can't show color or exact alignment. The real card lines the
legend up in a clean column.)

- **Keycaps** show what's printed on a real keyboard (`4`, `g`, `[`). The legend
  gives the motion, including the Shift ones: `$` is ⇧4, `%` ⇧5, `^` ⇧6, `{ }`
  ⇧[ ⇧], and `G H M L` are the capitals.
- **Lit keys** (border and letter) take their group's color. A key that has
  both a lowercase and a Shift motion (`h` = step, `H` = screen) takes the
  lowercase group's color.
- **Other keys** are dimmed (`NonText`), so the navigation keys stand out.
- **Legend**: one line per motion set. The group name is in its color, the keys
  are bold, and the descriptions use `Comment`.

### Colors
There are five groups, each a highlight group of the plugin's own, linked to a
standard group, so the card works with any theme you switch to with dye:

| group  | keys                       | plugin group    | links to   |
|--------|----------------------------|-----------------|------------|
| step   | h j k l                    | `CompassStep`   | `String`   |
| word   | w b e                      | `CompassWord`   | `Function` |
| line   | 0 4($) 6(^) f t            | `CompassLine`   | `Type`     |
| screen | m(M) [ ] ({ }) d u (^d ^u) | `CompassScreen` | `Constant` |
| file   | g(gg G) 5(%)               | `CompassFile`   | `Keyword`  |

These are set with `default = true`, so you can override them in your own
config, and they're reapplied on `ColorScheme`.

Note on `d`/`u`: they're lit because of `Ctrl-d` and `Ctrl-u`. If that reads as
confusing on the real card, I'll leave them dim and keep `^d ^u` in the legend
only.

### Narrow terminals
The card is about 90 columns wide with the legend on the right. If the editor
is narrower than that, the legend goes **below** the keyboard (about 55
columns). If even that doesn't fit, it shows a `compass.nvim: window too small`
notice.

## Files

### `~/repos/compass.nvim/plugin/compass.lua` (new, ~10 lines)
Same shape as `~/repos/dye.nvim/plugin/dye.lua`: a `vim.g.loaded_compass` guard,
then `:Compass`, which calls `require("compass").toggle()`.

### `~/repos/compass.nvim/lua/compass/init.lua` (new, ~180 lines)
- **Data at the top**, easy to edit:
  - `ROWS`: the four keyboard rows, each with its indent, for example
    `{ indent = 2, keys = { "q", "w", ... } }`
  - `GROUPS`: name, highlight group and legend entries (keys plus
    description)
  - `KEY_GROUP`: which keycap belongs to which group
- **Drawing**: each keycap is a 3-line box (`╭───╮ │ g │ ╰───╯`), and a row of
  keys becomes 3 text lines. The legend is a separate list of lines. Both are
  built as lists of `{ text, hl_group }` pieces. A small `render(pieces)` helper
  joins them into line strings and records each piece's byte range for
  coloring. A `side_by_side(left, right)` helper pads the left block and joins
  it to the right block; the stacked layout just appends the legend below.
- Colors are applied with `nvim_buf_set_extmark` (`hl_group`, `end_col`),
  like dye's marker. Extmark columns count **bytes**, and the box characters
  (`╭ ─ │`) are 3 bytes each, so offsets use `#text`. Widths use
  `vim.fn.strdisplaywidth`, which counts screen cells.
- `M.setup(opts)`: an optional `keymap`, as in dye.
- `M.open()`: builds the buffer (`nofile`, `bufhidden = "wipe"`, not
  modifiable, `filetype = "compass"`) and opens a centered float with dye's
  options: `style = "minimal"`, `border = "rounded"`, `title = " compass "`,
  `title_pos = "left"` and `winhighlight = "NormalFloat:Normal"`.
- `M.close()` and `M.toggle()`: `<leader>nn` opens the card and pressing it
  again closes it. `q` and `<Esc>` close it too (buffer-local `nowait`
  mappings, as in dye). Leaving the window also closes it (a scheduled
  `WinLeave` autocmd, as in dye).

### `~/repos/compass.nvim/README.md` (new, short)
What it is, the card, requirements (Neovim 0.11+), the lazy.nvim spec,
`:Compass`, the `keymap` option, and how to recolor a group (for example
`vim.api.nvim_set_hl(0, "CompassStep", { fg = "#b8bb26" })`). Same tone as the
dye and nanquim READMEs.

### `~/.config/nvim/lua/plugins/compass.lua` (new)
```lua
return {
  "jimmynando/compass.nvim",
  -- Uses ~/repos/compass.nvim when it exists (see `dev` in init.lua),
  -- otherwise installs from GitHub.
  dev = true,
  cmd = "Compass",
  keys = { { "<leader>nn", "<cmd>Compass<cr>", desc = "Compass: navigation keyboard map" } },
}
```
`cmd` and `keys` make lazy.nvim load the plugin the first time you use it,
not at startup.

## Steps (one commit each, then I stop so you can try it)

After each step I run that step's checks, commit, and tell you what changed
and how to see it (`<Space>nn`). I start the next step only when you say go.

| # | Step | Repo | Commit message |
|---|------|------|----------------|
| 1 | Empty popup: `plugin/compass.lua`, a minimal `init.lua` (toggle, `q`/`<Esc>`, close on leave), a one-paragraph README | compass.nvim | `Add popup skeleton with :Compass toggle` |
| 1b | lazy.nvim spec `lua/plugins/compass.lua` | neovim-config | `Add compass.nvim plugin spec` |
| 2 | Draw the keyboard: 4 rows of keycaps, no colors yet | compass.nvim | `Draw keyboard keycaps` |
| 3 | Colors: the 5 `Compass*` groups, lit vs dimmed keys, reapplied on `ColorScheme` | compass.nvim | `Color navigation keys by group` |
| 4 | Legend: side by side, stacked when narrow, "too small" notice | compass.nvim | `Add legend and narrow-window layouts` |
| 5 | Full README: the card, spec, keymap option, recoloring | compass.nvim | `Document usage and highlight groups` |

## Git

- **compass.nvim**: `git init`, then all steps go on a branch `keyboard-map`
  (your rule: not `main`). Each step is one commit, in your name, with no
  Claude co-author line.
- **neovim-config**: a branch `add-compass` off `main`, with only the new spec
  file. I won't stage your unrelated `lazy-lock.json` change.
- **No pushes.** The GitHub repo `jimmynando/compass.nvim` doesn't exist yet,
  and creating it is an external action. At the end I'll ask whether you want
  me to create it, push and open PRs. Until then, `dev = true` loads the local
  folder, so nothing needs to be on GitHub.

## Verification

1. **Headless smoke test.** Neovim runs without a UI, so I can check it from
   the terminal:
   ```sh
   nvim --headless -u NONE --cmd "set rtp+=~/repos/compass.nvim columns=120 lines=40" \
     -c 'lua require("compass").toggle()' \
     -c 'lua for _, l in ipairs(vim.api.nvim_buf_get_lines(0,0,-1,false)) do print(l) end' \
     -c 'lua require("compass").toggle(); print(#vim.api.nvim_list_wins())' \
     -c qa
   ```
   This prints the card, so I can check that the keycaps and the legend line up.
   It also checks that toggling closes it (one window left) and that nothing
   errors.
2. **Layouts**: run the same test with `columns=70`, which should give the
   stacked layout, and with `columns=40`, which should give the "too small"
   notice and no error.
3. **Colors**: a headless check that the extmarks on, say, the `h` keycap use
   `CompassStep`, and that `CompassStep` resolves to a color after
   `:colorscheme gruvbox`.
4. **Real check (you)**: open `nvim`, press `<Space>nn`, and see whether it
   looks good in gruvbox. Switch themes with `<leader>dd` and reopen it. Close
   it with `q`, `<Esc>` and `<Space>nn`.

I'll report what passed and what I couldn't judge headlessly (mainly whether
the colors look good).
