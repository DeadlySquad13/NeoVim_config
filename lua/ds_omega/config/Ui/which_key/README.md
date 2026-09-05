# which_key

Popup keybinding discoverability — shows available key sequences as you type.

## Why this plugin

The discoverability layer for the extensive custom keybinding system. Loaded eagerly
with highest priority (10000) so all keymappings are registered first. Shows marks,
registers, and spelling suggestions. Presets for motions, text objects, z-prefix, and
g-prefix. On startup, loads all keymappings from the centralized keymappings module
and applies them per-mode. Without this, the custom keybindings would be invisible.
