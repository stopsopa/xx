# xx

**One menu for all the shell commands of your project.**

Every project collects commands nobody remembers: start the containers with the right env file, run the migration, activate the virtualenv, tail that one log. `xx` keeps them in one file next to the project and puts them one keystroke away:

```
$ xx
? Select command to run
❯ █   1 - help
  ▏   2 - docker up
  ▏   3 - db migrate
  █   4 - activate

Status of all things
↑↓ navigate • ⏎ select • type to filter
```

Type `xx`, pick a command with the arrows (or type to filter), press Enter, it runs. Or skip the menu: `xx "docker up"`.

The menu comes from a small config file in your project, `xx.ts`:

```ts
export default () => ({
  "docker up": {
    command: `docker compose --env-file "${process.env.ENVFILE || ".env"}" up -d`,
    description: `start all containers`,
  },
  activate: {
    command: `source venv/bin/activate`,
    source: true, // runs in your current shell, so the virtualenv stays active
  },
});
```

## Why xx

- **The config is real code.** TypeScript or JavaScript, executed by node: build the scripts from env vars, shared snippets, loops, imports. No YAML, no template language.
- **Commands can change your current shell.** With `source: true` a command is sourced instead of executed, so `cd`, `export` or `source venv/bin/activate` still apply after it ends. Ctrl+C in such a command does not close your terminal.
- **Behaves like a normal command.** Arguments and stdin reach the script (`xx build --fast`, `cat dump.sql | xx "db import"`), its exit code comes back.
- **Asks before running** when the command says `confirm: true`: for the ones you don't want to fire by accident.
- **Private or shared, your choice.** Put the config in `.git/xx.ts` to keep it only for yourself, or in `./xx.ts` to commit it for the team.
- **Fast and dependency free.** A small Rust binary draws the menu. Nothing to `npm install`, no bundle.

## Requirements

- macOS (Apple silicon) or Linux (x64, arm64)
- bash or zsh
- node (22.18+ if the config is `xx.ts`; older versions work with `xx.js`, `xx.mjs`, `xx.cjs`)

## How it works

`xx` is two files, always from the same release:

- `xx-bin`, a Rust binary: finds the config, asks node to load it, shows the menu and writes the script of the picked command to a file.
- `xx.sh`, a shell wrapper sourced through an alias: executes that file. This split is what makes `source: true` possible, only the shell itself can source a script into itself. The wrapper works only with the binaries of its own release.

## Contents

