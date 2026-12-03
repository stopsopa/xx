DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# The env vars section of xx --help: list of records, one block for each variable:
#
#   NAME:
#     description
#       default     : >...<
#       shell       : >...<
#       used by xx  : >...< (note)
#
# and xx --env [export]: the variables which are defined, NAME=value, made for eval
# (the env file itself is tested in test028 and test029)

NODE_VERSION="$("${XX_NODE_BINARY}" --version)"
mkdir "${HOME}/.xx" || fail "mkdir ~/.xx"
cp "${BIN}" "${HOME}/.xx/xx-bin" || fail "cp xx-bin"
ln -s "${XX_NODE_BINARY}" "${HOME}/node" || fail "ln -s node"
UID_NOW="$(id -u)"

# block <name>: the three value lines of the block of given variable, from the help given on stdin
block() {
  awk -v name="${1}:" '$0 == name { on = 1; next } on && /^    / { print } on && /^$/ { exit }'
}

# --help through xx.sh in the shell SHELL_BIN, everything defined
help_defined() {
  XX_NODE_BINARY="~/node" XX_NODE_OPTIONS="--no-deprecation" NODE_OPTIONS="--no-warnings" XX_BIN="~/.xx/xx-bin" \
    XX_INIT_CONFIG="~/init.json" XX_CONFIRM="false" XX_TMP="~/my tmp" TMPDIR="/from/tmpdir" \
    "${SHELL_BIN}" -c "source \"${XXSH}\" --help; echo \"code=\${?}\""
}

# --help through xx.sh in the shell SHELL_BIN, only required ones defined: defaults are used.
# Empty variable = not defined: shell is ><
help_defaults() {
  XX_BIN="${BIN}" NODE_OPTIONS="--no-warnings" TMPDIR="/from/tmpdir" XX_NODE_OPTIONS="" \
    "${SHELL_BIN}" -c "unset XX_INIT_CONFIG XX_CONFIRM XX_TMP; set -u; source \"${XXSH}\" --help; echo \"code=\${?}\""
}

# --help called directly, when no variable of xx is defined
help_bare() {
  env -u XX_NODE_BINARY -u XX_BIN -u XX_TMP TMPDIR="/tmp" "${BIN}" --help
}

# only the list of the env vars of it
help_bare_list() {
  help_bare | sed -n '/^Environment variables/,/^  xx --env/p'
}

# --env through xx.sh in the shell SHELL_BIN, some of the variables defined
env_defined() {
  XX_NODE_BINARY="~/node" XX_NODE_OPTIONS=" " XX_BIN="~/.xx/xx-bin" XX_CONFIRM="false" XX_TMP="~/it's tmp" XX_CONFIG="" \
    "${SHELL_BIN}" -c "unset XX_INIT_CONFIG; source \"${XXSH}\" --env; echo \"code=\${?}\""
}

# what another process gets after eval of --env export in the shell SHELL_BIN
eval_of_env_export() {
  XX_NODE_BINARY="~/node" XX_BIN="~/.xx/xx-bin" XX_TMP="~/it's tmp" \
    "${SHELL_BIN}" -c "GOT=\"\$(source \"${XXSH}\" --env export 2> /dev/null)\"; unset XX_TMP XX_NODE_BINARY; eval \"\${GOT}\"; /bin/bash -c 'echo \">\${XX_TMP}< >\${XX_NODE_BINARY}<\"'"
}

for SHELL_BIN in /bin/bash zsh; do
  # everything defined (nothing of the help goes to stderr)
  COMMAND='help_defined | tail -n 1'
  EXPECTED_STDOUT="code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: exit code, everything defined"

  COMMAND='help_defined | block XX_NODE_BINARY'
  EXPECTED_STDOUT="    default     : ><
    shell       : >~/node<
    used by xx  : >${HOME}/node< (node ${NODE_VERSION})"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_NODE_BINARY"

  COMMAND='help_defined | block XX_NODE_OPTIONS'
  EXPECTED_STDOUT="    default     : >\${NODE_OPTIONS}<
    shell       : >--no-deprecation<
    used by xx  : >--no-deprecation< (\${NODE_OPTIONS} is ignored)"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_NODE_OPTIONS replaces NODE_OPTIONS"

  COMMAND='help_defined | block XX_BIN'
  EXPECTED_STDOUT="    default     : ><
    shell       : >~/.xx/xx-bin<
    used by xx  : >${HOME}/.xx/xx-bin<"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN"

  COMMAND='help_defined | block XX_INIT_CONFIG'
  EXPECTED_STDOUT="    default     : >https://stopsopa.github.io/xx/init.json<
    shell       : >~/init.json<
    used by xx  : >${HOME}/init.json<"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_INIT_CONFIG"

  COMMAND='help_defined | block XX_CONFIRM'
  EXPECTED_STDOUT="    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask \"Run command?\")"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_CONFIRM"

  COMMAND='help_defined | block XX_TMP'
  EXPECTED_STDOUT="    default     : >\${TMPDIR}, then /tmp<
    shell       : >~/my tmp<
    used by xx  : >${HOME}/my tmp< (scripts in >${HOME}/my tmp/xx-${UID_NOW}<)"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_TMP"

  # the whole block: name at column 0, description, three values, then an empty line
  COMMAND='help_defined | grep -A 5 "^XX_CONFIRM:"; echo "END"'
  EXPECTED_STDOUT="XX_CONFIRM:
  false: skip all \"Run command?\" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask \"Run command?\")

