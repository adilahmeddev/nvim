# refactoring.nvim: Safe Delete

- **Upstream:** [ThePrimeagen/refactoring.nvim](https://github.com/ThePrimeagen/refactoring.nvim), MIT, last commit 24 November 2026
- **Route:** vendored at `vendor/refactoring.nvim/`, unmodified upstream `179db16` so far
- **Parity plan:** "Change Signature, Move, Safe Delete" under what will not match

Do this before [change-signature.md](change-signature.md) and [move-declaration.md](move-declaration.md). All three need the same groundwork: find every reference, show a preview, apply one edit across files.

## Gap

The IDE's Safe Delete removes a declaration only after checking that nothing uses it, and shows the usages when something does.

refactoring.nvim has no such action. What the language servers offer, checked on 17 December 2026:

| Server | What it has |
| --- | --- |
| kotlin-lsp | A Safe Delete code action for Kotlin declarations (release v271.3588.0) |
| gopls | Remove an unused parameter, updating callers |
| rust-analyzer | Remove an unused parameter; remove unused imports |
| clangd, zls, basedpyright, `tsc`, `lua_ls` | Nothing |

So outside Kotlin, deleting a declaration means deleting the lines and waiting to see what breaks.

## Expected behaviour

1. `<leader>rd`, aliased to Alt+Delete, works on the declaration under the cursor: a function, method, type, constant, variable, field or parameter.
2. It asks the language server for every reference in the workspace, the same set `grr` shows, and ignores the declaration itself.
3. With no usages, it deletes the whole declaration, including the doc comment, attributes, annotations or decorators attached to it, and leaves no stray blank lines.
4. With usages, it deletes nothing. The usages open in the Find Usages panel with a choice to cancel or delete anyway.
5. References from inside the declaration's own body, such as recursion, do not count as usages.
6. A method that implements an interface or trait, or overrides a parent's method, counts as used.
7. Deleting a parameter removes it from the signature and removes the matching argument at every call site. A call whose argument has side effects is reported and never silently dropped.
8. Where the server has its own action for the case, as in the table above, that action does the work and the flow looks the same.
9. Imports that the deletion leaves unused are removed where the server can organize imports.
10. Before deleting a public or exported symbol, it warns that usages outside the workspace cannot be seen.
11. With no server attached, or a server that cannot find references, it refuses with a message. It never deletes blind.
12. Changed buffers are left modified and unsaved, as `grn` leaves them, and each buffer's change is one undo step.
13. It works for Rust, Go, Zig, Kotlin, TypeScript, Python, C, C++ and Lua.

## Not in scope

- Safe delete of files and directories.
- Searching comments and strings for the name.
- Deleting a whole class hierarchy or every override of a method.
