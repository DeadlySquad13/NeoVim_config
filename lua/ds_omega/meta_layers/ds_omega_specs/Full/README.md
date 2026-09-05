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

<!-- ## AUTO-GEN START -->
## Layers

- **[WindowManagement](../../../config/WindowManagement/README.md)**
- **[Completion](../../../config/Completion/README.md)**
- **[FirenvimPython](../../../config/FirenvimPython/README.md)**
- **[Assistance](../../../config/Assistance/README.md)**
- **[Highlighting__Themes](../../../config/Highlighting__Themes/README.md)**
- **[DataCenter](../../../config/DataCenter/README.md)**
- **[TaskManagement](../../../config/TaskManagement/README.md)**
- **[NeovimDevelopment](../../../config/NeovimDevelopment/README.md)**
- **[SearchAndReplace](../../../config/SearchAndReplace/README.md)**
- **[Writing](../../../config/Writing/README.md)**
- **[Orgmode](../../../config/Orgmode/README.md)**
- **[Markdown](../../../config/Markdown/README.md)**
- **[Workspace__QuickfixList](../../../config/Workspace__QuickfixList/README.md)**
- **[Workspace](../../../config/Workspace/README.md)**
- **[EditorManagement](../../../config/EditorManagement/README.md)**
- **[Testing](../../../config/Testing/README.md)**
- **[Editing](../../../config/Editing/README.md)**
- **[Ui](../../../config/Ui/README.md)**
- **[TextObjects](../../../config/TextObjects/README.md)**
- **[AiAssistance](../../../config/AiAssistance/README.md)**
- **[ProjectManagement](../../../config/ProjectManagement/README.md)**
- **[Notebooks](../../../config/Notebooks/README.md)**
- **[Integrations](../../../config/Integrations/README.md)**
- **[Navigation](../../../config/Navigation/README.md)**
- **[Navigation-files](../../../config/Navigation-files/README.md)**
- **[Git](../../../config/Git/README.md)**
- **[Commands](../../../config/Commands/README.md)**
- **[Highlighting](../../../config/Highlighting/README.md)**
- **[Architecturing](../../../config/Architecturing/README.md)**
- **[Snippets](../../../config/Snippets/README.md)**
<!-- ## AUTO-GEN END -->
