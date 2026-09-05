# text-case

Telescope-based case conversion and LSP-aware renaming.

## Why this plugin

Supplements vim-abolish's coercion with:
- Interactive Telescope UI for picking a target case format
- LSP-aware rename integration (changes propagate through the project)

For simple coercion mappings (e.g. `cr-` for snake_case), abolish is preferred.
text-case fills the gap when you need to *browse* case options interactively or
rename across LSP references.
