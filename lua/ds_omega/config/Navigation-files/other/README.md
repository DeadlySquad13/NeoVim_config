# other

Jump between related files (source ↔ test, component ↔ styles, etc.).

## Why this plugin

A custom fork (`create-file` branch) that adds the ability to create target files
if they don't exist. Mapped to `<Leader>n6`. Extensive file-pair mappings for:
React (.tsx ↔ .pcss, .module.sass, .constants.ts, .hooks.ts), NestJS, Ansible,
TypeScript tests (.ts ↔ .jest.ts), Go tests (.go ↔ .test.go), and the config's
own Lua module structure (init/settings/keymappings triads).
