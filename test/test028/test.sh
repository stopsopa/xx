DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# The env file, part 1: <repository>/.git/.env
#
# The shell exports XX_CONFIG (the role of ~/.zshrc: one config for every project),
# .git/.env of one repository defines another one. Which config is in use is visible
# in every command: config of the shell has the command "from-shell", the other "from-file".

CFG="${WORK}/cfg dir"
mkdir -p "${CFG}"
echo 'module.exports = () => ({ "from-shell": { command: `echo "shell config executed"` } });' > "${CFG}/shell.cjs"
cat <<'EEE' > "${CFG}/file.cjs"
module.exports = () => ({
  "from-file": { command: `echo "file config executed"` },
  nested: { command: `"\${XX_BIN}" --env 2>&1` },
});
EEE

REPO="${WORK}/project"
git init -q "${REPO}" || fail "git init"
mkdir -p "${REPO}/sub/deep"
ENVFILE="${REPO}/.git/.env"

export XX_CONFIG="${CFG}/shell.cjs"

# value as xx --env prints it
quote() {
  if [[ "${1}" =~ ^[A-Za-z0-9_./:@%+=,-]+$ ]]; then
    printf '%s' "${1}"
  else
    printf "'%s'" "${1//\'/\'\\\'\'}"
  fi
}

# block of XX_CONFIG in --help (stdin): only its lines with values
help_block() {
  sed -n '/^XX_CONFIG:/,/^$/p' | grep '^    '
}

IMPORTED="${ENVFILE} found and imported: XX_CONFIG"

# ---- no env file yet: no line about it, the value of the shell is used
COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "no env file: --list"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" from-shell"'
  EXPECTED_STDOUT="shell config executed"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: no env file, command"
done

COMMAND='"${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# no env file (.git/.env, .env): only what the shell defines"
EXPECTED_CODE="0"
test "no env file: --env, stderr"

# ---- .git/.env defines the variable: said in the first line, the value of the file is used
echo "XX_CONFIG=${CFG}/file.cjs" > "${ENVFILE}"

LIST="${IMPORTED}
  1 - from-file
  2 - nested"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list, stdout and stderr"

# the same from a subdirectory of the repository
COMMAND='cd sub/deep && "${BIN}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list from a subdirectory"

for SHELL_BIN in /bin/bash zsh; do
  # running a command: stdout belongs to the command, the line is on stderr
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" from-file; echo \"code=\${?}\""'
  EXPECTED_STDOUT="file config executed
code=0"
  EXPECTED_STDERR="${IMPORTED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command, stdout and stderr"

  # 2>&1: the line is before the output of the command
  COMMAND='"${SHELL_BIN}" -c "cd sub/deep; source \"${XXSH}\" from-file" 2>&1'
  EXPECTED_STDOUT="${IMPORTED}
file config executed"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command from a subdirectory"

  # the config of the shell is not reachable anymore
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" from-shell; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="${IMPORTED}
xx error: function >from-shell< not defined in >${CFG}/file.cjs<"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command of the config of the shell, the error and exit code"
done

# ---- --env: stdout is only the list, stderr only the line with "# "
ENV_LINES="XX_NODE_BINARY=$(quote "${XX_NODE_BINARY}")
XX_BIN=$(quote "${XX_BIN}")
XX_TMP=$(quote "${XX_TMP}")
XX_CONFIG=$(quote "${CFG}/file.cjs")"

COMMAND='"${BIN}" --env'
EXPECTED_STDOUT="${ENV_LINES}"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "--env: stdout, stderr and exit code"

# not through the function quote of this test
COMMAND='"${BIN}" --env 2> /dev/null | contains "XX_CONFIG='\''"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--env: value with a space is quoted"

COMMAND='"${BIN}" --env export'
EXPECTED_STDOUT="$(echo "${ENV_LINES}" | sed 's/^/export /')"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "--env export: stdout and stderr"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --env"'
  EXPECTED_STDOUT="${ENV_LINES}"
  EXPECTED_STDERR="# ${IMPORTED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --env through xx.sh"

  # eval gives the value of the file back, exported
  COMMAND='"${SHELL_BIN}" -c "eval \"\$(source \"${XXSH}\" --env export 2> /dev/null)\"; /bin/bash -c '\''echo \"\${XX_CONFIG}\"'\''"'
  EXPECTED_STDOUT="${CFG}/file.cjs"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: eval of --env export"

  # a wrong argument
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --env nope; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="xx error: --env takes nothing or 'export'"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --env with a wrong argument, stdout, stderr and exit code"
done

