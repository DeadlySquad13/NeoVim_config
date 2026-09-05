# NeoVim Configuration

Personal Neovim dotfiles with a layered plugin architecture powered by lazy.nvim.

## Meta layers

- **[Full](lua/ds_omega/meta_layers/ds_omega_specs/Full/README.md)** — complete plugin set for daily driver
- **[FirenvimCoding](lua/ds_omega/meta_layers/ds_omega_specs/FirenvimCoding/README.md)** — stripped-down set for browser-embedded Neovim
- **[FirenvimPython](lua/ds_omega/meta_layers/ds_omega_specs/FirenvimPython/README.md)** — minimal Python-focused browser set

## Quick start

```bash
# Clone into your Neovim config directory
git clone <repo> ~/.config/nvim

# Open Neovim — lazy.nvim will bootstrap and install plugins
nvim
```

## Architecture

See [`.agents/AGENTS.md`](.agents/AGENTS.md) for detailed documentation on:
- Directory structure and bootstrapping
- How to add new plugins/layers
- Shared utilities (os, logging, prequire, etc.)
- Code style and conventions
- Build/lint/test commands

<!-- ## AUTO-GEN START -->
## Meta layers

- **[FirenvimCoding](lua/ds_omega/meta_layers/ds_omega_specs/FirenvimCoding/README.md)**
- **[FirenvimPython](lua/ds_omega/meta_layers/ds_omega_specs/FirenvimPython/README.md)**
- **[Full](lua/ds_omega/meta_layers/ds_omega_specs/Full/README.md)**
<!-- ## AUTO-GEN END -->
