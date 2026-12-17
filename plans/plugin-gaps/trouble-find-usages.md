# trouble.nvim: Find Usages grouped by usage type

- **Upstream:** [folke/trouble.nvim](https://github.com/folke/trouble.nvim), Apache 2.0, last commit 8 December 2026
- **Route:** vendored at `vendor/trouble.nvim/`, unmodified upstream `2013559` so far
- **Parity plan:** Phase 1, and "Find Usages grouped by read, write, import" under what will not match

## Gap

The IDE's Find Usages window groups results by how the symbol is used: reads, writes, imports, and the declaration, each with a count. That grouping is how you answer "who changes this?" without reading every line.

Trouble's `lsp_references` mode takes the locations from `textDocument/references` and groups them by file. The LSP reply carries locations and nothing about the kind of use, so Trouble has nothing to group on.

## Expected behaviour

1. `Trouble lsp_references`, and therefore `<leader>xu`, groups results by usage type first and by file second. The types are Declaration, Write, Read, Import and Unclassified.
2. Each group header shows its count, and each group folds on its own.
3. Read and write come from the language server's `textDocument/documentHighlight` kinds where the server supports them. Import means the reference sits inside an import or `use` statement, decided from the tree-sitter tree.
4. A reference that cannot be classified goes under Unclassified. No reference is ever dropped.
5. The total across all groups equals the number of results `grr` returns for the same symbol.
6. Results appear as soon as the references arrive, and regroup when classification finishes. The panel never waits on classification before showing anything.
7. A key in the panel cycles a filter through all, writes only and reads only, without asking the server again.
8. With a server that supports neither highlight kinds nor a tree-sitter parser for the language, the panel looks exactly as it does today.
9. It works with every server in this config: rust-analyzer, gopls, zls, clangd, basedpyright, kotlin-lsp, `tsc` and `lua_ls`.
10. Every other Trouble mode is unchanged.

## Not in scope

- The IDE's Find Usages settings dialog, including text occurrences in comments and strings.
- Grouping by module or package.
- Usages in generated or library code beyond what the server returns.
