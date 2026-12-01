Test 027 verifies arguments of nested menus: `--` separates the arguments of each nested `xx`, one segment per level (`xx a b -- c d -- e f -- g h`).

Four configs (`l1.cjs` ... `l4.cjs`) live in a directory with a space in its name. A command which is a submenu reports what it got and calls `xx` with the config of the next level, passing `"${XX_REST[@]}"` to it.

- The binary: without `--` the generated script is the script of the command, byte for byte. With `--` one line `XX_REST=(...)` is added at the top: split on the first `--` only, every word quoted, empty array when nothing follows. `--gen` shows it, `--list` ignores it.
- `ctx.args` are own arguments only, `ctx.rest` is always an array.
- The way described for AI agents (`FILE="$(xx ...)"; /bin/bash "${FILE}" <own args>`) through 4 levels.
- Through `xx.sh` in bash and zsh:
  - 4 levels and 3 levels: every level gets only its own segment as `${1}`, `${2}`... and the rest in `XX_REST`. Rest after the last level is not used.
  - Spaces, quotes, `$`, `*`, leading dash, new line and empty argument survive all levels. Numbers instead of names.
  - Empty segment opens the menu on level 1, 2 or 3; `xx a b --` is the same as `xx a b`.
  - Exit code of the leaf and "function not defined" of a nested level travel back, stdin reaches the leaf.
  - `set -u` in `/bin/bash` 3.2 with the safe form `${XX_REST[@]+"${XX_REST[@]}"}`: no `--`, empty rest, not empty rest.
  - A leaf uses the rest itself (literal `--` for a tool).
  - `source: true` on three levels: a sourced submenu still has its own `XX_REST` after nested `xx` ended, `XX_REST` of the user's shell is not changed and nothing is left behind, a sourced command called without `--` sees an empty `XX_REST`.
