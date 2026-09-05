# dial

Enhanced increment/decrement (`Ctrl-A`/`Ctrl-X`) for dates, booleans, hex, markdown
headers, and Nix toggles.

## Why this plugin

Vim's built-in `Ctrl-A` only handles numbers. dial.nvim extends this to:
- Booleans (`true`↔`false`)
- Date formats (`YYYY/MM/DD`, `YYYY.MM.DD`)
- Hex integers
- Markdown heading levels
- Nix `enabled`/`disabled` toggles

All configured with a single default group plus a filetype-specific Nix group.
