Test 024 verifies the list of env vars printed by `xx --env` and at the end of `xx --help`: one block for each variable (name, description, `default`, `shell`, `used by xx`), not a table.

- Everything defined: `~/` expanded in `used by xx`, node version shown, not empty `XX_NODE_OPTIONS` replaces `NODE_OPTIONS`. The whole block of one variable is compared, with the empty line after it.
- Only required ones defined: `shell` is `><` (also for a variable defined as empty), defaults in `used by xx`.
- Wrong `XX_NODE_BINARY`: the list is still printed, the reason under it, exit code 1.
- Wrong `XX_BIN`: no list (the binary prints it), `xx.sh` prints its error and the raw values, exit code 1.
- `--env` followed by anything else is a name of a command like any other.
- `--help` has the same list, with the variable defined and not; it works without node and with a wrong one (exit code 0, said in the list).
- No line of `--help` is longer than 100 characters when no variable of `xx` is defined, lines of the list not longer than 88.
- Nothing of a table is left in either output.
