# refactoring.nvim: Zig support

- **Upstream:** [ThePrimeagen/refactoring.nvim](https://github.com/ThePrimeagen/refactoring.nvim), MIT, last commit 24 November 2026
- **Route:** vendored at `vendor/refactoring.nvim/`, unmodified upstream `179db16` so far. The plugin is vendored for gaps 8 to 10 anyway, so Zig support goes into the same copy
- **Parity plan:** Phase 2 and the Language servers table

## Gap

refactoring.nvim lists C, C#, C++, Go, Java, JavaScript and TypeScript, Kotlin, Lua, PHP, PowerShell, Python, Ruby, Rust and Vimscript. Zig is not among them, and the plugin ships no `queries/zig` directory.

zls does not fill the hole. Its `refactor` code actions are conversions between string literals and multiline strings. The rest are quick fixes: discard an unused value, remove a pointless discard, fix a variable that is never mutated, rename a function to camelCase, and organize imports. There is no extract or inline.

The plugin is built to take a new language from outside its own repository: it reads tree-sitter queries from the config's `queries/<lang>/` directory and code-generation functions from its setup options. Zig support is therefore mostly new query files and code-generation functions, and should need little or no change to the language-agnostic Lua.

## Expected behaviour

The mappings are the ones from the parity plan and behave in Zig buffers as they do in Rust or Go buffers.

1. **Extract variable** (`<leader>rv`). The selected expression becomes `const name = <expr>;` on the line above, inside the same block, and every identical occurrence in that scope is replaced by `name`.
2. **Extract function** (`<leader>rm`). The selection moves into a new `fn` placed above the enclosing function. Every local the selection reads becomes a parameter. A value the selection produces and the rest of the function uses becomes the return value.
3. Parameter and return types come from zls. Where zls cannot supply a type, the result contains an obvious placeholder to fill in. It never contains a guessed type that compiles to the wrong thing.
4. A selection that contains `try` produces a function returning an error union, and the call site gets `try`.
5. **Inline variable** (`<leader>ri`). A `const` is replaced by its initializer at every reference, and its declaration is removed. A `var` that is assigned again after its declaration is refused with a message.
6. **Inline function** follows the plugin's existing rule: only functions with a single `return`.
7. **Refactor this** (`<leader>rr`) lists these actions for Zig buffers.
8. The debug-print helpers emit `std.debug.print` calls with the plugin's usual location label, and the cleanup action removes them.
9. Every result is unchanged by `zig fmt` and passes `zig ast-check`.
10. Each action is one undo step.

## Not in scope

- Change signature, move and safe delete. The plugin has none of these for any language.
- Comptime-aware refactoring, such as extracting part of a `comptime` block or an `inline for` body. Refuse with a message.