# ---- --help: shell (before the file), env file, used by xx, and the line "Here: ..."
COMMAND='"${BIN}" --help > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: stderr"

COMMAND='"${BIN}" --help | head -n 1'
EXPECTED_STDOUT="xx dev"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: the first line is still the version"

COMMAND='"${BIN}" --help | contains "
Here: ${IMPORTED}
"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: Here"

COMMAND='"${BIN}" --help | help_block'
EXPECTED_STDOUT="    default     : ><
    shell       : >${CFG}/shell.cjs<
    env file    : >${CFG}/file.cjs<
    used by xx  : >${CFG}/file.cjs<"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: block of XX_CONFIG"

# a variable which the file doesn't define has no such line
COMMAND='"${BIN}" --help | grep -c "^    env file    : "'
EXPECTED_STDOUT="1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: env file line only where the file defines the variable"

# ---- other commands start with the line, --version doesn't
COMMAND='"${BIN}" --gen from-file 2>&1 | head -n 1'
EXPECTED_STDOUT="${IMPORTED}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen: the first line"

COMMAND='"${BIN}" --update --check 2> /dev/null | head -n 1'
EXPECTED_STDOUT="${IMPORTED}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--update: the first line"

COMMAND='"${BIN}" --list --json | head -c 2'
EXPECTED_STDOUT="[{"
EXPECTED_STDERR="${IMPORTED}"
EXPECTED_CODE="0"
test "--list --json: stdout is only json, the line is on stderr"

COMMAND='"${BIN}" --version'
EXPECTED_STDOUT="xx dev"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--version is one line"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --version"'
  EXPECTED_STDOUT="xx.sh dev
xx dev"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --version through xx.sh"
done

# ---- xx started by other programs works with the value of the file too
# a command of xx
for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" nested"'
  EXPECTED_STDOUT="# ${IMPORTED}
${ENV_LINES}"
  EXPECTED_STDERR="${IMPORTED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: xx called from a command of xx"
done

# a git hook
cat <<EEE > "${REPO}/.git/hooks/pre-commit"
#!/bin/bash
"${BIN}" --list > "${WORK}/hook.out" 2>&1
EEE
chmod a+x "${REPO}/.git/hooks/pre-commit"
git -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m "test" > /dev/null 2>&1 || fail "git commit"

COMMAND='cat "${WORK}/hook.out"'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx called from a git hook"

# ---- .git/.env and .env both exist: only .git/.env counts
cat <<EEE > "${REPO}/.env"
XX_CONFIRM=false
XX_INIT_CONFIG=/from/dot/env
XX_CONFIG=${CFG}/shell.cjs
EEE

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "both files: --list"

COMMAND='"${BIN}" --env'
EXPECTED_STDOUT="${ENV_LINES}"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "both files: --env has nothing of .env, stdout and stderr"

# also when .git/.env has nothing for xx: it is the file which exists first
echo "SOMETHING=else" > "${ENVFILE}"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "both files, nothing of xx in .git/.env: --list"

COMMAND='"${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# ${ENVFILE} found, nothing in it is a variable of xx"
EXPECTED_CODE="0"
test "both files, nothing of xx in .git/.env: --env"

rm "${REPO}/.env"

# ---- an empty value in the file switches the variable of the shell off
echo 'module.exports = () => ({ "from-local": { command: `echo "local config executed"` } });' > "${REPO}/xx.cjs"
echo "XX_CONFIG=" > "${ENVFILE}"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${IMPORTED}
  1 - from-local"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "empty value: the config is searched again"

COMMAND='"${BIN}" --env | lacks "XX_CONFIG"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "empty value: --env doesn't list it, stderr"

COMMAND='"${BIN}" --help | help_block'
EXPECTED_STDOUT="    default     : ><
    shell       : >${CFG}/shell.cjs<
    env file    : ><
    used by xx  : >< (not used, the config is searched: .git/xx.* ./xx.* ~/xx.*)"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "empty value: --help"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" from-local"'
  EXPECTED_STDOUT="local config executed"
  EXPECTED_STDERR="${IMPORTED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: empty value, command"
done

# ---- XX_BIN can't come from the env file (xx.sh needs it before the binary starts)
echo "XX_BIN=/nowhere/xx" > "${ENVFILE}"

COMMAND='"${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# ${ENVFILE} found, nothing in it is a variable of xx"
EXPECTED_CODE="0"
test "XX_BIN in the file: not taken"

COMMAND='"${BIN}" --env 2> /dev/null | contains "XX_BIN=$(quote "${XX_BIN}")"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_BIN in the file: the one of the shell stays"
