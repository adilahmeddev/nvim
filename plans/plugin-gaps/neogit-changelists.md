# neogit: named changelists

- **Upstream:** [NeogitOrg/neogit](https://github.com/NeogitOrg/neogit), MIT, last commit 14 December 2026
- **Route:** vendored at `vendor/neogit/`, unmodified upstream `d2e984a` so far
- **Parity plan:** "Changelists" under what will not match

This is the largest gap in the set and the one most likely to be dropped. Do it last, and decide then whether the git index and stash are enough.

## Gap

In the IDE, uncommitted changes sit in named changelists. You keep unrelated work apart, commit one list at a time, and shelve a list to bring it back later.

neogit shows what git has: untracked, unstaged and staged changes, plus stashes. Its README and docs do not mention changelists. Git itself has no such concept, so the lists have to be something neogit keeps and draws on top of git.

## Expected behaviour

1. A repository has one or more named changelists. One is the default, and one is active.
2. Every file with uncommitted changes belongs to exactly one changelist. Files are assigned whole; there are no per-hunk lists.
3. The neogit status buffer (`<leader>gg`) shows unstaged changes grouped under changelist headings, each with a file count, each foldable.
4. A key on a file moves it to another changelist, chosen from a list that also offers "new changelist".
5. A newly modified file joins the active changelist. A file already in a list stays there when it changes again.
6. Committing a changelist stages exactly its files and opens the usual commit editor. Files in other lists are left as they were, staged or not.
7. Shelving a changelist stashes exactly its files under the list's name. Unshelving restores them into a list of that name.
8. Changelists can be created, renamed and deleted. Deleting one moves its files to the default list.
9. Assignments are stored inside `.git/`, so nothing is added to the working tree or to a commit, and they survive restarting Neovim.
10. Git used outside Neovim keeps working. A file committed or reverted elsewhere simply leaves its list the next time the status buffer refreshes.
11. With only the default changelist, the status buffer looks exactly as it does today.

## Not in scope

- Per-line or per-hunk changelists.
- Changelists across more than one repository.
- Showing changelists anywhere but neogit, such as gitsigns or neo-tree.
