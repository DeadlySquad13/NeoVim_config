# yanky

Enhanced yank/paste with a ring buffer and Telescope integration.

## Why this plugin

Provides a yank history ring (cycle through previous yanks with paste), a text object
for the last put text (`yip`/`yap`), and Telescope-based browsing of yank history.
System clipboard sync with the ring is explicitly disabled to keep the ring pure.
Cursor preservation is delegated to YankAssassin (separate plugin). Highlight on
put is handled by a dedicated autocommand for finer control.
