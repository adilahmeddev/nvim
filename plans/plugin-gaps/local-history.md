# file-history.nvim: project-wide Local History

- **Upstream:** [dawsers/file-history.nvim](https://github.com/dawsers/file-history.nvim), MIT, last commit 21 November 2026
- **Route:** vendored at `vendor/file-history.nvim/`, unmodified upstream `acbda86` so far
- **Parity plan:** "Local History for the whole project" under what will not match

An existing plugin already does the per-file half of this, so it is the base. It is small, about 700 lines of Lua, and shows its lists through snacks.nvim, which the parity plan already adds.

## Gap

The IDE's Local History records every change to a project, whoever made it, and lets you look at or go back to any earlier state of a file, a folder or the whole project. It adds labels on its own when you commit, run tests or refactor.

file-history.nvim today:

- Commits a copy of a file to an internal git repository each time Neovim saves it. The repository is separate from the project's own, by default at `~/.file-history-git`, with the host name in each path.
- Shows one file's history with a diff preview, and can open a version, diff it against the buffer, or revert the buffer to it.
- Lets you tag a backup by hand.
- Lists every file in its repository, and lists changes between two points in time across everything it has recorded.

What is missing against the IDE:

- No project or folder view. The time query covers every file ever edited on the machine.
- Only saves made in Neovim are recorded. A `git checkout`, a formatter, a generator or any other tool changes files without a trace.
- Only a buffer can be reverted, not a folder or a project.
- No automatic labels.
- No retention limit, so the store grows without bound.

## Expected behaviour

1. Every save from Neovim is recorded, as today.
2. When Neovim regains focus, or reloads a buffer because the file changed on disk, changes made to the current project's files by anything else are recorded as one entry labelled as an external change.
3. Files ignored by the project's `.gitignore`, and files over a size limit, are not recorded.
4. `<leader>lf` shows the current file's history, as today: newest first, with time and label, a diff preview, and actions to open, diff or revert.
5. `<leader>ld` shows the history of a folder, either the current file's or the one selected in the Project window. `<leader>lp` shows the whole project's.
6. Folder and project history is a timeline of entries, newest first. An entry shows its time, its label and the files it changed. Opening one shows each file's diff.
7. Saves that happen together, such as `:wa` or a format-on-save across files, are one entry.
8. A file, a selection of files, a folder or the project can be reverted to its state at any entry. That re-creates files deleted since and removes files created since.
9. A revert first lists what it will overwrite, re-create and remove, and asks for confirmation. The revert is itself recorded as an entry, so it can be undone.
10. `<leader>ll` puts a named label on the current state.
11. Labels are added automatically when the project's git `HEAD` changes through a commit, checkout or branch switch, when a neotest run finishes, with its result, and when a refactoring from refactoring.nvim is applied.
12. A deleted file appears in its folder's history and can be restored in place.
13. Entries older than a configurable age are pruned automatically.
14. The store lives in Neovim's data directory. Nothing is written inside a working tree, and the project's own git repository, index and stash are never touched.
15. It works for a project that is not a git repository, and on Linux, Windows and macOS paths alike.
16. Recording never delays or blocks a save. If recording fails, it warns once and the save still succeeds.

## Not in scope

- History of unsaved edits. That is the undo tree.
- History for a selection of lines.
- Sharing history between machines.
