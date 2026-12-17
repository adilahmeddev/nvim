# neotest-zig: a working Zig test adapter

- **Upstream:** [lawrence-laz/neotest-zig](https://github.com/lawrence-laz/neotest-zig), MIT, last commit 16 March 2025
- **Route:** vendored at `vendor/neotest-zig/`, unmodified upstream `de63f3b` so far
- **Parity plan:** Phase 3, where Zig tests currently fall back to an overseer task

## Gap

The adapter's README targets Zig 0.14 and Neovim 0.10. Its code requires plenary, and its setup instructions predate the nvim-treesitter `main` rewrite. The config here runs Neovim 0.12 with nvim-treesitter `main`, and Mason's zls is 0.17.1, so the adapter is three Zig releases behind with no upstream activity for 21 months.

What upstream documents today: it runs tests in single `.zig` files and in projects with a `build.zig` that has a standard `test` step, filters to an exact test, and times each test. It does not support a mix of loose files and `build.zig` in one project.

## Expected behaviour

1. The adapter loads on Neovim 0.12 with nvim-treesitter `main`. Beyond neotest itself it needs only an installed `zig` tree-sitter parser.
2. It works with the `zig` that resolves on `PATH` from the project directory, so projects pinned to different Zig versions each use their own.
3. Every `test "name" { }` and `test identifier { }` block appears in the test tree (`<leader>ns`), grouped by file, including tests declared inside container types.
4. Run nearest (`<leader>nr`) runs exactly one test. No other test in the file executes.
5. Run file and run project use `zig build test` when the project has a `build.zig` with a `test` step, and `zig test <file>` otherwise.
6. Each test reports its own result: passed, failed or skipped, with a gutter mark on the `test` line and its duration.
7. A failing test carries its message and stack trace, and jumping to the failure lands on the failing line.
8. A leak reported by `std.testing.allocator` shows as a failure of the test that leaked.
9. A compile error fails the run visibly and puts the compiler's message on the offending line as a diagnostic. It is never reported as "no tests found" or as every test failing without a reason.
10. Debug nearest (`<leader>nd`) stops at a breakpoint inside the test, using the `codelldb` adapter from `debug.lua`.
11. Tests added or renamed in a buffer appear in the tree after saving, without restarting Neovim.

## Not in scope

- Running Moon's own test runner. That is a separate adapter.
- Build steps other than `test`.
