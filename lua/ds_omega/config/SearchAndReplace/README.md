# SearchAndReplace

Search and replace tools — regex-based, AST-based, and project-wide.

**Placement criteria:** Plugins that perform *search and replace* operations. Includes
grug-far (project-wide with astgrep), nvim-rip-substitute (ripgrep-powered popup),
and ssr (structural/treesitter-based). Distinguished from Navigation by the replace
action.

## Plugin details

### grug_far
Interactive project-wide search and replace using the `astgrep` engine. Lazy-loaded on
`:GrugFar` and `:GrugFarWithin` commands. AST-aware search for structured code patterns
that regex can't express well.

### nvim_rip_substitute
Ripgrep-powered search and replace with popup UI. Mapped to `<leader>r` in normal and
visual modes. Fast, interactive replacement combining ripgrep's speed with a visual
substitution interface. **Complementary to grug-far:** rip-substitute for quick
buffer/project regex replacements; grug-far for AST-aware structural replacements.

### ssr
Structural search and replace operating on treesitter syntax trees. Mapped to
`<Leader>sr`, opens a floating window. Custom keymaps: Tab/Shift-Tab for next/prev,
Enter for confirm, `<Leader><Enter>` for replace-all. For complex multi-line refactorings
like reordering function arguments or restructuring table entries.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
