# mini.sessions: one automatic session per project

- **Upstream:** [nvim-mini/mini.nvim](https://github.com/nvim-mini/mini.nvim), MIT, last commit 17 December 2026
- **Route:** configuration in this repo, using `MiniSessions.write`, `MiniSessions.read` and the module's hooks. Nothing vendored
- **Parity plan:** Phase 1, "Reopen project as you left it"

## Gap

The IDE reopens a project with the files and layout you left. Nothing has to be saved by hand.

mini.sessions is explicit that it does not do this. Its help says there is no automated new session creation and that `MiniSessions.write()` is called manually. Its `autoread` option reads the local session if the working directory has one and otherwise the most recently written global session. So with `autoread` on, opening Neovim in a project that has no session of its own restores a different project's files.

The module's author chose this on purpose. Everything needed to build the behaviour on top is exposed, which is why this is configuration and not a vendored copy.

## Expected behaviour

1. Starting `nvim` with no arguments inside a project restores that project's windows, buffers and working directory as they were at the last exit.
2. Starting `nvim` with a file or directory argument restores nothing.
3. The first exit from a project creates its session with no manual step. Later exits update it.
4. A project with no session opens the mini.starter screen. It never opens another project's session.
5. Sessions are keyed by project root, which is the git root, or the working directory when there is no repository.
6. Session files live in Neovim's data directory. No `Session.vim` appears in any working tree.
7. The mini.starter screen lists the most recent project sessions, newest first, and choosing one switches to that project.
8. Tool windows do not come back as empty splits. neo-tree, Trouble, the debug view, the terminal and the test tree are closed before the session is written.
9. Exiting from the start screen, with no file opened, writes nothing.
10. Two Neovim instances in the same project do not corrupt the session. The last one to exit wins.

## Not in scope

- Restoring terminal contents, the debugger state or running tasks.
- Sharing sessions between machines.
