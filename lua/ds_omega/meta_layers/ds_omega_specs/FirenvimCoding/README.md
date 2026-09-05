# FirenvimCoding

A stripped-down plugin set optimized for the browser-embedded Neovim (Firenvim).

This meta-layer loads a subset of the Full layer's plugins, excluding ones that don't
work well in a browser context (file trees, terminal integration, etc.) and ones
that cause performance issues in small editor windows.

**When to use:** When NeoVim is running inside a browser text field via Firenvim.

**Differences from Full:**
- Loads only specific plugins from some layers (e.g. `Integrations.firenvim` instead
  of the full Integrations layer, `NeovimDevelopment.debuglog` instead of the full layer)
- Excludes layers: Architectureing, Commands, Editing (partially), Highlighting__Themes,
  Integrations (full), Markdown (full), Navigation-files, NeovimDevelopment (full),
  ProjectManagement, Snippets, TaskManagement, Testing, Ui (needs filtering),
  WindowManagement, Workspace, Workspace__QuickfixList

<!-- ## AUTO-GEN START -->
## Layers

- **[Completion](../../../config/Completion/README.md)**
- **[Assistance](../../../config/Assistance/README.md)**
- **[Ui](../../../config/Ui/README.md)**
- **[Markdown](../../../config/Markdown/README.md)**
- **[NeovimDevelopment](../../../config/NeovimDevelopment/README.md)** _(partial: NeovimDevelopment.debuglog)_
- **[SearchAndReplace](../../../config/SearchAndReplace/README.md)**
- **[EditorManagement](../../../config/EditorManagement/README.md)**
- **[Editing](../../../config/Editing/README.md)**
- **[Writing](../../../config/Writing/README.md)**
- **[Orgmode](../../../config/Orgmode/README.md)**
- **[Workspace__QuickfixList](../../../config/Workspace__QuickfixList/README.md)**
- **[Navigation](../../../config/Navigation/README.md)**
- **[Highlighting](../../../config/Highlighting/README.md)**
- **[Integrations](../../../config/Integrations/README.md)** _(partial: Integrations.firenvim)_
- **[Commands](../../../config/Commands/README.md)**
- **[TextObjects](../../../config/TextObjects/README.md)**
- **[Architecturing](../../../config/Architecturing/README.md)**
- **[Snippets](../../../config/Snippets/README.md)**
<!-- ## AUTO-GEN END -->
