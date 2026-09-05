# treesj

Treesitter-aware split/join for code blocks.

## Why this plugin

Converts multi-line constructs (function calls, table literals, arguments) to single-line
and vice versa, using treesitter to understand the syntax. Default keymaps are disabled;
custom keymappings are loaded from a separate module for consistency with the rest of
the keybinding scheme.
