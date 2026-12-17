# refactoring.nvim: Move

- **Upstream:** [ThePrimeagen/refactoring.nvim](https://github.com/ThePrimeagen/refactoring.nvim), MIT, last commit 24 November 2026
- **Route:** vendored at `vendor/refactoring.nvim/`, unmodified upstream `179db16` so far
- **Parity plan:** "Change Signature, Move, Safe Delete" under what will not match

Builds on [safe-delete.md](safe-delete.md), which has to be in place first. This is the largest of the three.

## Gap

The IDE's Move takes a declaration to another file and fixes every import and reference.

Moving a whole file is already covered. The parity plan hooks neo-tree's rename and move to the language server through `Snacks.rename`, kotlin-lsp moves files and packages with their imports, and gopls moves a package when it is renamed.

Moving a declaration is not covered. refactoring.nvim can extract a function to a file and nothing more. What the language servers offer, checked on 17 December 2026:

| Server | What it has |
| --- | --- |
| gopls | Extract selected top-level declarations to a new file, named after the first one |
| rust-analyzer | Move a module to its own file, extract items into a module, move a constant into an `impl` |
| clangd | Move a function body between its declaration and an out-of-line definition |
| kotlin-lsp, zls, basedpyright, `tsc`, `lua_ls` | Nothing |

## Expected behaviour

1. `<leader>rt`, aliased to F6, works on the top-level declaration under the cursor, or on several selected in Visual mode: functions, types, classes or structs, and constants.
2. It asks for a destination: an existing file chosen from a picker, or a new path.
3. The declaration leaves the source file and arrives in the destination with its doc comment, attributes, annotations or decorators.
4. Every reference in the workspace is fixed. Each file that uses the symbol gets its import added or rewritten, including the source file if it still uses the symbol.
5. The destination gains the imports the moved code needs. The source file loses imports it no longer uses.
6. A new destination file is created with the right header for the language, such as a Go or Kotlin `package` line. For Rust, the parent module gains the `mod` declaration.
7. Before anything changes, a preview shows every file that will be edited, as a diff. Cancelling leaves every buffer untouched.
8. The preview lists conflicts: a name already taken in the destination, and an import cycle where the language forbids one.
9. If the move would make something unreachable, the preview says so and offers to widen its visibility. Visibility is never widened silently. In Go, where that means renaming, it is reported as a conflict.
10. Where the server has its own action for the case, as in the table above, that action does the work.
11. Changed buffers are left modified and unsaved, as `grn` leaves them, each as one undo step, and the changed files are listed in the quickfix list.
12. It works for Rust, Go, Zig, Kotlin, TypeScript and Python.

## Not in scope

- Moving members between classes: pull up, push down, move to companion.
- Moving nested or local declarations.
- Moving packages and directories. That stays with the file-move flow.
- C, C++ and Lua.
