# neogen

Code annotation/documentation comment generator using treesitter.

## Why this plugin

Generates structured documentation comments (docstrings, JSDoc, etc.) from treesitter
parsed code. Configured with Python-specific annotation templates loaded from a
separate settings file. `input_after_comment` places cursor immediately after the
comment for quick filling. Lazy-loaded on commands (`:Neogen func`, `:Neogen class`)
and keymappings.
