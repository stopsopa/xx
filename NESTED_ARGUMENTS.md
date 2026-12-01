# Task: arguments for nested `xx` separated with `--`

Prompt for an AI agent working in this repository (xx). Read `README.md`, `DEV.md` and `xx/SKILL.md` first,
then the sources. This document was written from `README.md` only, without reading the sources - verify every
statement about current behaviour before relying on it.

## Background: nested menus

`xx` has no "submenu" feature. A tree of menus is built from ordinary commands: a command (a "branch") whose
script calls `xx` again with another config. Real example:

```sh
alias ai='NODE_OPTIONS= xx --config "/abs/pages/ai/xx.ts"'
```

```ts
// /abs/pages/ai/xx.ts - root menu, command "skills" is a branch
[`skills`]: {
  command: `
set -e
shopt -s expand_aliases && source ~/.bashrc
xx --config "${dir}/xx/skills/xx.ts" "\${@}"
`,
},

// /abs/pages/ai/xx/skills/xx.ts - second level: commands "help", "search", ...
```

Depth is not limited, every level is a complete standalone config.

## Problem

There is no clean way to say on the command line which argument belongs to which level.
Today there are only two forms:

- `xx <name> [args]` - everything after the name goes to the script as `${1}`, `${2}`...
- `xx -- [args]` - open the menu, pass `args` to the picked command

So a path through the tree works only by accident of every branch forwarding `"${@}"`: `ai skills help`.
It breaks as soon as levels have to be told apart:

```sh
ai skills -- help          # wanted: level 1 picks "skills", level 2 picks "help"
                           # now: level 2 gets "-- help" = open menu, pass "help" to the picked command
ai tool a b -- sub c       # impossible: "a b" for the command of level 1, "sub c" for level 2
ai -- help                 # impossible: menu on level 1, "help" picked on level 2
```

## Goal

`--` separates the arguments of each nested `xx`. One segment per level:

```
xx [options] [name [args]]  --  [name [args]]  --  [name [args]]  ...
└──────── level 1 ────────┘     └── level 2 ──┘     └── level 3 ──┘
```

```sh
ai skills -- help                  # level 1: "skills", level 2: "help"
ai skills -- search tabs           # level 2: command "search" with argument "tabs"
ai a x y -- b z -- c               # "a" gets x y, "b" gets z, "c" gets nothing
ai -- help                         # level 1: menu (empty segment), level 2: "help"
ai skills --                       # the same as "ai skills": level 2 shows its menu
```

## Proposed design

Treat it as a starting point. If the sources show a better way, propose it BEFORE implementing.

1. **Split**: after options of `xx` (`--config`, ...) the arguments are split on the FIRST `--`:
   - `own` - before it: `[name [args]]` of this level, handled exactly like today
   - `rest` - after it: untouched (later `--` stay inside), belongs to deeper levels
2. **Empty `own`** = show the menu of this level, `rest` is kept for the level below.
3. **The script of the command gets only its own args** as `${1}`, `${2}`... (`"${@}"`).
4. **`rest` reaches the script as bash array `XX_REST`**, defined by `xx` at the top of the generated script
   (properly quoted - spaces, quotes, newlines, globs, leading dashes must survive). An env var can't carry
   an array, that is why it is defined in the generated script. Has to work for `source: true` too
   (bash and zsh) and must not leak to / stay in the user's shell after a sourced command ends.
5. **`ctx.rest: string[]`** next to `ctx.args` (which becomes own args only), for configs which build the script
   from arguments.
6. **A branch forwards `rest`**:

   ```sh
   xx --config "${dir}/xx/skills/xx.ts" "\${XX_REST[@]}"
   ```

   The nested `xx` repeats the same split, so any depth works with no extra code.
   `/bin/bash` on macOS is 3.2: `"${XX_REST[@]}"` of an empty array fails under `set -u` there.
   Document the safe form (`${XX_REST[@]+"${XX_REST[@]}"}`) or guarantee it another way.

7. **A leaf** simply ignores `XX_REST`. Decide whether unused `rest` on the last level deserves a warning
   (`xx` can't know which command is a branch - probably no warning).

## Decisions to make (ask the author, don't guess)

- **Breaking change of `xx -- [args]`** ("menu, then args to the picked command"). With the new rule the same
  input means "menu here, `args` for the level below". Options: drop the old meaning (bump version, changelog),
  or give it another spelling. The author prefers the `--` per level pattern, so the old meaning loses.
- **Literal `--` for a command** (`xx build -- --watch` to pass `--` to a tool): no longer possible as is.
  Is an escape needed, and which one?
- **Transition for existing branches** which forward `"${@}"`: `ai skills help` works today. Keep it working
  (branch forwards both: `"${@}"` then `XX_REST`) or make `--` the only way? Recommendation: document
  `XX_REST` only as the pattern, mention forwarding both as backward compatible variant.
- Names of `XX_REST` / `ctx.rest`.

## Must keep working

- `xx`, `xx <name|number> [args]` without any `--`: identical to today
- `--config` rules: recognised only before the name, never inherited by a nested `xx`, never passed to the command
- stdin passed to the script on every level, exit code of the leaf travelling back through all levels
- `--gen`, `--list`, `--json`: define and implement what they do when a `--` segment follows
  (`--gen` should show the script including the `XX_REST` definition)
- `confirm: true`, `XX_CONFIRM`, `source: true` (Ctrl+C, neutralised `set -e`)

## Deliverables

1. Implementation in the binary and in `xx.sh` (both, they are released as a pair).
2. Tests: split on first `--`, empty segment, 3 levels deep, own args + rest together, arguments with spaces /
   quotes / `$` / `*` / leading dash, empty rest under `set -u` in bash 3.2, `source: true` in bash and zsh,
   exit code and stdin through nested levels, `--gen` output.
3. Docs: `README.md` ("Usage", "Arguments and stdin", `--config` section - add a "Nested menus" section with the
   branch pattern), `xx/SKILL.md`, `--help` output, type `Ctx` in all templates (`rest`), comment at the top of
   the templates.
4. Changelog entry naming the breaking change.

## How to work

1. Read the sources, confirm or correct "Problem" and "Proposed design".
2. Report: what agrees, what doesn't, answers needed for "Decisions to make". Wait for the answers.
3. Implement with tests, then docs.
