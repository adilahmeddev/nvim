# Secondary tools: database, HTTP client, profiler

Checked on 17 December 2026. These are lower priority than the gap files. This is an evaluation of what exists, not a statement of expected behaviour, and nothing here is vendored.

| IDE tool | Pick | Why | Main drawback |
| --- | --- | --- | --- |
| Database tools | vim-dadbod with vim-dadbod-ui and vim-dadbod-completion | Maintained, runs on Linux, Windows and macOS, and has a blink.cmp source | Results are a text buffer, not an editable grid |
| HTTP client | rest.nvim | Runs `.http` files with only `curl`, and needs no licence | Last commit a year ago; less of the JetBrains `.http` format than kulala |
| Profiler | perfanno.nvim | Puts sample counts on source lines from any profiler that can write flamegraph-format stacks | You run the profiler yourself, and there is no flame graph view |

## Database tools

**[vim-dadbod](https://github.com/tpope/vim-dadbod)** (last commit 6 January 2026) runs queries through each database's own command-line client. It ships adapters for PostgreSQL, MySQL and MariaDB, SQLite, SQL Server, Oracle, DuckDB, ClickHouse, BigQuery, Snowflake, MongoDB, Redis and others.

**[vim-dadbod-ui](https://github.com/kristijanhusak/vim-dadbod-ui)** (last commit 17 December 2026) adds the tool window: a drawer of connections, schemas and tables, saved queries, bind parameters, asynchronous execution, and a jump from a result to the row a foreign key points at. Its README says it is tested on Linux, Mac and Windows.

**[vim-dadbod-completion](https://github.com/kristijanhusak/vim-dadbod-completion)** (last commit 24 October 2026) completes table and column names and documents a blink.cmp provider, so it fits the completion setup already in the config.

**[nvim-dbee](https://github.com/kndndrj/nvim-dbee)** is the alternative. It has a Go backend and needs no command-line clients, but its README calls it alpha and its last commit is 25 July 2025.

Against the IDE: each database's client has to be installed, results cannot be edited in place, and there are no schema diagrams.

## HTTP client

**[kulala.nvim](https://github.com/mistweaverco/kulala.nvim)** (last commit 17 December 2026) is the closest match on features. It supports the JetBrains `.http` format with scripting, environments and `http-client.env` files, plus GraphQL, gRPC and WebSocket. The plugin's Lua is MIT licensed, but its README now says that Kulala-Core went private and closed source and that every Kulala tool needs a licence token, requested by opening an issue. That is why it is not the pick.

**[rest.nvim](https://github.com/rest-nvim/rest.nvim)** (last commit 12 December 2025) runs `.http` files through `curl`, with environment variables, response-based variables, Lua scripting, cookies and a formatted response window. It needs Neovim 0.10.1 or later, `curl`, and the `http` tree-sitter parser, which nvim-treesitter lists as unstable. Its lazy.nvim install uses rockspec dependencies, so it needs a lazy.nvim newer than v11 with luarocks available, which is the part most likely to be awkward on Windows.

Against the IDE: its commands cover running a request, re-running the last one and choosing an environment file. Environments are dotenv files, not the IDE's `http-client.env.json`, and there is no request history view.

The choice between them is yours: kulala if the licence token is acceptable and you share `.http` files with the IDE, rest.nvim otherwise.

## Profiler

**[perfanno.nvim](https://github.com/t-troebst/perfanno.nvim)** (last commit 20 January 2026) annotates each source line with the samples that landed on it, including time in the functions it calls. It reads `perf` output, or any `;`-separated folded stacks in flamegraph format, so one plugin covers every compiled language in the config. It can list the hottest lines and functions through telescope and jump to them. It needs Neovim 0.10, and tree-sitter for its per-function commands.

It does not start a profiling run. Recording is a command you run, which fits an overseer task per project. `perf` itself is Linux only; on Windows and macOS another profiler has to produce the folded stacks.

Against the IDE: no flame graph or call tree view inside the editor, no memory or allocation profile, and no "profile this run configuration" action.

`Snacks.profiler`, which arrives with snacks.nvim in the parity plan, profiles Neovim's own Lua. It is useful for the config and of no use for project code.

## Coverage, for completeness

[nvim-coverage](https://github.com/andythigpen/nvim-coverage) is the usual gutter-coverage plugin. Its last commit is 18 December 2024, so it was not looked at further. Coverage stays an open gap.
