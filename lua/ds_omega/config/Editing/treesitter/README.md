# treesitter

Treesitter integration: syntax highlighting, incremental selection, indentation,
text objects, and playground.

## Why this plugin

Core infrastructure for the entire config. Powers:
- Syntax highlighting (disabled for CSS and very large files)
- Text objects used by mini-ai and the TextObjects layer
- Indentation (delegated to nvim-yati for most languages)
- Rainbow brackets
- Context display (via treesitter-context)

Pinned to a specific commit for stability. Uses gcc/clang/zig as parser compilers.
