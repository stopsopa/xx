DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_TEST_KEYS=down,down,enter xx

cat <<'EEE' > xx.cjs
module.exports = () => ({
  one: { command: `echo one \${1}`, confirm: false },
  two: { command: `echo two \${1}`, confirm: false },
  three: { command: `echo three \${1}`, confirm: false },
  rest: { command: `echo "rest >\${*}< >\${XX_REST[*]}<"`, confirm: false },
  "docker up": { command: `echo docker \${1}`, confirm: false },
});
EEE

# pick <keys> - prints content of script generated after pressing given keys
pick() {
  cat "$(XX_TEST_KEYS="${1}" "${BIN}" 2>/dev/null)"
}

COMMAND='pick "enter"'
EXPECTED_STDOUT="echo one \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "enter picks first row"

COMMAND='pick "down,down,enter"'
EXPECTED_STDOUT="echo three \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "down, down, enter"

COMMAND='pick "up,enter"'
EXPECTED_STDOUT="echo docker \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "up from the first row wraps to the last"

COMMAND='pick "end,down,enter"'
EXPECTED_STDOUT="echo one \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "down from the last row wraps to the first"

COMMAND='pick "end,home,down,enter"'
EXPECTED_STDOUT="echo two \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "end, home, down"

COMMAND='pick "dock,enter"'
EXPECTED_STDOUT="echo docker \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "typing filters by name"

COMMAND='pick "THR,enter"'
EXPECTED_STDOUT="echo three \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "filter is case insensitive"

COMMAND='pick "3,enter"'
EXPECTED_STDOUT="echo three \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "typing number finds row with that number"

COMMAND='pick "x,backspace,down,enter"'
EXPECTED_STDOUT="echo two \${1}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "backspace removes filter"

# the menu is drawn on stderr, nothing is picked: nothing on stdout
COMMAND='XX_TEST_KEYS="zzz,esc,enter" "${BIN}" 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="130"
test "esc cancels also when a filter is typed in"

COMMAND='XX_TEST_KEYS="zzz,enter,enter" "${BIN}" 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="130"
test "enter does nothing when filter matches no row"

# nothing before "--" = the menu. What is after "--" is not for the picked command,
# it is for xx called from its script (XX_REST, see test/test027)
COMMAND='XX_TEST_KEYS="rest,enter" /bin/bash -c "source \"${XXSH}\" -- ARG" 2> /dev/null'
EXPECTED_STDOUT="rest >< >ARG<"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx -- ARG: menu, ARG is left for the next level"
