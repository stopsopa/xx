# Release Notes

Each release has its own `## vX.Y.Z` section. The release workflow copies the section matching the pushed tag to the top of the GitHub release page (`bash/release_notes.sh`), so add the section before running `tag.sh`.

## v2.0.0

- **Nested menus, `--` per level** (breaking): `xx a b -- c d -- e f`. `--` ends the arguments of this `xx`: the script of `a` gets only `b` as `${1}`, everything after the first `--` (`c d -- e f`) is in the bash array `XX_REST`, defined at the top of the generated script. A command which is a submenu passes it to the `xx` it calls (`xx --config "${ctx.configDir}/sub/xx.ts" "\${XX_REST[@]}"`), which splits it the same way, to any depth. Nothing before `--` opens the menu on that level. See "Nested menus" in `README.md`.
- **Breaking**: `xx -- args` used to mean "open the menu, pass `args` to the picked command", and `xx name a -- b` passed `--` and `b` to the script. Now what follows `--` is never in `${1}`, `${2}`..., it is in `XX_REST`. A command which wants it says so: `tool "\${@}" "\${XX_REST[@]}"`, or `npm run build -- "\${XX_REST[@]}"` to give a tool its literal `--`.
- **`ctx.rest`**: new, everything after the first `--` (always an array). `ctx.args` are the arguments up to it.
- Calls without `--` behave exactly as before, the generated script is unchanged.
- **Env vars in `xx --help` are a list of blocks, not a table.** A table is as wide as its longest value: one path or url made every row wrap in the terminal and the columns were gone. Now there is one block for each variable, a long value wraps alone:

  ```
  XX_TMP:
    directory for generated scripts when there is no .git: ${XX_TMP}/xx-<uid>/<hash of
    pwd>.sh (not defined: ${TMPDIR} of the system, then /tmp)
      default     : >${TMPDIR}, then /tmp<
      shell       : ><
      used by xx  : >/tmp< (scripts in >/tmp/xx-1000<)
  ```

  The variables, their defaults and their meaning did not change. What changed with it: the list is at the end of `xx --help` (before it had only the descriptions, and the values were in the table of `--env`), so the help shows the values of your shell too; a variable which is not defined is `><` in `shell` (before: `not defined`), the same as one defined as empty, because both mean "use the default".

- **The env file: `.git/.env`, else `.env`. What it defines wins over the shell.** `xx` reads it at every start, the first file which exists is the one and the other is not looked at: `<repository>/.git/.env`, then `<repository>/.env` (`<repository>` is the root of the git repository the current directory is in, also from a subdirectory; outside of a repository only `./.env`). Only variables of `xx` are taken from it (all except `XX_BIN`, which `xx.sh` needs before the binary starts), the rest of the file is ignored. So a variable exported once in `~/.zshrc` can be changed for one project, and an empty value switches it off: `XX_CONFIG=` in the file means "not defined here", also when the shell exports it. Format: `NAME=value` lines, `export ` allowed, `#` comments, `"double"` and `'single'` quotes, nothing is expanded.
  - **A `.env` tracked by git is not read** (when it has a variable of `xx`), `xx` says `<path>/.env is tracked by git: it is NOT read (...). Use .git/.env`. A tracked file comes with `git clone` and `git pull`, and `XX_NODE_BINARY` is a program `xx` runs: a repository of somebody else must not be able to choose it. `.git/.env` never comes with a clone.
  - **When a file was imported the first line every command prints says so**: `/path/project/.git/.env found and imported: XX_CONFIG, XX_CONFIRM`. On stdout for `--list`, `--gen`, `--init`, `--esm`, `--update`. On stderr when a command is run (`xx build`, the menu) and for `--list --json`: stdout there is the output of your command or json. Not printed by `--version`. `--help` has it in its text (`Here: ...`) and one more line, `env file`, in the block of each variable the file defines; `shell` there is the value before the file.
  - Did not change: the variables, their defaults, their meaning. A machine without an env file behaves exactly as before, nothing more is printed.
- **`xx --env [export]`** (breaking): prints the variables of `xx` which are defined, as `xx` uses them after the env file was applied, made for `eval`. Before it printed the list which is now at the end of `xx --help`.

  ```
  $ xx --env
  # /path/project/.git/.env found and imported: XX_CONFIRM
  XX_NODE_BINARY='~/.nvm/versions/node/v24.22.1/bin/node'
  XX_BIN='~/.xx/xx-bin'
  XX_CONFIRM=false
  $ eval "$(xx --env export)"      # the same lines with "export " in front
  ```

  stdout has only these lines (values quoted for a shell when they need it, variables which only have their default are not printed), the line starting with `# ` is on stderr. Any other argument: `--env takes nothing or 'export'`, exit code 1. `xx --env something` used to run the command named `--env`, that is gone.

## v1.1.0

