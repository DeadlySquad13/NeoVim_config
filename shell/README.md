# shell/

Nix shell environment for running the config's automated tests (mini.test)
headlessly.

## Enter

From the repo root:

```sh
nix-shell shell/shell.nix
```

A banner prints the tool versions on entry.

## What it provides

| Tool     | Purpose                                        |
| -------- | ---------------------------------------------- |
| `nvim`   | Neovim >= 0.10 (config uses `vim.islist`)      |
| `make`   | Drives headless test runs (Makefile, later)    |
| `stylua` | Formatting check (uses repo `stylua.toml`)     |
| `luac`   | Lua 5.1 syntax check                           |
| `git`    | lazy.nvim plugin cloning                       |
| `curl`/`wget` | lazy.nvim network needs                   |
| coreutils | general helpers                               |

## mini.nvim

mini.test comes from mini.nvim. No network clone is needed: the local
checkout at `/home/tangerineDream/.bookmarks/shared-projects/interim-/mini.nvim`
is exported as the `MINI_NVIM_RTP` environment variable. The headless init
(`scripts/minimal_init.lua`, added separately) should prepend
`vim.env.MINI_NVIM_RTP` to the runtimepath.

## Headless test invocation (planned)

```sh
nvim --headless --noplugin -u ./scripts/minimal_init.lua \
  -c "lua require('mini.test').setup()" \
  -c "lua MiniTest.run()"
```

Note: `MiniTest.new_child_neovim()` spawns a nested `nvim`, which works
because `nvim` is on PATH inside this shell.
