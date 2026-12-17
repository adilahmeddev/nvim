# Vendored plugins

Plain copies of upstream plugins that this config changes in place. Why they are here, and how each is expected to behave once changed, is in [`plans/plugin-gaps/`](../plans/plugin-gaps/README.md).

| Directory | Upstream | Upstream commit | Commit date | Licence | Local changes |
| --- | --- | --- | --- | --- | --- |
| `neotest-zig/` | [lawrence-laz/neotest-zig](https://github.com/lawrence-laz/neotest-zig) | `de63f3b9a182d374d2e71cf44385326682ec90e7` | 16 Mar 2025 | MIT | None yet |
| `trouble.nvim/` | [folke/trouble.nvim](https://github.com/folke/trouble.nvim) | `2013559c707ee997a205b29fb21cdde058bb9ad7` | 8 Dec 2026 | Apache 2.0 | None yet |
| `neotest-kotlin/` | [codymikol/neotest-kotlin](https://github.com/codymikol/neotest-kotlin) | `915637eb1f6e384c30c4a71c0dd414a8e5d77abc` | 13 Dec 2026 | MIT-style | None yet |
| `neogit/` | [NeogitOrg/neogit](https://github.com/NeogitOrg/neogit) | `d2e984a303db33cf8575201b6a96e29bf757bbcf` | 14 Dec 2026 | MIT | None yet |

Each directory holds every file upstream tracks at that commit, including two `.luarc.json` files this repo's `.gitignore` would otherwise skip. Nothing in `vendor/` is loaded until a lazy.nvim spec points at it with `dir`.
