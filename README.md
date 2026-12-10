# compass.nvim

A keyboard map of Neovim navigation. `:Compass` opens a popup that draws a
keyboard with the motion keys lit up and colored by what they do, plus a
legend. It's a reference card: open it, read it, close it. It doesn't run
any commands for you.

```
 ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮
 │ 1 ││ 2 ││ 3 ││ 4 ││ 5 ││ 6 ││ 7 ││ 8 ││ 9 ││ 0 │                  step  h j k l  ← ↓ ↑ →
 ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                  word  w b e    next · back · end
   ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮      line  0 ^ $    start · first · end
   │ q ││ w ││ e ││ r ││ t ││ y ││ u ││ i ││ o ││ p ││ [ ││ ] │            f t      find · till char
   ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯    screen  H M L    top · mid · bottom
    ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮                          { }      paragraph up · down
    │ a ││ s ││ d ││ f ││ g ││ h ││ j ││ k ││ l │                          ^d ^u    half page down · up
    ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯                    file  gg G     top · end
      ╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮╭───╮                                  %        matching bracket
      │ z ││ x ││ c ││ v ││ b ││ n ││ m │
      ╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯╰───╯
```

In the real card the navigation keys take their group's color and the other
keys are dimmed.

- **Keycaps** show what's printed on the key. The legend gives the motion as
  you type it, Shift included: `$` is ⇧4, `%` ⇧5, `^` ⇧6, `{ }` are ⇧[ ⇧],
  and `G H M L` are capitals.
- A key with both a lowercase and a Shift motion takes the lowercase one's
  color: `h` is a step, even though `H` jumps to the top of the screen.
- `d` and `u` are lit for `Ctrl-d` and `Ctrl-u` (`^d ^u` in the legend).
- No dependencies, pure Lua
- Requires Neovim 0.11+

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

Run `:Compass`, or press your keymap.

| Key                      | Action           |
| ------------------------ | ---------------- |
| `:Compass` / your keymap | Open or close it |
| `q` / `<Esc>`            | Close it         |

Moving to another window also closes it.

The card is about 104 columns wide with the legend on the right. In a
narrower editor the legend moves below the keyboard (about 64 columns,
26 lines). If even that doesn't fit, you get a `window too small` notice.

## Colors

Each group has its own highlight group, linked to a standard one, so the card
follows your colorscheme:

| Group  | Keys                          | Highlight group | Links to   |
| ------ | ----------------------------- | --------------- | ---------- |
| step   | `h j k l`                     | `CompassStep`   | `String`   |
| word   | `w b e`                       | `CompassWord`   | `Function` |
| line   | `0 ^ $ f t`                   | `CompassLine`   | `Type`     |
| screen | `H M L { } ^d ^u`             | `CompassScreen` | `Constant` |
| file   | `gg G %`                      | `CompassFile`   | `Keyword`  |

Other keys use `NonText`, and the legend's descriptions use `Comment`.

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
