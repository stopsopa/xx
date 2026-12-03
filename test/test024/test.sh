DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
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
mkdir "${HOME}/.xx"
cp "${BIN}" "${HOME}/.xx/xx-bin"
ln -s "${XX_NODE_BINARY}" "${HOME}/node"
UID_NOW="$(id -u)"

# block <output> <name>: the three value lines of the block of given variable
block() {
  echo "${1}" | awk -v name="${2}:" '$0 == name { on = 1; next } on && /^    / { print } on && /^$/ { exit }'
}

for SHELL_BIN in /bin/bash zsh; do
  # everything defined
  OUT="$(
    XX_NODE_BINARY="~/node" XX_NODE_OPTIONS="--no-deprecation" NODE_OPTIONS="--no-warnings" XX_BIN="~/.xx/xx-bin" \
      XX_INIT_CONFIG="~/init.json" XX_CONFIRM="false" XX_TMP="~/my tmp" TMPDIR="/from/tmpdir" \
      "${SHELL_BIN}" -c "source \"${XXSH}\" --help; echo \"code=\${?}\"" 2>&1
  )"
  assert_contains "${OUT}" "code=0" "${SHELL_BIN}: exit code, everything defined"
  assert_eq "$(block "${OUT}" XX_NODE_BINARY)" "    default     : ><
    shell       : >~/node<
    used by xx  : >${HOME}/node< (node ${NODE_VERSION})" "${SHELL_BIN}: XX_NODE_BINARY"
  assert_eq "$(block "${OUT}" XX_NODE_OPTIONS)" '    default     : >${NODE_OPTIONS}<
    shell       : >--no-deprecation<
    used by xx  : >--no-deprecation< (${NODE_OPTIONS} is ignored)' "${SHELL_BIN}: XX_NODE_OPTIONS replaces NODE_OPTIONS"
  assert_eq "$(block "${OUT}" XX_BIN)" "    default     : ><
    shell       : >~/.xx/xx-bin<
    used by xx  : >${HOME}/.xx/xx-bin<" "${SHELL_BIN}: XX_BIN"
  assert_eq "$(block "${OUT}" XX_INIT_CONFIG)" "    default     : >https://stopsopa.github.io/xx/init.json<
    shell       : >~/init.json<
    used by xx  : >${HOME}/init.json<" "${SHELL_BIN}: XX_INIT_CONFIG"
  assert_eq "$(block "${OUT}" XX_CONFIRM)" '    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask "Run command?")' "${SHELL_BIN}: XX_CONFIRM"
  assert_eq "$(block "${OUT}" XX_TMP)" "    default     : >\${TMPDIR}, then /tmp<
    shell       : >~/my tmp<
    used by xx  : >${HOME}/my tmp< (scripts in >${HOME}/my tmp/xx-${UID_NOW}<)" "${SHELL_BIN}: XX_TMP"

  # the whole block: name at column 0, description, three values, then an empty line
  assert_eq "$(echo "${OUT}" | grep -A 5 '^XX_CONFIRM:'; echo "END")" 'XX_CONFIRM:
  false: skip all "Run command?" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask "Run command?")

END' "${SHELL_BIN}: whole block of XX_CONFIRM"

  # only required ones defined: defaults are used. Empty variable = not defined: shell is ><
  OUT="$(
    XX_BIN="${BIN}" NODE_OPTIONS="--no-warnings" TMPDIR="/from/tmpdir" XX_NODE_OPTIONS="" \
      "${SHELL_BIN}" -c "unset XX_INIT_CONFIG XX_CONFIRM XX_TMP; set -u; source \"${XXSH}\" --help; echo \"code=\${?}\"" 2>&1
  )"
  assert_contains "${OUT}" "code=0" "${SHELL_BIN}: exit code, defaults"
  assert_eq "$(block "${OUT}" XX_NODE_OPTIONS)" '    default     : >${NODE_OPTIONS}<
    shell       : ><
    used by xx  : >--no-warnings< (taken from ${NODE_OPTIONS})' "${SHELL_BIN}: XX_NODE_OPTIONS empty means not defined"
  assert_eq "$(block "${OUT}" XX_INIT_CONFIG)" "    default     : >https://stopsopa.github.io/xx/init.json<
    shell       : ><
    used by xx  : >https://stopsopa.github.io/xx/init.json<" "${SHELL_BIN}: XX_INIT_CONFIG default"
  assert_eq "$(block "${OUT}" XX_CONFIRM)" '    default     : >true<
    shell       : ><
    used by xx  : >true< (ask when the command has confirm: true)' "${SHELL_BIN}: XX_CONFIRM default"
  assert_eq "$(block "${OUT}" XX_TMP)" "    default     : >\${TMPDIR}, then /tmp<
    shell       : ><
    used by xx  : >/from/tmpdir< (scripts in >/from/tmpdir/xx-${UID_NOW}<)" "${SHELL_BIN}: XX_TMP default"
  assert_eq "$(block "${OUT}" XX_CONFIG)" "    default     : ><
    shell       : ><
    used by xx  : >< (not used, the config is searched: .git/xx.* ./xx.* ~/xx.*)" "${SHELL_BIN}: XX_CONFIG default"

  # --env, the binary is wrong: nothing on stdout, error of xx.sh and raw values on stderr
  OUT="$(XX_BIN="~/nowhere/xx" XX_TMP="/some tmp" "${SHELL_BIN}" -c "unset XX_CONFIRM; set -u; source \"${XXSH}\" --env; echo \"code=\${?}\"" 2>&1)"
  assert_contains "${OUT}" "code=1" "${SHELL_BIN}: exit code, wrong XX_BIN"
  assert_contains "${OUT}" "xx.sh error: XX_BIN=" "${SHELL_BIN}: error about XX_BIN"
  assert_contains "${OUT}" "XX_BIN >~/nowhere/xx<
