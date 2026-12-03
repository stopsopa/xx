Test 024 verifies the list of env vars at the end of `xx --help` (one block for each variable: name, description, `default`, `shell`, `used by xx`, not a table) and `xx --env` without an env file (the env file is tested in test028 and test029).

- `--help`, everything defined: `~/` expanded in `used by xx`, node version shown, not empty `XX_NODE_OPTIONS` replaces `NODE_OPTIONS`. The whole block of one variable is compared, with the empty line after it.
- `--help`, only required ones defined: `shell` is `><` (also for a variable defined as empty), defaults in `used by xx`.
- `--env`: only the variables which are defined, `NAME=value`, values as they are in the shell and quoted when they need it (a space, `~`, a single quote). stdout has nothing else, stderr has the line starting with `# `.
- `--env export`: `eval` of it gives the values back, exported.
- `--env` with anything else: error, exit code 1.
- `--env` with wrong `XX_BIN`: nothing on stdout (so `eval` gets nothing), `xx.sh` prints its error and the raw values on stderr, exit code 1.
- `--help` works without node and with a wrong one (exit code 0, said in the list).
- No line of `--help` is longer than 100 characters when no variable of `xx` is defined, lines of the list not longer than 88.
- Nothing of a table is left. `--help | head -n 1` ends quietly.