- **`xx --config <path>`** and **`XX_CONFIG`**: new. Use given config instead of searching for one (`.git/xx.*`, `./xx.*`, `~/xx.*` are skipped, no fallback). `<path>` is a file (any name, extension `.ts` `.js` `.mjs` `.cjs`) or a directory with `xx.*`. The command is still executed in the directory where `xx` was called, so one config with general purpose tools can be used from anywhere: `alias ai='xx --config "/path/to/ai/xx.ts"'`. `--config` has to be given before the name of the command and never reaches the command; it wins over `XX_CONFIG`.
- **`ctx.configDir`**: new, absolute path of the directory of the config (always, also without `--config`), to reach files living next to it: `/bin/bash "${ctx.configDir}/xx/tool.sh"`.
- **Menu**: shows the path of the config when it was given with `--config` / `XX_CONFIG`.
- **`xx --env`**: lists `XX_CONFIG`.
- **Templates**: `Ctx` type has `configDir`, new example command `ctx`.

## v0.6.0

- **`confirm` defaults to `false`** (breaking): a command is executed straight away unless it says `confirm: true`. Before, a command without `confirm` asked "Run command?". If you relied on that for commands which should not run by accident, add `confirm: true` to them. `confirm: false` in existing configs still works, it is just not needed anymore.
- **`xx --help`**: describes every field of a command: type, default and meaning.

## v0.2.0

- **`xx --update [tag|--check]`**: new. Replaces `xx.sh` and the binary with the latest (or given) release. Both files are downloaded, verified against `SHA256SUMS.txt` and tested together before anything is replaced; if the installed pair doesn't work afterwards the previous files are put back. `XX_RELEASES` (URL or local directory) replaces the place releases are taken from.
- **`XX_NODE_OPTIONS`**: empty value now means the same as not defined (`NODE_OPTIONS` of the shell is passed to node), before it cleared `NODE_OPTIONS`. To clear it use a single space: `XX_NODE_OPTIONS=" "`.
- **`xx --env`**: prints a table now: name, value, default and the final value `xx` really uses (after defaults and expanding `~/`).

## v1.0.0

### Rewrite in Rust

First release of `xx` as a Rust binary + `xx.sh` wrapper. It replaces the node + inquirer implementation from `stopsopa.github.io/pages/bash/xx`. Existing `xx.cjs` files work without changes, the installation is different (see `README.md`).

- **Menu**: drawn by the binary itself (no inquirer, no bundle). Selected row in reverse colors, block indicator, description under the list. New: type to filter rows by name or number.
- **Config**: `xx.ts`, `xx.js`, `xx.mjs`, `xx.cjs` are accepted, searched in this order in `.git/`, then in the current directory, then in home. `xx.ts` is executed by node directly (22.18+). `xx.js` can be ES module or CommonJS. The function may be async, gets context `(setup, { args, cwd, configPath })` as second argument, output printed by the config goes to stderr.
- **`XX_NODE_BINARY`** (required): path to node, checked on every run. `node` from `PATH` is not used.
- **`~/` in paths**: `XX_BIN`, `XX_NODE_BINARY`, `XX_INIT_CONFIG` (and paths inside of its json), `XX_TMP` can start with `~/`, also when written in quotes.
- **`XX_NODE_OPTIONS`**: replaces `NODE_OPTIONS` for node started by `xx`. Without it `NODE_OPTIONS` is passed untouched.
- **`XX_BIN`** (required): `xx.sh` verifies on every call that `XX_BIN` is one of the binaries it was built with: md5 of the binaries of the release is embedded in `xx.sh`.
- **Arguments**: `xx <name> [args]` as before, new `xx -- [args]` opens the menu and passes args to the picked command.
- **Stdin**: `echo data | xx <name>` reaches the final script (the menu talks to `/dev/tty`, config is loaded with stdin closed).
- **`source: true` and Ctrl+C**: Ctrl+C no longer closes the terminal when the sourced script uses `set -e`. `set -e` is neutralised in sourced scripts, Ctrl+C stops the script and returns 130. Works in bash 3.2, bash 5 and zsh.
- **`--init [ts|js|mjs|cjs]`**: default `ts`. Templates are always downloaded, from locations listed in `init.json` on GitHub Pages of the repository (`xx.js`, `xx.mjs`, `xx.cjs` are generated there from `xx.ts`); `XX_INIT_CONFIG` (URL or local path) replaces that list.
- **`--esm [path]`**: the `xx.ts` template written to given file or directory.
- **Generated script without `.git`**: `${XX_TMP}/xx-<uid>/<hash of pwd>.sh` instead of `~/xx_generated.sh` shared by all terminals (`XX_TMP` falls back to `TMPDIR`, then `/tmp`).
- **`XX_CONFIRM=false`**: new name of `XXCONFIRM=false`, the old name is not read anymore.
- **`--gen`**: fixed, it was treated as a command name before.
- **`xx <number>`**: number now means the number shown in the menu (after sorting by `order`), before it was position in the file.
- **`order`**: deterministic: stable sort, missing `order` counts as 0.
- **Git worktrees**: `.git` being a file is resolved to the real git directory.
- **`--lock` / `--unlock` / `--copy`**: removed.
- **`--list [--json]`**, **`--version`**, **`--env`**: new.