END"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: whole block of XX_CONFIRM"

  # only required ones defined: defaults are used. Empty variable = not defined: shell is ><
  COMMAND='help_defaults | tail -n 1'
  EXPECTED_STDOUT="code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: exit code, defaults"

  COMMAND='help_defaults | block XX_NODE_OPTIONS'
  EXPECTED_STDOUT="    default     : >\${NODE_OPTIONS}<
    shell       : ><
    used by xx  : >--no-warnings< (taken from \${NODE_OPTIONS})"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_NODE_OPTIONS empty means not defined"

  COMMAND='help_defaults | block XX_INIT_CONFIG'
  EXPECTED_STDOUT="    default     : >https://stopsopa.github.io/xx/init.json<
    shell       : ><
    used by xx  : >https://stopsopa.github.io/xx/init.json<"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_INIT_CONFIG default"

  COMMAND='help_defaults | block XX_CONFIRM'
  EXPECTED_STDOUT="    default     : >true<
    shell       : ><
    used by xx  : >true< (ask when the command has confirm: true)"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_CONFIRM default"

  COMMAND='help_defaults | block XX_TMP'
  EXPECTED_STDOUT="    default     : >\${TMPDIR}, then /tmp<
    shell       : ><
    used by xx  : >/from/tmpdir< (scripts in >/from/tmpdir/xx-${UID_NOW}<)"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_TMP default"

  COMMAND='help_defaults | block XX_CONFIG'
  EXPECTED_STDOUT="    default     : ><
    shell       : ><
    used by xx  : >< (not used, the config is searched: .git/xx.* ./xx.* ~/xx.*)"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_CONFIG default"

  # --env, the binary is wrong: nothing on stdout, error of xx.sh and raw values on stderr
  COMMAND='XX_BIN="~/nowhere/xx" XX_TMP="/some tmp" "${SHELL_BIN}" -c "unset XX_CONFIRM; set -u; source \"${XXSH}\" --env; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="
xx.sh error: XX_BIN=>${HOME}/nowhere/xx< - file doesn't exist

  download the xx binary from https://github.com/stopsopa/xx/releases (version dev)
  or fix the path in XX_BIN


values of env vars as this shell sees them (the env file is read by the binary, not here):
XX_NODE_BINARY >${XX_NODE_BINARY}<
XX_NODE_OPTIONS ><
XX_BIN >~/nowhere/xx<
XX_INIT_CONFIG ><
XX_CONFIRM ><
XX_TMP >/some tmp<
XX_RELEASES ><
XX_CONFIG ><"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: wrong XX_BIN: exit code, error about XX_BIN, raw values when the binary can't be used"

  COMMAND='XX_BIN="~/nowhere/xx" "${SHELL_BIN}" -c "source \"${XXSH}\" --env export" 2> /dev/null'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="1"
  test "${SHELL_BIN}: nothing for eval when the binary can't be used"

  # --env: only the variables which are defined, with the values as they are (nothing expanded),
  # quoted for a shell when they need it. stdout is only that, the rest is on stderr
  COMMAND='env_defined'
  EXPECTED_STDOUT="XX_NODE_BINARY='~/node'
XX_NODE_OPTIONS=' '
XX_BIN='~/.xx/xx-bin'
XX_CONFIRM=false
XX_TMP='~/it'\\''s tmp'
code=0"
  EXPECTED_STDERR="# no env file (.git/.env, .env): only what the shell defines"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --env, stdout and stderr"

  # --env export: eval of it gives the values back, exported
  COMMAND='eval_of_env_export'
  EXPECTED_STDOUT=">~/it's tmp< >~/node<"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: eval of --env export"

  # anything else after --env is an error
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --env arg; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="xx error: --env takes nothing or 'export'"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --env with a wrong argument"
done

# --help called directly
COMMAND='XX_CONFIRM="false" "${BIN}" --help | grep -A 4 "^XX_CONFIRM:"'
EXPECTED_STDOUT="XX_CONFIRM:
  false: skip all \"Run command?\" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask \"Run command?\")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: block of XX_CONFIRM, defined"

COMMAND='"${BIN}" --help | grep -A 4 "^XX_CONFIRM:"'
EXPECTED_STDOUT="XX_CONFIRM:
  false: skip all \"Run command?\" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : ><
    used by xx  : >true< (ask when the command has confirm: true)"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: block of XX_CONFIRM, not defined"

# --help works also without node, it only says so in the list
COMMAND='env -u XX_NODE_BINARY "${BIN}" --help > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help without XX_NODE_BINARY: exit code"

COMMAND='env -u XX_NODE_BINARY "${BIN}" --help | block XX_NODE_BINARY'
EXPECTED_STDOUT="    default     : ><
    shell       : ><
    used by xx  : >< (missing, it is required)"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help without XX_NODE_BINARY"

COMMAND='XX_NODE_BINARY="/nowhere/node" "${BIN}" --help | contains "used by xx  : >/nowhere/node< (not usable, to see why: xx --list)"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help with wrong XX_NODE_BINARY"

# No line of the help longer than 100 characters, when no variable of xx is defined
# (values come from the shell and may be long, they are never wrapped by xx)
COMMAND='help_bare | awk "length > 100" | wc -l | tr -d " "'
EXPECTED_STDOUT="0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: lines longer than 100 characters"

# descriptions of the list are wrapped by xx, at 88 characters
COMMAND='help_bare_list | awk "length > 88" | wc -l | tr -d " "'
EXPECTED_STDOUT="0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help: lines of the list longer than 88 characters"

# nothing of the table left
COMMAND='help_bare_list | lacks " | "'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "no columns separated with |"

COMMAND='help_bare_list | lacks "---|"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "no separator line of a table"

COMMAND='help_bare_list | lacks "final (used by xx right now)"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "no header of the table"

# a closed pipe ends the help quietly
COMMAND='"${BIN}" --help | head -n 1'
EXPECTED_STDOUT="xx dev"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help | head -n 1"
