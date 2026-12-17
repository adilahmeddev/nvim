# telescope.nvim: Search Everywhere

- **Upstream:** [nvim-telescope/telescope.nvim](https://github.com/nvim-telescope/telescope.nvim), MIT, last commit 8 November 2026
- **Route:** a telescope extension inside this config, under `lua/telescope/_extensions/`, registered through `telescope.register_extension`. telescope itself stays as shipped unless a picker needs something the extension API does not give
- **Parity plan:** Phase 1 and the keymap table, where Search Everywhere currently means `<leader>sf`

## Gap

The IDE's Search Everywhere is one list. With nothing typed it shows recent files. As you type it shows files, classes, symbols and actions together, with tabs to narrow to one kind.

telescope has one picker per source: `find_files`, `oldfiles`, `buffers`, `lsp_dynamic_workspace_symbols` and `commands`. No built-in picker merges them, so each kind of search is a separate mapping and a separate list.

## Expected behaviour

1. One picker, on `<leader>se`, replaces `<leader>sf` in the Search Everywhere row of the keymap table.
2. With an empty prompt it lists recent files for the current project, most recent first.
3. As a query is typed it shows, in this order: recent files, project files, classes, other symbols, actions. Each row is labelled with its kind.
4. Classes are workspace symbols of kind class, struct, interface or enum. Actions are Ex commands and the described keymaps.
5. Tab cycles a filter through All, Files, Classes, Symbols and Actions, and the prompt title shows the active filter. Shift-Tab cycles back.
6. Enter does what fits the row: opens the file, jumps to the symbol, or runs the command.
7. File results appear at once. Symbol results arrive when the language server answers and never hold up typing or the file results.
8. With no language server attached, the class and symbol sections are absent and the rest works.
9. The preview shows the file, positioned at the symbol for class and symbol rows.
10. A file that is both recent and matched by the project search appears once.

## Not in scope

- A Double Shift trigger. The IDE's shortcut is deliberately not carried over.
- Text search. That stays on `<leader>sg`.
- Searching IDE-style settings or git history.
