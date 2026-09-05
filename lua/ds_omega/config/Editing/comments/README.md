# comments

Code commenting with treesitter-awareness.

## Why this plugin

Provides `<leader>c`-prefixed keybindings for toggling comments. Integrates
`nvim-ts-context-commentstring` so JSX/TSX files get correct comment syntax (e.g. `{/* */}`
in JSX vs `//` in JS). This is the only reason this plugin is used over simpler alternatives
— mixed-language file support.