- [Installation](#installation)
- [Update](#update)
- [Docker](#docker): the pair in an image, with pinned checksums
- [Usage](#usage)
- [Config](#config): where it is searched, file formats, all options
- [Environment variables](#environment-variables)
- [Arguments and stdin](#arguments-and-stdin)
- [`source: true`](#source-true)
- [Exit codes](#exit-codes)
- [Skill for AI agents](#skill-for-ai-agents)
- [Development](#development)

## Installation

### 1. Download and verify

Go to [GitHub Releases](https://github.com/stopsopa/xx/releases), open the release you want (the latest one normally) and run the block for your platform. It creates a new temporary directory, `cd`s into it, downloads two files there and verifies checksums of both:

- `xx-bin` - the binary for your platform
- `xx.sh` - the wrapper

Both lines of the verification have to end with `OK`. Then come back here, **in the same terminal** (you are in the directory with the two files).

### 2. Install

In the directory with the two downloaded files:

```sh
mkdir -p ~/.xx
mv xx-bin xx.sh ~/.xx/
chmod 755 ~/.xx/xx-bin
chmod 644 ~/.xx/xx.sh
```

Add four lines to the startup file of your shell. Run **one** of the two blocks: the first is for zsh (`~/.zshrc`), the second for bash (`~/.bashrc`) (it resolves the path of `node` you are using right now and writes it as a fixed path). It is safe to run it again: when the lines are already there (the comment `# xx - https://github.com/stopsopa/xx` is what is looked for), nothing is added:

```sh
if grep -qF '# xx - https://github.com/stopsopa/xx' ~/.zshrc 2> /dev/null; then
  echo "already in ~/.zshrc, nothing added"
else
  cat <<EEE >> ~/.zshrc

# xx - https://github.com/stopsopa/xx
export XX_BIN="~/.xx/xx-bin"
export XX_NODE_BINARY="$(node -e 'const p = process.execPath, h = require("os").homedir(); console.log(p.startsWith(h + "/") ? "~" + p.slice(h.length) : p)')"
export XX_NODE_OPTIONS=
alias xx='source ~/.xx/xx.sh'
EEE
  echo "added to ~/.zshrc"
fi
```

```sh
if grep -qF '# xx - https://github.com/stopsopa/xx' ~/.bashrc 2> /dev/null; then
  echo "already in ~/.bashrc, nothing added"
else
  cat <<EEE >> ~/.bashrc

# xx - https://github.com/stopsopa/xx
export XX_BIN="~/.xx/xx-bin"
export XX_NODE_BINARY="$(node -e 'const p = process.execPath, h = require("os").homedir(); console.log(p.startsWith(h + "/") ? "~" + p.slice(h.length) : p)')"
export XX_NODE_OPTIONS=
alias xx='source ~/.xx/xx.sh'
EEE
  echo "added to ~/.bashrc"
fi
```

What lands in the file (node installed with asdf as an example):

```sh
# xx - https://github.com/stopsopa/xx
export XX_BIN="~/.xx/xx-bin"
export XX_NODE_BINARY="~/.asdf/installs/nodejs/24.12.0/bin/node"
export XX_NODE_OPTIONS=
alias xx='source ~/.xx/xx.sh'
```

`XX_NODE_OPTIONS=` left empty changes nothing, it is there to be filled when you need it: it replaces `NODE_OPTIONS` of your shell (a debugger, memory flags...) for node started by `xx`, see [Environment variables](#xx_node_options).

`~/` at the beginning of a path means your home directory. Inside of quotes the shell leaves `~` as it is, `xx.sh` and the binary expand it themselves, in every path they read from env vars.

Open a **new terminal** and check that it works, without any path:

```sh
xx --help
xx --version     # prints version of xx.sh and of the binary, they have to be the same
```

Create the first config in your project and open the menu:

```sh
cd /path/to/project
xx --init     # downloads template to .git/xx.ts (./xx.ts if the directory is not a git repository)
xx
```

The files can live anywhere, `~/.xx` is only a suggestion: `XX_BIN` points to the binary, the alias points to `xx.sh`.

To update: repeat steps 1 and the `cp` + `chmod` part of step 2 with a newer release. Always replace both files: `xx.sh` refuses to work with any binary other than the ones of its own release.

After changing version of node (asdf, nvm...) update `XX_NODE_BINARY`, `xx` tells you when the path stops working.

## Update

```sh
xx --update --check    # only says which version is installed and which is the latest
xx --update            # update to the latest release
xx --update v0.1.0     # install given release, also an older one
```

`xx.sh` and the binary work only as a pair (see [`XX_BIN`](#xx_bin)), so both are always replaced together, in the places they are installed now: the binary where `XX_BIN` points to, `xx.sh` where your alias sources it from. Nothing else changes, your shell rc file is not touched and the terminal doesn't have to be restarted: the alias sources `xx.sh` again on every call.

What happens after you confirm (`XX_CONFIRM=false` skips the question):

1. `SHA256SUMS.txt`, `xx.sh` and the binary for your platform are downloaded next to the installed files, under temporary names. The platform doesn't have to be detected: the binary which is running knows what it was built for.
2. Checksums of both files are verified.
3. The new pair is tested: the new `xx.sh` is sourced in a real shell (`/bin/bash`, and zsh if that is your shell) with the new binary and asked for `--version`. That proves the wrapper loads, accepts the binary and the binary runs on this machine, both reporting the expected version.
4. Only now the installed files are replaced (two atomic renames).
5. The same test once more with the installed files. If it fails, or the second file can't be replaced, both previous files are put back.

If anything goes wrong in steps 1 to 3 nothing installed was touched.

```
$ xx --update
installed: v0.1.0
latest: v0.2.0
files to replace:
  /home/me/.xx/xx.sh
  /home/me/.xx/xx-bin
? Update xx?     v0.1.0 -> v0.2.0   yes
  downloading https://github.com/stopsopa/xx/releases/download/v0.2.0/SHA256SUMS.txt
  downloading https://github.com/stopsopa/xx/releases/download/v0.2.0/xx-linux-x64
  checksum ok: xx-linux-x64
  downloading https://github.com/stopsopa/xx/releases/download/v0.2.0/xx.sh
  checksum ok: xx.sh
  test ok: downloaded xx.sh works with downloaded binary
  test ok: installed xx.sh works with installed binary
xx updated: v0.1.0 -> v0.2.0
```

Limits:

- An installation which is already broken (`xx.sh` refusing the binary) can't update itself, because `xx.sh` never runs a binary it doesn't recognise. Install both files again from the [release page](https://github.com/stopsopa/xx/releases).
- A local build (version `dev`) is not a release and refuses to update.
- Checksums come from the same place as the files: they protect against a broken download, not against a compromised release.

## Docker

The releases are bare files (not archives), so two lines of a Dockerfile download the pair (the binary and `xx.sh`), verify the checksums and set the permissions. The image has to have node (see [Requirements](#requirements)) and bash:

```dockerfile
# syntax=docker/dockerfile:1
FROM node:24.12.0-trixie-slim

ADD --checksum=sha256:b350fdd9b6c59cb8844ec6fad4ebd7b65a2c536c49d07f403fc5354c2c74dcd7 --chmod=755 \
    https://github.com/stopsopa/xx/releases/download/v1.4.0/xx-linux-x64 \
    /opt/xx/xx-bin
ADD --checksum=sha256:cb81c020afc72048dc0c2b5766363b2281debaa5fc80bfe43ff22dd9c1cbe171 --chmod=644 \
    https://github.com/stopsopa/xx/releases/download/v1.4.0/xx.sh \
    /opt/xx/xx.sh

# the same two variables the installation adds to ~/.bashrc
ENV XX_BIN="/opt/xx/xx-bin" \
    XX_NODE_BINARY="/usr/local/bin/node"

# "xx" in an interactive shell of the container (docker run -it ... bash)
RUN echo "alias xx='source /opt/xx/xx.sh'" >> /etc/bash.bashrc
```

- **The build fails when a checksum doesn't match.** The hashes are pinned in the Dockerfile on purpose, not downloaded next to the files: a `SHA256SUMS.txt` fetched from the same place as the files would prove nothing.
- The version is in both urls, each hash belongs to one file of that release: **change all four together**, and always both files, `xx.sh` refuses a binary of another release (see [`XX_BIN`](#xx_bin)). Everything is on the page of the release (https://github.com/stopsopa/xx/releases), in the table "SHA-256 Checksums" at its bottom. The example is `v1.4.0`, `xx-linux-x64`; for arm64 it is `xx-linux-arm64`, `104b5a46fe60e70eff6c38bd1d944d12499cad4b6592215f07d13b07a18d57d3`.
- **The image needs glibc 2.39 or newer**: Debian 13 (trixie), Ubuntu 24.04 and images built on them (`node:*-trixie`, `node:*-trixie-slim`). The binaries are not static. On Debian 12 (bookworm) and Ubuntu 22.04 the arm64 one doesn't start (`version 'GLIBC_2.39' not found`) and the x64 one prints a warning about it on every call. Alpine (musl) can't run them at all.
- `XX_NODE_BINARY` is where node is in the image: `/usr/local/bin/node` in the official `node` images, `command -v node` tells it in any other.
- `md5sum` has to be in the image, `xx.sh` checks the binary with it. Debian and Ubuntu have it (coreutils), also in the slim images.
- `--chmod=755` is needed: a file added from a url gets the permissions `600`.
- `ADD --checksum` needs BuildKit (the default builder of current docker) and the Dockerfile syntax 1.6+, the first line (`# syntax=docker/dockerfile:1`) asks for the current one.
- Don't use `xx --update` in an image: the next build would bring the pinned version back.

### Both architectures

One Dockerfile for amd64 and arm64 (`docker build --platform linux/amd64,linux/arm64 ...`, or just whatever the machine is): one stage per architecture, each with its own binary, and docker picks the stage by `TARGETARCH`. Only the picked one is built, so only one binary is downloaded. `xx.sh` is the same file for both.

```dockerfile
# syntax=docker/dockerfile:1

FROM scratch AS xx-amd64
ADD --checksum=sha256:b350fdd9b6c59cb8844ec6fad4ebd7b65a2c536c49d07f403fc5354c2c74dcd7 --chmod=755 \
    https://github.com/stopsopa/xx/releases/download/v1.4.0/xx-linux-x64 \
    /xx/xx-bin

FROM scratch AS xx-arm64
ADD --checksum=sha256:104b5a46fe60e70eff6c38bd1d944d12499cad4b6592215f07d13b07a18d57d3 --chmod=755 \
    https://github.com/stopsopa/xx/releases/download/v1.4.0/xx-linux-arm64 \
    /xx/xx-bin

# TARGETARCH is defined by docker for the platform the image is built for: amd64 | arm64
FROM xx-${TARGETARCH} AS xx
ADD --checksum=sha256:cb81c020afc72048dc0c2b5766363b2281debaa5fc80bfe43ff22dd9c1cbe171 --chmod=644 \
    https://github.com/stopsopa/xx/releases/download/v1.4.0/xx.sh \
    /xx/xx.sh

FROM node:24.12.0-trixie-slim

COPY --from=xx /xx /opt/xx

ENV XX_BIN="/opt/xx/xx-bin" \
    XX_NODE_BINARY="/usr/local/bin/node"

RUN echo "alias xx='source /opt/xx/xx.sh'" >> /etc/bash.bashrc
```

### Using it in a container

The config (`xx.ts`) is searched from the current directory, as everywhere: `COPY` or mount the project and set `WORKDIR`.

```dockerfile
WORKDIR /app
COPY xx.ts .

# in RUN, CMD, ENTRYPOINT there is no alias (the shell is not interactive): source xx.sh, in bash
RUN /bin/bash -c 'source /opt/xx/xx.sh build --fast'

CMD ["/bin/bash", "-c", "source /opt/xx/xx.sh start"]
```

```sh
# the menu, from the host: -i reads /etc/bash.bashrc (the alias), -t gives the terminal the menu needs
docker run --rm -it <image> /bin/bash -ic xx

# or a shell in the container, then xx as usual
docker run --rm -it <image> /bin/bash
```

- **The menu needs a terminal**: `docker run -it ...` (`docker compose run`, or `stdin_open: true` + `tty: true`). A command called by its name (`xx build`) doesn't.
- `/bin/sh` of Debian and Ubuntu is dash, which can't source `xx.sh`: that is why `/bin/bash -c '...'` is in every line above.
- A command with `confirm: true` asks a question, which fails without a terminal: `ENV XX_CONFIRM="false"` (or only for one call: `XX_CONFIRM=false`) skips it.
- There is usually no `.git` in an image, so the script of the picked command is written to `/tmp` (see [`XX_TMP`](#xx_tmp)): it has to be writable.

### Without BuildKit

The same with what every docker can do: download, verify, in one `RUN` (it needs `curl` and `sha256sum` in the image, the slim images of `node` have no `curl`; two spaces between the hash and the name of the file are required by `sha256sum -c`):

```dockerfile
RUN mkdir -p /opt/xx \
 && curl -fsSL -o /opt/xx/xx-bin https://github.com/stopsopa/xx/releases/download/v1.4.0/xx-linux-x64 \
 && curl -fsSL -o /opt/xx/xx.sh https://github.com/stopsopa/xx/releases/download/v1.4.0/xx.sh \
 && echo "b350fdd9b6c59cb8844ec6fad4ebd7b65a2c536c49d07f403fc5354c2c74dcd7  /opt/xx/xx-bin" | sha256sum -c - \
 && echo "cb81c020afc72048dc0c2b5766363b2281debaa5fc80bfe43ff22dd9c1cbe171  /opt/xx/xx.sh" | sha256sum -c - \
 && chmod 755 /opt/xx/xx-bin
```

## Usage

```sh
xx                          # open the menu
xx <name|number> [args]     # run command directly, number is the one shown in the menu
echo data | xx <name>       # stdin goes to the script of the command

xx a b -- c d -- e f        # nested menus: "--" separates arguments of each nested xx

xx --config <path> ...      # use this config instead of searching for one (before anything else)

xx --gen [name|number]      # write and print the script, don't run it
xx --list [--json]          # print commands
xx --init [ts|js|mjs|cjs]   # download template of the config, default ts
xx --esm [path]             # download template xx.ts to given file or directory
xx --update [tag|--check]   # replace xx.sh and the binary with the latest (or given) release
xx --env [export]           # variables of xx which are defined, NAME=value (see "The env file")
xx --help
xx --version
```

In the menu: `↑` `↓` move (wraps around), `Home` `End` `PgUp` `PgDn`, `Enter` runs, typing filters rows by name or number, `Backspace` edits the filter, `Esc` (or `Ctrl+C`) exits the menu and returns to the terminal.

## Config

### Where it is searched

First found wins, checked in this order:

| #   | Config                                                   | Generated script                                                              |
| --- | -------------------------------------------------------- | ----------------------------------------------------------------------------- |
| 1   | `.git/xx.ts`, `.git/xx.js`, `.git/xx.mjs`, `.git/xx.cjs` | `.git/xx_generated.sh`                                                        |
| 2   | `./xx.ts`, `./xx.js`, `./xx.mjs`, `./xx.cjs`             | `.git/xx_generated.sh`, without `.git`: `${XX_TMP}/xx-<uid>/<hash of pwd>.sh` |
| 3   | `~/xx.ts`, `~/xx.js`, `~/xx.mjs`, `~/xx.cjs`             | `${XX_TMP}/xx-<uid>/<hash of pwd>.sh`                                         |

Only the current directory is checked, parent directories are not.

### `--config`: one config used from any directory

`xx --config <path>` (or env var `XX_CONFIG`, the argument wins when both are given) says which config to use. The lookup above is then skipped completely: no merging, no fallback.

```sh
# config and scripts of general purpose tools, in one fixed directory:
#   /Users/me/project/pages/ai/xx.ts
#   /Users/me/project/pages/ai/xx/report.sh
#   /Users/me/project/pages/ai/xx/linkrepo.sh

alias ai='xx --config "/Users/me/project/pages/ai/xx.ts"'

cd /any/other/project
ai                    # menu from /Users/me/project/pages/ai/xx.ts
ai linkrepo restore   # command "linkrepo" with argument "restore"
ai --list             # works with --list, --gen and everything else
```

"Where the config is" and "where the command works" are two different places now: the command is executed (or sourced, with `source: true`) in the directory where you typed `ai`, exactly like any other `xx` command. The config reaches files living next to it through `ctx.configDir`:

```ts
export default (setup: Commands, ctx: Ctx): Commands => {
  return {
    [`linkrepo`]: {
      command: `
set -e
/bin/bash "${ctx.configDir}/xx/linkrepo.sh" "\${@}"
`,
      description: `link repositories in ./__linked`,
    },
    ...setup,
  };
};
```

- **`<path>`** is a file or a directory. A file can have any name, its extension (`.ts`, `.js`, `.mjs`, `.cjs`) decides how it is loaded. In a directory `xx.ts`, `xx.js`, `xx.mjs`, `xx.cjs` are searched (not in its `.git/`). A relative path is resolved against the current directory, `~/` at the beginning means home.
- **Errors**: a file which doesn't exist, a directory without a config, an unsupported extension: error with the absolute path, exit code 1. Never a silent fallback to `./xx.*`.
- **It is an option of `xx`, not of the command**: it is recognised only before the name of the command and it never reaches the command, neither `ctx.args` nor `${1}`, `${2}`... After the name everything belongs to the command, also a literal `--config`: `xx name --config abc` passes `--config abc` to the command. `--config=<path>` works too.
- **Generated script** goes to `${XX_TMP}/xx-<uid>/<hash of pwd and of the config>.sh`: never to `.git/` of the directory you are in, never next to the config. The same config used in two directories at the same moment, or two configs used in one directory, don't overwrite each other.
- **Menu** shows one gray line with the path of the config, so you know which menu you are looking at.
- **`xx` called from a command of `xx`**: `--config` is not inherited (the nested `xx` searches for a config the normal way), exported `XX_CONFIG` is inherited like any env var, and `--config` given to the nested call wins over it.
- **`--init` / `--esm`** can't be combined with `--config` (clear error). To create the template at a given path use `xx --esm <path>`. `XX_CONFIG` has no influence on them.

### Which extension, which module format

| File     | Format                                  | Depends on `package.json`? |
| -------- | --------------------------------------- | -------------------------- |
| `xx.ts`  | TypeScript, ES module: `export default` | like `xx.js`, see below    |
| `xx.js`  | ES module **or** CommonJS, your choice  | yes                        |
| `xx.mjs` | always ES module: `export default`      | no                         |
| `xx.cjs` | always CommonJS: `module.exports =`     | no                         |

Rules of node apply, `xx` adds nothing of its own. For `xx.js` and `xx.ts` node looks at `"type"` in the nearest `package.json` (for `.git/xx.js` that is `package.json` of the project):

| `"type"` in `package.json`              | `xx.js` / `xx.ts` has to be written as      |
| --------------------------------------- | ------------------------------------------- |
| no `package.json`, or no `"type"` in it | either one, node detects it from the syntax |
| `"module"`                              | ES module                                   |
| `"commonjs"`                            | CommonJS                                    |

So `xx.ts` with `export default` works everywhere except a project which says `"type": "commonjs"` explicitly. `xx.mjs` and `xx.cjs` are the way to force the format no matter what `package.json` says.

`xx.ts` is executed by node directly (node removes the types, nothing is compiled or type checked). It needs node 22.18 or newer, and only erasable syntax: no `enum`, no `namespace`, no parameter properties.

### Format

```ts
// xx.ts
type Command = {
  command: string;
  description?: string;
  confirm?: boolean;
  source?: boolean;
  order?: number;
};

type Ctx = { args: string[]; rest: string[]; cwd: string; configPath: string; configDir: string };

export default (setup: Record<string, Command>, ctx: Ctx): Record<string, Command> => {
  return {
    "docker up": {
      // required: shell script, written to xx_generated.sh and executed with /bin/bash
      command: `
set -e
docker compose --env-file "${process.env.ENVFILE || ".env"}" up -d
echo "first argument: \${1}"
`,
      // optional: shown under the menu for selected row. Default: name of the command
      description: `start containers of <% name %>`,
      // optional: default is false = run straight away. true = ask "Run command?" before running
      confirm: true,
      // optional: default is false. true = run in the current shell (source) instead of /bin/bash
      source: false,
      // optional: lower goes first. Missing means 0, so negative = top, positive = bottom
      order: 10,
    },
    activate: {
      command: `source venv/bin/activate`,
      source: true,
    },
    ...setup,
  };
};
```

The same in CommonJS (`xx.cjs`, or `xx.js`): `module.exports = (setup, ctx) => { ... }`.

- It is plain JavaScript executed by node, so the script can be built any way you like: `process.env`, imports, shared snippets, computed names. `${...}` is filled when the config is loaded, `\${...}` is left for bash.
- The function can be `async` (can return a Promise).
- `ctx` is `{ args, rest, cwd, configPath, configDir }`:
  - `args`: arguments given after the name of the command, up to the first `--`.
  - `rest`: everything after the first `--`, the same as `XX_REST` in the script (see [Nested menus](#nested-menus)). Always an array.
  - `cwd`: directory `xx` was called in. The script is executed there.
  - `configPath`: absolute path of the config in use.
  - `configDir`: absolute path of its directory, to reach files living next to the config (see [`--config`](#--config-one-config-used-from-any-directory)).
- `<% name %>` in `command` and `description` is replaced with the name of the command.
- Rows are numbered after sorting by `order`, `xx 3` runs the row shown as 3 in the menu.
- Anything the config prints (`console.log`) goes to stderr.

## Environment variables

In every variable holding a path, `~/` at the beginning means your home directory (the shell doesn't expand `~` inside of quotes, so `xx` does).

| Variable          | Required | Read by | What it expects                                          |
| ----------------- | -------- | ------- | -------------------------------------------------------- |
| `XX_BIN`          | yes      | `xx.sh` | Path to the xx binary.                                   |
| `XX_NODE_BINARY`  | yes      | binary  | Absolute path to the node binary.                        |
| `XX_NODE_OPTIONS` | no       | binary  | Value for `NODE_OPTIONS` of node started by `xx`.        |
| `XX_INIT_CONFIG`  | no       | binary  | URL or path of json listing where the templates are.     |
| `XX_CONFIRM`      | no       | binary  | `false` skips every "Run command?" question.             |
| `XX_TMP`          | no       | binary  | Directory for generated scripts when there is no `.git`. |
| `XX_RELEASES`     | no       | binary  | Where `--update` takes releases from.                    |
| `XX_CONFIG`       | no       | binary  | Config to use instead of searching for one.              |

The end of `xx --help` lists all of them, one block for each variable: what it is for, the default, what is defined in your shell and the value `xx` really works with right now (after applying defaults and expanding `~/`). Values are between `>` and `<`, so an empty one and spaces around a value are visible:

```
$ xx --help
...
XX_NODE_BINARY:
  REQUIRED. Absolute path to node binary, checked on every run (in all paths below
  "~/" at the beginning means home directory)
    default     : ><
    shell       : >~/.nvm/versions/node/v24.22.1/bin/node<
    used by xx  : >/home/me/.nvm/versions/node/v24.22.1/bin/node< (node v24.22.1)

XX_NODE_OPTIONS:
  when not empty, NODE_OPTIONS of node started by xx is set to this value (not defined
  or empty: NODE_OPTIONS is passed as it is, a single space " " gives node empty
  NODE_OPTIONS)
    default     : >${NODE_OPTIONS}<
    shell       : ><
    used by xx  : >--inspect< (taken from ${NODE_OPTIONS})

XX_CONFIRM:
  false: skip all "Run command?" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : ><
    used by xx  : >true< (ask when the command has confirm: true)

...
```

It is a list and not a table on purpose: a table is as wide as its longest value, so one url or path made every row wrap in the terminal. In a list a long value wraps alone.

A variable which is not defined and one defined as empty are the same thing for `xx` (the default is used), both are shown as `><` in `shell`. When `XX_NODE_BINARY` is wrong the list says so, the reason is printed by any command which needs node (`xx --list`).

### The env file

All of the variables above except `XX_BIN` can also be defined for one project, in an env file. **What the file defines wins over what the shell exports**: a variable exported once for every project in `~/.zshrc` can be changed, or switched off, in one repository.

```sh
# ~/.zshrc: one config with my tools, in every directory
export XX_CONFIG="~/tools/xx.ts"

# <repository>/.git/.env: this repository has its own menu, and never asks "Run command?"
XX_CONFIG=
XX_CONFIRM=false
```

**Where it is looked for**, at every start of `xx`. The first file which exists is the one, the other is not looked at (they are not merged):

1. `<repository>/.git/.env`
2. `<repository>/.env`

`<repository>` is the root of the git repository the current directory is in, also when `xx` is called in a subdirectory (the config `xx.*` is still searched only in the current directory, but `XX_CONFIG` from the env file works in the whole repository). Outside of a repository: only `./.env`. No file: `xx` works with what the shell defines, nothing is printed about it.

`.git/.env` is first because `.git` is never cloned and never pushed: that file is private to one clone by construction.

**What is taken from it:**

- only the variables of `xx` (the list of `xx --help`, without `XX_BIN`: `xx.sh` needs that one to find the binary, before the binary can read anything). Every other line is ignored without a word, so the `.env` of a project with its `DATABASE_URL` and `PORT` is fine
- an empty value wins too: `XX_CONFIG=` means "not defined here", also when the shell exports a value
- a variable the file doesn't mention keeps the value of the shell, or its default

**The format:**

```sh
# a comment
XX_TMP=/var/tmp/xx                  # a comment after a value without quotes
export XX_CONFIG="/Users/me/my tools/xx.ts"
XX_INIT_CONFIG='/path/with $dollar #and hash/init.json'
XX_CONFIRM=
```

- one `NAME=value` in each line, `export ` in front is allowed and ignored. Empty lines, lines starting with `#` and lines which are not `NAME=value` are skipped
- `"double quotes"`: the quotes are removed, `\"` and `\\` inside are a quote and a backslash. `'single quotes'`: the quotes are removed, nothing inside is special. Without quotes the value ends at ` #`, spaces around it are removed
- **nothing is expanded**: `${HOME}` and `$(command)` stay as they are written, `xx` reads the file, no shell does. `~/` at the beginning of a path works as in every variable of `xx`
- a name which is in the file twice: the last one counts

**`xx` says which file it imported**, it never changes its configuration silently. The line is the first one printed:

```
$ xx --list
/Users/me/project/.git/.env found and imported: XX_CONFIG, XX_CONFIRM
  1 - build
  2 - test
```

- `--list`, `--gen`, `--init`, `--esm`, `--update`: on stdout
- running a command (`xx build`, the menu) and `--list --json`: on **stderr**, because stdout there is not a message of `xx`: it is the output of your command (`xx report | jq`) or json
- `--version`: not printed, the output stays exactly as it was. `--help` says it in its text (`Here: ...`) and shows the value of the file in the list, in one more line between `shell` and `used by xx`:

  ```
  XX_CONFIRM:
    false: skip all "Run command?" questions (asked by commands with confirm: true)
      default     : >true<
      shell       : ><
      env file    : >false<
      used by xx  : >false< (never ask "Run command?")
  ```

  `shell` is what the shell had before the file was applied

- a file without any variable of `xx`: no line

**A `.env` tracked by git is not read.** When `<repository>/.env` is tracked and has a variable of `xx` in it, `xx` ignores the file and says so instead:

```
/Users/me/project/.env is tracked by git: it is NOT read (a file which comes with a clone must not configure xx). Use .git/.env
```

A tracked file arrives with `git clone` and `git pull`. `XX_NODE_BINARY` is a program `xx` runs, so a repository of somebody else could make `xx` run anything on your machine. `.git/.env` can't be delivered that way, it has no such rule.

### `xx --env`

Prints the variables of `xx` which are defined (not empty), with the values `xx` works with after the env file was applied, in the order of `xx --help`. Variables which only have their default are not printed.

```sh
xx --env               # NAME=value
xx --env export        # export NAME=value
eval "$(xx --env export)"
```

```
$ xx --env
# /Users/me/project/.git/.env found and imported: XX_CONFIRM
XX_NODE_BINARY='~/.nvm/versions/node/v24.22.1/bin/node'
XX_BIN='~/.xx/xx-bin'
XX_CONFIRM=false
```

- **stdout has nothing but these lines**, it is made for `eval`. Values are quoted for a shell when they need it, so `eval` gives back exactly the value (`~/` stays as you wrote it)
- **stderr has one line starting with `# `** which says where the values came from: the file which was imported, a file which was found with nothing for `xx` in it, a tracked `.env` which was refused, or `# no env file (.git/.env, .env): only what the shell defines`
- any other argument is an error: `--env takes nothing or 'export'`, exit code 1
- when `XX_BIN` is wrong nothing is printed on stdout: `xx.sh` says on stderr what is wrong and prints the raw values of the shell there

### `XX_BIN`

Path to the xx binary (`xx-bin` from the release), `~/` at the beginning means home directory. Required, nothing is searched or guessed. `xx.sh` checks it on every call and refuses to continue, explaining why, when:

- it is not defined, points to nothing, or the file is not executable,
- md5 of the file is not one of the hashes embedded in `xx.sh`. Every `xx.sh` is built together with its binaries and carries their md5, so it accepts only them: another program, a binary of another version, a modified or half downloaded file are all refused. To make the reason easier to see the error also shows version of `xx.sh` and what the file answers to `--version`.

In practice: always replace both files together.

### `XX_NODE_BINARY`

Absolute path to the node binary used to load the config. Required, `node` from `PATH` is **not** used as a fallback: with version managers (asdf, nvm, volta...) `node` in `PATH` is often a shim which depends on the current directory and is slow to start. A fixed path means the config is always loaded by the node you chose.

Checked on every run (except `--help` and `--version`): the file has to exist and `"${XX_NODE_BINARY}" --version` has to print `vX.Y.Z`. Otherwise `xx` stops immediately with a message saying what is wrong.

```sh
# path of node you are using right now
node -e 'console.log(process.execPath)'
```

`~/` at the beginning means home directory: `export XX_NODE_BINARY="~/.asdf/installs/nodejs/24.12.0/bin/node"`.

Any version of node which can run your config is fine; `xx.ts` needs 22.18+.

### `XX_NODE_OPTIONS`

`NODE_OPTIONS` is the native variable of node with extra command line options.

- **not defined or empty** (default): `xx` does nothing, node gets `NODE_OPTIONS` exactly as it is in your shell.
- **not empty**: node started by `xx` gets `NODE_OPTIONS` set to this value.
- **a single space** (`" "`): the way to give node empty `NODE_OPTIONS`, hiding the one from your shell.

It affects only node which loads the config, not the script of the command (the script sees `NODE_OPTIONS` of your shell).

```sh
# NODE_OPTIONS="--inspect" in the shell prints "Debugger listening..." on every xx. Switch it off only for xx:
export XX_NODE_OPTIONS=" "
```

### `XX_INIT_CONFIG`

Used by `xx --init` and `xx --esm`. URL (`http://`, `https://`) or path (also starting with `~/`) of a json file which says where the template of each kind is:

```json
{
  "ts": "https://example.com/templates/xx.ts",
  "js": "https://example.com/templates/xx.js",
  "mjs": "/absolute/path/to/xx.mjs",
  "cjs": "relative/to/this/json/xx.cjs"
}
```

- Each value is again a URL or a path of a local file (`file://` prefix is accepted). URL is downloaded with `curl` (`wget` when `curl` is not installed), local file is copied.
- Relative path inside of the json is relative to the json. Relative `XX_INIT_CONFIG` is relative to the current directory.
- Only the key of the requested kind has to be present.
- Default: `https://stopsopa.github.io/xx/init.json` (GitHub Pages of the repository). Templates are never embedded in the binary, what is published there is the source of truth, every `--init` gets the current version. Only `xx.ts` is written by hand, `xx.js`, `xx.mjs` and `xx.cjs` are generated from it when Pages are published.

### `XX_CONFIRM`

`XX_CONFIRM=false xx <name>` runs the command without the "Run command?" question, which is asked only by commands with `confirm: true` (the default of `confirm` is `false`). Any other value changes nothing. (The old implementation called it `XXCONFIRM`, that name is not read anymore.)

### `XX_TMP`

When there is no `.git` directory the script of the picked command is written to `${XX_TMP}/xx-<uid>/<hash of pwd>.sh`. `XX_TMP` has to be an existing directory (`~/` at the beginning means home directory). When it is not defined the standard `TMPDIR` of the system is used, and `/tmp` when that is not defined either, so normally there is nothing to set.

The directory `xx-<uid>` is created private for the user (`700`), `xx` refuses to use it if it belongs to somebody else or is writable by others. One file per directory, so `xx` running in two directories at once don't overwrite each other's script.

### `XX_RELEASES`

Used by `--update`: URL or local directory (`~/` at the beginning means home directory) with the same layout GitHub releases have. Default: `https://github.com/stopsopa/xx/releases`. Useful for a mirror and for tests.

- `<XX_RELEASES>/latest`: for a URL it has to redirect to `.../tag/<tag>`, in a directory it is a file containing the tag.
- `<XX_RELEASES>/download/<tag>/`: `xx.sh`, `SHA256SUMS.txt` and the binaries (`xx-darwin-arm64`, `xx-linux-x64`, `xx-linux-arm64`).

### `XX_CONFIG`

The same as [`--config <path>`](#--config-one-config-used-from-any-directory): file or directory with the config to use, instead of searching for one. `--config` wins when both are given, empty means not defined. Exported, it is seen also by `xx` called from a command of `xx`.

## Arguments and stdin

Everything after the name of the command, up to the first `--`, is passed to the script as `${1}`, `${2}`...:

```sh
xx "docker up" first "second with spaces"
```

What is after `--` is not lost, the script has it in the bash array `XX_REST` (see [Nested menus](#nested-menus)). To pass it to a tool together with a literal `--`:

```ts
build: { command: `npm run build -- "\${XX_REST[@]}"` },     // xx build -- --watch
```

Stdin of `xx` is stdin of the script. The menu and the "Run command?" question read keys from the terminal directly, so they work also when stdin is a pipe:

```sh
cat dump.sql | xx "db import"
xx "db import" < dump.sql
```

## Nested menus

`xx` has no "submenu" feature, it doesn't need one: a command whose script calls `xx` with another config is a submenu. Every level is a complete config which works also on its own, depth is not limited.

`--` in the command line separates the arguments of each nested `xx`, one segment per level:

```
xx [options] [name [args]]  --  [name [args]]  --  [name [args]]  ...
└──────── level 1 ────────┘     └── level 2 ──┘     └── level 3 ──┘
```

`xx` takes its own segment (up to the first `--`) and handles it as always: name of the command and arguments of its script. Everything after the first `--` (later `--` included) is put untouched into the bash array `XX_REST`, defined at the top of the generated script. A command which is a submenu passes it on, and the nested `xx` repeats the same split:

```ts
// /path/to/ai/xx.ts                         alias ai='xx --config "/path/to/ai/xx.ts"'
[`skills`]: {
  command: `
set -e
shopt -s expand_aliases && source ~/.bashrc
xx --config "${ctx.configDir}/xx/skills/xx.ts" "\${XX_REST[@]}"
`,
},
```

```sh
ai skills -- search tabs    # level 1: "skills", level 2: "search" with the argument "tabs"
ai a x y -- b z -- c        # "a" gets x y, "b" gets z, "c" gets nothing
ai -- search tabs           # nothing before "--": menu on level 1, then "search tabs" on level 2
ai skills -- -- c           # menu on level 2, "c" on level 3
ai skills --                # the same as "ai skills": level 2 shows its menu
```

- The script gets only its own arguments as `${1}`, `${2}`..., never the rest. `ctx.args` and `ctx.rest` are the same two lists for the config.
- Without `--` nothing changes: there is no `XX_REST` line and the script is exactly the script of the command. `xx --gen name args -- rest` shows the script with the line.
- `xx` doesn't know which command is a submenu. A command which doesn't use `XX_REST` simply ignores what was after `--`.
- `source: true` works the same (bash and zsh): `XX_REST` exists only while the command runs, it is not left in your shell and an `XX_REST` of your own is not changed.
- `/bin/bash` of macOS is 3.2, where `"${XX_REST[@]}"` of an empty array is an error under `set -u`. A script with `set -u` has to say `${XX_REST[@]+"${XX_REST[@]}"}`.
- `--config` is an option of one `xx`, it is never inherited by the nested one: every level names its own config.

## `source: true`

The script is sourced in your current shell, so `cd`, `export`, `source venv/bin/activate` stay after it ends.

- **Ctrl+C does not close the terminal.** It stops the script and returns to the prompt with code 130.
- **`set -e` is neutralised** in such scripts: in a sourced script it would close your terminal on first failing command. The script continues after a failed command, check results yourself where it matters (`command || return 1`).
- **Don't use `exit`**, it closes the terminal. Use `return`.
- In bash a pipe runs every part in a subshell, so `echo data | xx activate` can't change the current shell. Use redirection instead: `xx activate < file`.

## Exit codes

`xx` returns exit code of the executed script. Besides that: `130` cancelled, `10` "Run command?" answered with no, `1` error (config not found, broken config, unknown command, `XX_BIN` or `XX_NODE_BINARY` not passing the check).

## Skill for AI agents

The repository carries a skill ([xx/SKILL.md](xx/SKILL.md)) which teaches an AI agent what `xx.*` files are, how to list commands, how to see what a command really executes (`--gen`), how to run one without a terminal and how to write new ones.

```sh
npm install -g skills
npx skills add stopsopa/xx

# into the current project, for Claude Code
npx skills add stopsopa/xx --skill xx -a claude-code -y

# globally (available in every project)
npx skills add stopsopa/xx --skill xx -a claude-code -g -y

# only show what the repository offers, install nothing
npx skills add stopsopa/xx --list
```

## Development

See [DEV.md](DEV.md).
