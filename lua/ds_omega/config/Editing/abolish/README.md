# abolish

Case coercion and flexible abbreviation/substitution.

## Why this plugin

vim-abolish provides two distinct features used here:

1. **Coercion** — the `cr` family of mappings that convert between `camelCase`,
   `snake_case`, `UPPER_CASE`, `Title Case`, etc. The default `cr` prefix is remapped
   to a custom key (see `K.coerce`). This is the primary reason the plugin is kept:
   it's the most complete and battle-tested coercion implementation.

2. **Flexible substitution** — `:Subvert` enables `S/ruby/python` which intelligently
   handles case variants (`Ruby`, `RUBY`, `ruby` all match). Used in replace keymappings
   throughout the config.

**Not used:** Abbreviation expansion (`iabbrev` and friends) — the config has its own
`abbreviations.vim` for that.

## Relation to text-case.nvim

`text-case.nvim` overlaps with coercion but adds Telescope-based interactive conversion
and LSP-aware renaming. For simple coercion mappings, abolish is preferred (fewer
dependencies, more predictable). text-case fills the gap for interactive/LSP use cases.
