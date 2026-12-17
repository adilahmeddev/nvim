# refactoring.nvim: Change Signature

- **Upstream:** [ThePrimeagen/refactoring.nvim](https://github.com/ThePrimeagen/refactoring.nvim), MIT, last commit 24 November 2026
- **Route:** vendored at `vendor/refactoring.nvim/`, unmodified upstream `179db16` so far
- **Parity plan:** "Change Signature, Move, Safe Delete" under what will not match

Builds on [safe-delete.md](safe-delete.md), which has to be in place first.

## Gap

The IDE's Change Signature edits a function's parameters in one dialog and rewrites the declaration and every call to match.

refactoring.nvim has no such action. What the language servers offer, checked on 17 December 2026:

| Server | What it has |
| --- | --- |
| gopls | Move a parameter left or right, and remove an unused parameter, both updating callers |
| rust-analyzer | Remove an unused parameter |
| kotlin-lsp, clangd, zls, basedpyright, `tsc`, `lua_ls` | Nothing |

gopls' documentation says why servers stop there: the protocol gives a refactoring no way to ask the user for input, so general signature rewriting needs logic in the editor. That is the piece to build.

## Expected behaviour

1. `<leader>rs`, aliased to Ctrl+F6, works with the cursor on a function or method name, at its declaration or at any call.
2. It opens an editable view of the signature: one parameter per line with its name and type, and the return type below.
3. In that view you can reorder parameters, rename them, change a type, remove one, and add one. A new parameter takes the expression that existing callers should pass.
4. Before anything changes, a preview shows every file and call site that will be edited, as a diff. Cancelling leaves every buffer untouched.
5. Applying it updates the declaration and every call found through the server's references, across the workspace.
6. At each call, arguments are reordered to match, the argument for a removed parameter is removed, and the given expression is inserted for a new one.
7. Where the language has named arguments, as Kotlin and Python do, calls that pass by name are updated by name and keep their order.
8. Removing a parameter that the function body still uses is refused, with the location of the use.
9. A removed argument that has side effects is flagged in the preview and never silently dropped.
10. Uses that are not calls, such as the function passed as a value, are listed in the preview as needing a manual change.
11. A method that belongs to an interface, trait or class hierarchy changes in the declaration and every implementation together. If they cannot all be found, the refactoring is refused.
12. In C and C++, the header declaration and the definition change together.
13. Default values, variadic parameters and a method's receiver or `self` are preserved.
14. Edited lines are formatted as the file's formatter would format them.
15. Changed buffers are left modified and unsaved, as `grn` leaves them, each as one undo step, and the changed files are listed in the quickfix list.
16. It works for Rust, Go, Zig, Kotlin, TypeScript, Python, C, C++ and Lua.

## Not in scope

- Renaming the function. That is `grn`.
- Changing visibility or modifiers.
- Propagating a new parameter up through the callers' own signatures.
- Converting parameters into a parameter object or builder.
