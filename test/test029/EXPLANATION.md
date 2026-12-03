Test 029 verifies the env file `<repository>/.env` (used when there is no `.git/.env`).

Like in test028 the shell exports `XX_CONFIG` (command `from-shell`) and the env file defines another config (command `from-file`).

- `.env` of a project with the variables of `xx` among other things: imported, said in the first line (names in the order of the file), wins over the shell; the same from a subdirectory; running a command through `xx.sh` has the line on stderr.
- `--env` lists only variables of `xx`, nothing else of that file.
- The format: double quotes (`\"`, `\\`), single quotes, a comment after a value, `export`, a name twice, lines which are not `NAME=value`; nothing is expanded (`${HOME}`, `$(date)` stay as written). `eval` of `--env export` gives back exactly the values.
- `.env` with nothing of `xx` in it: no line at the commands, the shell is used, `--env` (stderr) and `--help` say the file was found.
- `.env` tracked by git: not read, the message is the first line, the value of the shell is used (also from a subdirectory, in `--env`, `--help` and when a command is run). Tracked without a variable of `xx`: nothing is said. The same lines in `.git/.env` are used. Removed from the index: read again.
- A directory which is not a repository: its `.env` is read; in its subdirectory nothing is looked for above.
