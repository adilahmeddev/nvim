# JetBrains configuration and verification

The original [parity plan](jetbrains-parity.md) and [acceptance criteria](plugin-gaps/README.md) describe the starting point. This page tracks the implementation. Full acceptance across Windows, Linux and macOS remains open.

## Setup

Use Neovim 0.13, a Nerd Font, Git, ripgrep, a C compiler and a recent tree-sitter CLI. Lazy installs the pinned upstream plugins and loads six modified plugins from this repository. Mason installs the language servers, linters and debug tools. Rust uses rustaceanvim with rust-analyzer on PATH. For Moon, set `MOON_GRAMMAR` to a checkout of the tree-sitter grammar if it lives outside the two paths in [treesitter.lua](../lua/kickstart/plugins/treesitter.lua). The Moon executable must support `moon lsp`.

[IdeaVim mappings](../extras/ideavimrc) and [Ghostty unbindings](../extras/ghostty.conf) are provided for other machines. Check the IDE action IDs in your IDE. The terminal must pass modified function keys through to Neovim. Windows uses forward slashes for consistent Neotest path matching.

## Using the features

Space is the leader. See which-key for the complete mapping list.

| Keys | Behavior |
| --- | --- |
| Space e and backslash | Dock Project on the left or open the floating file browser |
| Space se | Search Everywhere. Tab and Shift-Tab cycle filters. Space sf remains the file picker |
| Space xu | Find Usages. Ctrl-U cycles all, writes and reads in the panel. Unclassified entries stay visible under All |
| Space xx, xX, xs, xt, xc | Project and file problems, structure, TODOs and incoming calls |
| Space tt, tz, . | Terminal, distraction-free mode and scratch buffer |
| Space or, oo, od, ot | Choose, rerun, debug and show tasks. Shift-F10 and Shift-F9 use the current configuration |
| Space nr, nf, np, nd, ns, no | Nearest, file, project, debug nearest, test tree and output |
| Space rr, rv, rm, ri | Refactoring menu, extract variable, extract function and inline variable |
| Space rd, rs, rt | Safe Delete, Change Signature and Move. Review diffs in a floating panel. Enter applies and q or Esc cancels |
| Space lf, ld, lp, ll | Local file, folder or project history and manual label |
| Space gg, gc, gd, gh | Neogit, commit, diff and Git file history |
| Space gm, gL inside Neogit | Move a file to another list or manage, commit, shelve and unshelve lists |

Change Signature shows one row per parameter and a final return type. Move with j/k, press e to edit the selected field, a to add a parameter, d to remove it, and J/K to move it down or up. Press u to undo an edit. For a new Kotlin parameter, for example, enter `limit: Int` and then `10` for the expression to insert at call sites. Fixed parameters stay in place. Press Enter to preview.

Refactoring and history diffs support ]f and [f to jump between files. Approved workspace edits stay in modified buffers. Inspect the quickfix list and save when ready.

Local History uses an independent content store in Neovim's data directory. Defaults are 30 days and 1 MiB per file. It skips ignored files, symbolic links, the home directory and filesystem roots. Non-ignored configuration and credentials can be retained. In the timeline Enter shows the snapshot diff, Ctrl-O opens an old file, Ctrl-D compares against the current version, Ctrl-R reverts the scope and Ctrl-S selects files to revert. In the revert panel, Space toggles a file, y confirms the checked changes on disk, and q or Esc cancels. Save pending edits first.

## Verification

Run from the active Neovim configuration root after installing dependencies. The suites create disposable projects. The Neogit test substitutes a noninteractive commit message in a temporary repository. It checks renamed and untracked files alongside unrelated staged and unstaged changes. The fixture disables the file watcher to avoid an intermittent Windows shutdown timeout. Automatic refresh during shutdown still needs interactive verification. Separate tests cover shelving and restoring partially staged files.

```sh
nvim -u NONE -i NONE -l tests/run.lua
nvim -u NONE -i NONE -l tests/run.lua --full
```

The full run also needs Zig 0.17 on PATH outside a project, Go and gopls, CodeLLDB, Gradle and a JDK. The Gradle fixture resolves Kotlin and JUnit dependencies. The [Zig tests](../vendor/neotest-zig/tests/) include a live breakpoint and discovery after saving. The [Go integration test](../tests/gopls.lua) exercises a real language server. The [shared fixtures](../vendor/refactoring.nvim/tests/workspace_cases.lua) cover parameter parsing in the nine requested languages.

## Open acceptance work

- macOS has not been exercised. Linux has a separate core run. The full toolchain and language-server integration checks target Windows.
- The refactorings use syntax trees and LSP references. A workspace can have dynamic callers, aliases, shadowed names and indirect implementations the server does not expose. Complete hierarchy discovery, moving declarations with complex imports or transitive cycles, and server actions implemented as commands or file operations need more coverage. Review the preview and run the project tests. Formatting and organize-imports may make additional edits after approval.
- The Zig runner targets 0.17. Build-mode files need to be included by the project's test step. Nearest compiles the selected file directly, which can lack build-defined modules. Zig function inlining handles local single-return calls. Type information that zls cannot supply uses a compile-time placeholder.
- The Kotlin integration test covers a multi-module JVM build. Android variant selection uses the module build file. Custom Gradle source sets, report directories, mixed Kotest and JUnit files and nonstandard parameterized display names need project-specific verification.
- History records saved files and project snapshots, so unsaved refactorings are labels until saved. Rapid changes between scans may collapse into one snapshot.
- Coverage, Android Studio tooling and the [secondary tool evaluation](plugin-gaps/secondary-tools.md) remain outside the implementation scope.
