# Plugin gaps: closing what the parity plan leaves

See [implementation and verification](../implementation.md) for the current status of all twelve features and remaining acceptance work.

Written 17 December 2026. This plan follows [`../jetbrains-parity.md`](../jetbrains-parity.md) and assumes that plan has been applied first.

The parity plan gets most JetBrains features from plugins as they ship. Twelve gaps remain where a plugin is stale, partial, or missing a behaviour the IDE has. Each has its own file here, stating the gap as it stands today and how the feature should behave once it is closed. None of the files say what code has to change.

Nothing is forked and nothing is sent upstream. Where a plugin's own source has to change, the plugin is vendored: a plain copy of its files lives in this repository under [`vendor/`](../../vendor/README.md) and is changed there.

## The gaps

Listed in the order to do them: what blocks daily work first, the largest and least certain last.

| # | File | Plugin | Gap | Route |
| --- | --- | --- | --- | --- |
| 1 | [neotest-zig.md](neotest-zig.md) | neotest-zig | Stale since March 2025; targets Zig 0.14 and Neovim 0.10 | Vendored |
| 2 | [refactoring-zig.md](refactoring-zig.md) | refactoring.nvim | No Zig support, and zls has no extract or inline | Vendored |
| 3 | [overseer-run-configurations.md](overseer-run-configurations.md) | overseer.nvim | No current run configuration, nothing remembered per project | Module in this repo; vendor only if blocked |
| 4 | [trouble-find-usages.md](trouble-find-usages.md) | trouble.nvim | Usages are a flat list per file, with no read, write or import grouping | Vendored |
| 5 | [telescope-search-everywhere.md](telescope-search-everywhere.md) | telescope.nvim | No picker that merges files, classes, symbols and actions | Extension in this repo; telescope itself untouched |
| 6 | [neotest-kotlin.md](neotest-kotlin.md) | neotest-kotlin | Kotest only; no JUnit, `kotlin.test` or Maven | Vendored |
| 7 | [mini-sessions-per-project.md](mini-sessions-per-project.md) | mini.nvim | Sessions are never created automatically, and autoread can restore another project's session | Config in this repo |
| 8 | [safe-delete.md](safe-delete.md) | refactoring.nvim | No Safe Delete; only Kotlin's server has one | Vendored |
| 9 | [change-signature.md](change-signature.md) | refactoring.nvim | No Change Signature; servers offer at most single-parameter moves and removals | Vendored |
| 10 | [move-declaration.md](move-declaration.md) | refactoring.nvim | Files can be moved with their imports, declarations cannot | Vendored |
| 11 | [local-history.md](local-history.md) | file-history.nvim | History is per file and only for saves made in Neovim | Vendored |
| 12 | [neogit-changelists.md](neogit-changelists.md) | neogit | No named changelists | Vendored |

Six plugins are vendored: neotest-zig, refactoring.nvim, trouble.nvim, neotest-kotlin, file-history.nvim and neogit. Gaps 3, 5 and 7 close through the plugin's own extension points, so overseer, telescope and mini.nvim keep loading from upstream. Vendor one of them only if its extension points turn out not to be enough.

Gaps 8, 9 and 10 share their groundwork: find every reference, show a preview, apply one edit across files. Do them in that order.

## Rules for vendored plugins

- A vendored plugin is plain files under `vendor/<name>/`. No submodules, no separate repositories, no forks.
- Each was committed unmodified first, in a commit named `Vendor <name> at <upstream commit>`. `git diff <that commit> HEAD -- vendor/<name>` therefore shows exactly what has been changed here.
- Changes to a vendored plugin are ordinary commits on `master`, like any other change to the config.
- [`vendor/README.md`](../../vendor/README.md) records each plugin's origin, upstream commit and licence. Update it whenever a copy is refreshed.
- lazy.nvim loads a vendored plugin by directory, for example `{ dir = vim.fn.stdpath 'config' .. '/vendor/trouble.nvim', name = 'trouble.nvim' }`. Use that form in place of the `'folke/trouble.nvim'`, `'ThePrimeagen/refactoring.nvim'` and `'NeogitOrg/neogit'` specs when applying the parity plan. lazy does not update or lock a `dir` plugin; the repository is its only version.
- To take a newer upstream version: save the local changes as a patch, replace the directory with the new upstream tree in its own `Vendor <name> at <commit>` commit, then re-apply the patch.
- `.styluaignore` excludes `vendor/`, so this repo's formatter leaves vendored code in its own style.
- Every copy keeps its `LICENSE` file. trouble.nvim is Apache 2.0, which also asks that modified files carry a notice saying they were changed.
- A gap is closed when every line under "Expected behaviour" in its file holds on Linux, Windows and macOS.
- Each expected behaviour should end up as a test in the vendored plugin's own test directory that a person can read, not only as a manual check.

## Secondary tools

Database tools, an HTTP client and a profiler were evaluated but are not gaps to close here. The picks and their drawbacks are in [secondary-tools.md](secondary-tools.md).

## Gaps these plans do not close

| Gap | Why | What to do instead |
| --- | --- | --- |
| Kotlin extract function, change signature and move declaration inside the language server | kotlin-lsp is a read-only mirror and partly closed source, so the server cannot be changed | The server already has extract variable, inline variable, safe delete and file moves. refactoring.nvim and gaps 8 to 10 do the rest from the editor side, without the compiler's knowledge of the code |
| Android tooling | Not an editor-plugin problem | Android Studio |
| Zig extract and inline in the server | zls is a language server, not a plugin; its refactor actions today are string-literal conversions only | Gap 2 covers this on the editor side |
| TypeScript refactorings from the server | The native `tsc` server's source has quick-fix code actions only, no extract, inline or move | refactoring.nvim covers extract and inline; gaps 8 to 10 cover the rest |
| Coverage in the gutter | neotest does not collect coverage, and nvim-coverage has had no commit since December 2024 | Open |
| Moon file icon | nvim-web-devicons takes icons from configuration | The override in `icons.lua` (parity plan, Step 0) |
| Go debug adapter entry | Configuration, not a missing feature | nvim-dap-go, or a `delve` entry in `debug.lua` |

## Deliberately not carried over

The IDE's Double Shift shortcut is not a gap. A double tap of a modifier does not fit Neovim, so Search Everywhere is reached through a leader mapping and nothing in these plans tries to detect modifier taps.
