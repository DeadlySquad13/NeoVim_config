# substitute

Operator-style text substitution (replace with register/clipboard content).

## Why this plugin

Provides `s` as an operator that replaces text under the cursor or selection, analogous
to how `d` deletes and `y` yanks. Works with the system clipboard and registers.
Custom keymappings loaded from a separate module. This is preferred over Vim's `:s`
for interactive replacements because it works as a proper text object operator.
