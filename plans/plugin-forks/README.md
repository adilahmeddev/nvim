# Plugin forks: closing the gaps left by the parity plan

Written 17 December 2026. This plan follows [`../jetbrains-parity.md`](../jetbrains-parity.md) and assumes that plan has been applied first.

The parity plan gets most JetBrains features from plugins as they ship. Eight gaps remain where a plugin is stale, partial, or missing a behaviour the IDE has. Each has its own file here, stating the gap as it stands today and how the feature should behave once it is closed. None of the files say what code has to change.

## The gaps

Listed in the order to do them: what blocks daily work first, the largest and least certain last.

| # | File | Plugin | Gap | Route |
| --- | --- | --- | --- | --- |
| 1 | [neotest-zig.md](neotest-zig.md) | lawrence-laz/neotest-zig | Stale since March 2025; targets Zig 0.14 and Neovim 0.10 | Fork |
| 2 | [refactoring-zig.md](refactoring-zig.md) | ThePrimeagen/refactoring.nvim | No Zig support, and zls has no extract or inline | Config in this repo, fork if the core has to change |
| 3 | [overseer-run-configurations.md](overseer-run-configurations.md) | stevearc/overseer.nvim | No current run configuration, nothing remembered per project | Config module first, fork if blocked |
| 4 | [trouble-find-usages.md](trouble-find-usages.md) | folke/trouble.nvim | Usages are a flat list per file, with no read, write or import grouping | Fork |
| 5 | [telescope-search-everywhere.md](telescope-search-everywhere.md) | nvim-telescope/telescope.nvim | No picker that merges files, classes, symbols and actions | Extension in its own repo, no fork |
| 6 | [neotest-kotlin.md](neotest-kotlin.md) | codymikol/neotest-kotlin | Kotest only; no JUnit, `kotlin.test` or Maven | Fork |
| 7 | [mini-sessions-per-project.md](mini-sessions-per-project.md) | nvim-mini/mini.nvim | Sessions are never created automatically, and autoread can restore another project's session | Config, no fork |
| 8 | [neogit-changelists.md](neogit-changelists.md) | NeogitOrg/neogit | No named changelists | Fork |

Four of the eight (2, 3, 5 and 7) do not start as forks. They are here because the expected behaviour still needs pinning down, and because a fork is the fallback if the plugin's extension points turn out not to be enough.

## Rules for every fork

- Nothing is sent upstream. No pull requests are opened; the forks exist for this config only.
- Forks live under `adilahmeddev/` and keep the upstream repository name.
- Patches sit on the fork's default branch, rebased onto upstream when upstream moves. No long-lived side branches.
- The lazy.nvim spec swaps the owner and nothing else, for example `'adilahmeddev/neotest-zig'`. While developing, set `dev = true` on the spec so lazy loads the local checkout from its `dev.path`.
- `lazy-lock.json` is committed (parity plan, Cleanup), so every machine runs the same fork commit.
- A gap is closed when every line under "Expected behaviour" in its file holds on Linux, Windows and macOS.
- Each expected behaviour should end up as a test in the fork that a person can read, not only as a manual check.
- If upstream ships the same behaviour on its own, drop the fork and point the spec back at upstream.

All eight upstream projects are MIT or Apache 2.0 licensed, so forking is permitted.

## Gaps with nothing to fork

These came out of the parity plan too, but no fork closes them.

| Gap | Why a fork does not help | What to do instead |
| --- | --- | --- |
| Kotlin extract, inline, move, change signature | kotlin-lsp is a read-only mirror, partly closed source, and takes no code contributions | refactoring.nvim covers extract and inline for Kotlin; keep the IDE for the rest |
| Android tooling | Not an editor-plugin problem | Android Studio |
| Zig extract and inline in the server | zls is a language server, not a plugin; its refactor actions today are string-literal conversions only | Gap 2 covers this on the editor side |
| Double Shift | Neovim's terminal UI is never told about a lone modifier tap | Leader mapping; a terminal-side remap is the only other route |
| Project-wide Local History | No plugin in the plan records it; `:Undotree` is per file | A new plugin, if wanted, not a fork |
| Coverage in the gutter | neotest does not collect coverage and the plan adds nothing that does | Evaluate a coverage plugin separately |
| Moon file icon | A personal language does not belong in nvim-web-devicons | The override in `icons.lua` (parity plan, Step 0) |
| Go debug adapter entry | Configuration, not a missing feature | nvim-dap-go, or a `delve` entry in `debug.lua` |
