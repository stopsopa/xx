Test 028 verifies the env file `<repository>/.git/.env`: what it defines wins over what the shell exports.

The shell exports `XX_CONFIG` (one config, command `from-shell`), `.git/.env` of the repository defines another one (command `from-file`), so every command shows which value is in use.

- No env file: no line about it, the config of the shell is used.
- `.git/.env` defines `XX_CONFIG`: `--list` starts with `<path>/.git/.env found and imported: XX_CONFIG` and lists the config of the file; the same from a subdirectory of the repository.
- Running a command through `xx.sh` (bash and zsh): stdout is only the output of the command, the line is on stderr.
- `--env`: stdout is exactly the `NAME=value` lines (the value with a space quoted), stderr exactly the `# ...` line; `--env export`, `eval` of it gives the value back; a wrong argument is an error with exit code 1.
- `--help`: `shell` (the value before the file), `env file`, `used by xx` for that variable, and the line `Here: ...`; its first line is still the version.
- `--gen` and `--update` start with the line, `--list --json` has it on stderr, `--version` is still one line.
- `xx` started by other programs (from a command of `xx`, from a git hook) works with the value of the file.
- `.git/.env` and `.env` both exist: only `.git/.env` counts, also when it has no variable of `xx`.
- An empty value (`XX_CONFIG=`) switches the variable of the shell off: the config is searched again.
- `XX_BIN` is not taken from the file.
