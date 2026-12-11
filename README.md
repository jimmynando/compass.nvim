# compass.nvim

A keyboard map of Neovim motions and edits. `:Compass` opens a popup that
draws a keyboard with the keys lit up and colored by what they do, plus a
legend. It has four pages (move, edit, insert, search), switched with
`<Tab>`. It's a reference card: open it, read it, close it. It doesn't run
any commands for you.

```
 ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮
 │ ` ││ 1 ││ 2 ││ 3 ││ 4 ││ 5 ││ 6 ││ 7 ││ 8 ││ 9 ││ 0 │             step  h j k l   ← ↓ ↑ →
 ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯             word  w b e     next · back · end
   ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮      line  0 ^ $     start · first · end
   │ q ││ w ││ e ││ r ││ t ││ y ││ u ││ i ││ o ││ p ││ [ ││ ] │            f t       find · till char
   ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯            ; ,       repeat f t · back
    ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮        screen  H M L     top · mid · bottom
    │ a ││ s ││ d ││ f ││ g ││ h ││ j ││ k ││ l ││ ; ││ ' │                { }       paragraph up · down
    ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                ^d ^u     half page down · up
      ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮             file  gg G      top · end
      │ z ││ x ││ c ││ v ││ b ││ n ││ m ││ , ││ . ││ / │                   %         matching bracket
      ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯
```

In the real card the lit keys take their group's color, the other keys are
dimmed, and the bottom border lists the pages: ` move · edit · insert · search `,
with the one you're on highlighted.

- **Keycaps** show what's printed on the key. The legend gives the keys as
  you type them, Shift included: `$` is ⇧4, `%` ⇧5, `^` ⇧6, `{ }` are ⇧[ ⇧],
  `~` is ⇧\`, and capitals like `G` are ⇧g.
- A key with both a lowercase and a Shift motion takes the lowercase one's
  color: `h` is a step, even though `H` jumps to the top of the screen.
- `^` before a letter means Ctrl: `^d` is `Ctrl-d`. Those keys are lit too, so
  on the move page `d` and `u` light up for `^d ^u`.
- No dependencies, pure Lua
- Requires Neovim 0.11+

## Pages

Every page draws the same keyboard; switching pages only changes the colors
and the legend.

| Page     | What it covers                     | Groups                               |
| -------- | ---------------------------------- | ------------------------------------ |
| `move`   | getting around the screen and file | step, word, line, screen, file       |
| `edit`   | acting on text that's there        | select, op, put, object, undo        |
| `insert` | ways into insert mode, quick fixes | insert, open, change, quick          |
| `search` | jumping to what you can't see      | search, marks, jumps, scroll         |

The other three legends:

```
edit    select  v V ^v    chars · lines · block
            op  d c y     cut · change · copy
                dd cc yy  whole line
           put  p P       paste after · before
        object  iw aw     inside · around word
                i( i" ip  ( ) · " " · paragraph
          undo  u ^r .    undo · redo · repeat

insert  insert  i a       before · after cursor
                I A       line start · end
          open  o O       new line below · above
        change  s S       char · whole line
                C D       change · cut to end
         quick  r         replace one char
                x X       cut char · before
                ~ J       toggle case · join

search  search  / ?       forward · backward
                n N       next · previous match
                * #       word under cursor
         marks  m         set mark (ma)
                ' `       to line · exact spot
         jumps  ^o ^i     back · forward
        scroll  zz zt zb  center · top · bottom
                ^e ^y     one line down · up
```

`d` and `x` are called "cut" because in Vim they save what they remove: `p`
pastes it back.

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "jimmynando/compass.nvim",
  cmd = "Compass",
  keys = {
    { "<leader>nn", "<cmd>Compass<cr>", desc = "Compass: navigation keyboard map" },
  },
}
```

`cmd` and `keys` load the plugin the first time you use it, not at startup.

## Config

```lua
require("compass").setup({
  keymap = nil, -- e.g. "<leader>nn"; when set, maps it in normal mode to :Compass
})
```

`setup()` is optional, and the plugin sets no keymaps unless `keymap` is
given. With lazy.nvim, prefer `keys` as above: `keymap` only exists once the
plugin has loaded.

## Usage

Run `:Compass`, or press your keymap. It opens on the move page.

| Key                      | Action                                  |
| ------------------------ | --------------------------------------- |
| `:Compass` / your keymap | Open or close it                        |
| `:Compass {page}`        | Open it on a page (Tab completes names) |
| `<Tab>` / `<S-Tab>`      | Next / previous page                    |
| `q` / `<Esc>`            | Close it                                |

`:Compass {page}` while the card is open switches to that page, or closes the
card if it's already on it. Moving to another window also closes it. The
cursor is hidden while the card is open.

The card is 108 columns wide with the legend on the right, so it needs an
editor at least 112 columns wide. In a narrower editor the legend moves below
the keyboard (64 columns by 23 lines, so the editor needs 68 by 27). If even
that doesn't fit, you get a `window too small` notice. The card keeps the
same size on every page.

## Colors

Each group has its own highlight group, named after it (`step` is
`CompassStep`, `op` is `CompassOp`). They link to standard groups, so the
card follows your colorscheme. A page's groups take these colors in order:

| Position | Links to   | move            | edit            | insert          | search          |
| -------- | ---------- | --------------- | --------------- | --------------- | --------------- |
| 1st      | `String`   | `CompassStep`   | `CompassSelect` | `CompassInsert` | `CompassSearch` |
| 2nd      | `Function` | `CompassWord`   | `CompassOp`     | `CompassOpen`   | `CompassMarks`  |
| 3rd      | `Type`     | `CompassLine`   | `CompassPut`    | `CompassChange` | `CompassJumps`  |
| 4th      | `Constant` | `CompassScreen` | `CompassObject` | `CompassQuick`  | `CompassScroll` |
| 5th      | `Keyword`  | `CompassFile`   | `CompassUndo`   |                 |                 |

Other keys use `NonText`, the legend's descriptions use `Comment`, and the
page names in the bottom border use `FloatTitle` (the one you're on) and
`FloatBorder`.

To recolor a group, set it yourself. A new colorscheme clears every
highlight, so set it again on `ColorScheme`, or it's lost the next time you
switch themes:

```lua
local function compass_colors()
  vim.api.nvim_set_hl(0, "CompassStep", { fg = "#b8bb26" })
  vim.api.nvim_set_hl(0, "CompassFile", { link = "DiagnosticWarn" })
end
compass_colors()
vim.api.nvim_create_autocmd("ColorScheme", { callback = compass_colors })
```

compass.nvim sets its links with `default = true`, so your colors always win.

## License

MIT. See [LICENSE](LICENSE).
