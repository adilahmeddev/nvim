# overseer.nvim: a current run configuration

- **Upstream:** [stevearc/overseer.nvim](https://github.com/stevearc/overseer.nvim), MIT, last commit 13 December 2026
- **Route:** a module in this config built on overseer's API first. Fork as `adilahmeddev/overseer.nvim` only if persistence or the task list needs a hook overseer does not expose
- **Parity plan:** Phase 3, "Re-run last configuration" under Gaps

## Gap

In the IDE you pick a run configuration once. After that, Run and Debug act on it without asking, the toolbar shows which one is selected, and the choice survives a restart.

overseer has no selected configuration. `:OverseerRun` opens the template chooser every time. Re-running the last task is a recipe in its docs, not a command, and it only looks at tasks still in the list. On its own it keeps nothing about which task you ran once Neovim exits; saving tasks is left to a session manager such as resession.nvim. The pieces to build on exist: `overseer.run_task({ name = ..., params = ... })` starts a task by name without the chooser.

## Expected behaviour

1. Choosing a task through `<leader>or` makes it the current configuration for that project. The project is the git root, or the working directory when there is no repository.
2. Run current (`<leader>oo`, aliased to Shift+F10) starts the current configuration with no prompt. With no current configuration it opens the chooser.
3. Debug current (`<leader>od`, aliased to Shift+F9) starts the same configuration under the debugger when a debug form exists for it, as for Rust debuggables. Otherwise it says that this configuration cannot be debugged and does nothing else.
4. Running the current configuration while it is still running asks whether to stop and rerun, as the IDE does.
5. The current configuration and the five most recent ones are stored per project, outside the repository, and are there after restarting Neovim.
6. The chooser lists recent configurations first, then every template.
7. Parameters entered for a configuration are remembered with it, so a rerun does not ask for them again.
8. The statusline shows the current configuration's name, and its state while it runs: running, succeeded or failed.
9. A configuration whose template no longer exists is dropped from the recent list with a message, not an error.
10. Plain `:OverseerRun`, `:OverseerToggle` and `:OverseerShell` behave as they do today.

## Not in scope

- An editor for run configurations. Templates stay where overseer finds them: cargo, just, make, npm and `.vscode/tasks.json`.
- Compound configurations and before-launch steps.