XX_INIT_CONFIG ><
XX_CONFIRM ><
XX_TMP >/some tmp<" "${SHELL_BIN}: raw values when the binary can't be used"

  OUT="$(XX_BIN="~/nowhere/xx" "${SHELL_BIN}" -c "source \"${XXSH}\" --env export" 2> /dev/null)"
  assert_eq "${OUT}" "" "${SHELL_BIN}: nothing for eval when the binary can't be used"

  # --env: only the variables which are defined, with the values as they are (nothing expanded),
  # quoted for a shell when they need it. stdout is only that, the rest is on stderr
  OUT="$(
    XX_NODE_BINARY="~/node" XX_NODE_OPTIONS=" " XX_BIN="~/.xx/xx-bin" XX_CONFIRM="false" XX_TMP="~/it's tmp" XX_CONFIG="" \
      "${SHELL_BIN}" -c "unset XX_INIT_CONFIG; source \"${XXSH}\" --env 2> \"${WORK}/stderr\"; echo \"code=\${?}\""
  )"
  assert_eq "${OUT}" "XX_NODE_BINARY='~/node'
XX_NODE_OPTIONS=' '
XX_BIN='~/.xx/xx-bin'
XX_CONFIRM=false
XX_TMP='~/it'\\''s tmp'
code=0" "${SHELL_BIN}: --env"
  assert_eq "$(cat "${WORK}/stderr")" "# no env file (.git/.env, .env): only what the shell defines" "${SHELL_BIN}: --env, stderr"

  # --env export: eval of it gives the values back, exported
  OUT="$(
    XX_NODE_BINARY="~/node" XX_BIN="~/.xx/xx-bin" XX_TMP="~/it's tmp" \
      "${SHELL_BIN}" -c "GOT=\"\$(source \"${XXSH}\" --env export 2> /dev/null)\"; unset XX_TMP XX_NODE_BINARY; eval \"\${GOT}\"; /bin/bash -c 'echo \">\${XX_TMP}< >\${XX_NODE_BINARY}<\"'"
  )"
  assert_eq "${OUT}" ">~/it's tmp< >~/node<" "${SHELL_BIN}: eval of --env export"

  # anything else after --env is an error
  OUT="$("${SHELL_BIN}" -c "source \"${XXSH}\" --env arg 2>&1; echo \"code=\${?}\"")"
  assert_eq "${OUT}" "$(printf "xx error: --env takes nothing or 'export'\ncode=1")" "${SHELL_BIN}: --env with a wrong argument"
done

# --help called directly
HELP="$(XX_CONFIRM="false" "${BIN}" --help)"
assert_eq "$(echo "${HELP}" | grep -A 4 '^XX_CONFIRM:')" 'XX_CONFIRM:
  false: skip all "Run command?" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : >false<
    used by xx  : >false< (never ask "Run command?")' "--help: block of XX_CONFIRM, defined"
assert_eq "$("${BIN}" --help | grep -A 4 '^XX_CONFIRM:')" 'XX_CONFIRM:
  false: skip all "Run command?" questions (asked by commands with confirm: true)
    default     : >true<
    shell       : ><
    used by xx  : >true< (ask when the command has confirm: true)' "--help: block of XX_CONFIRM, not defined"

# --help works also without node, it only says so in the list
HELP="$(env -u XX_NODE_BINARY "${BIN}" --help)"
assert_eq "${?}" "0" "--help without XX_NODE_BINARY: exit code"
assert_eq "$(block "${HELP}" XX_NODE_BINARY)" "    default     : ><
    shell       : ><
    used by xx  : >< (missing, it is required)" "--help without XX_NODE_BINARY"
HELP="$(XX_NODE_BINARY="/nowhere/node" "${BIN}" --help)"
assert_contains "${HELP}" "used by xx  : >/nowhere/node< (not usable, to see why: xx --list)" "--help with wrong XX_NODE_BINARY"

# No line of the help longer than 100 characters, when no variable of xx is defined
# (values come from the shell and may be long, they are never wrapped by xx)
HELP="$(env -u XX_NODE_BINARY -u XX_BIN -u XX_TMP TMPDIR="/tmp" "${BIN}" --help)"
assert_eq "$(echo "${HELP}" | awk 'length > 100' | wc -l | tr -d ' ')" "0" "--help: lines longer than 100 characters"
# descriptions of the list are wrapped by xx, at 88 characters
LIST="$(echo "${HELP}" | sed -n '/^Environment variables/,/^  xx --env/p')"
assert_eq "$(echo "${LIST}" | awk 'length > 88' | wc -l | tr -d ' ')" "0" "--help: lines of the list longer than 88 characters"

# nothing of the table left
assert_not_contains "${LIST}" " | " "no columns separated with |"
assert_not_contains "${LIST}" "---|" "no separator line of a table"
assert_not_contains "${LIST}" "final (used by xx right now)" "no header of the table"

# a closed pipe ends the help quietly
OUT="$("${BIN}" --help 2>&1 | head -n 1)"
assert_eq "${OUT}" "xx dev" "--help | head -n 1"

echo "  xx --env"
XX_NODE_BINARY="~/node" XX_BIN="~/.xx/xx-bin" /bin/bash -c "source \"${XXSH}\" --env" 2>&1 | sed "s|${WORK}|<tmp>|g; s|^|    |"
exit 0
