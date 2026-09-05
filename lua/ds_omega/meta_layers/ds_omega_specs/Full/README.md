# Full

The complete plugin set — all layers loaded for a full Neovim experience.

This is the default meta-layer used for normal (non-browser) Neovim sessions. It
pulls in every feature layer, providing the complete set of editing, navigation, LSP,
completion, UI, and integration plugins.

**When to use:** Daily driver — terminal Neovim or GUI (FVim, Neovide, Goneovim).

**Placement criteria:** Any new feature layer should be added here unless it's
specifically for a constrained environment (like Firenvim) or conditional on external
services (like DataCenter which requires Taskwarrior).

Layers are loaded via lazy.nvim's `{ import = '<Layer>' }` mechanism, which resolves
to `ds_omega.config.<Layer>`. Partial imports (e.g. `{ import = 'Integrations.firenvim' }`)
are used when only a specific plugin within a layer should be loaded.
