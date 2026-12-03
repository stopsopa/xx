DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx 1

cat <<'EEE' > xx.cjs
module.exports = () => ({
  a: { command: `echo a`, confirm: false },
  last: { command: `echo last`, confirm: false, order: 1001 },
  b: { command: `echo b`, confirm: false },
  first: { command: `echo first`, confirm: false, order: -1 },
  "1": { command: `echo named-one`, confirm: false, order: 5 },
});
EEE

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="$(printf '  1 - first\n  2 - a\n  3 - b\n  4 - 1\n  5 - last')"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "order in --list"

COMMAND='cat "$("${BIN}" 1)"'
EXPECTED_STDOUT="echo first"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx 1 picks first row of the menu, not command named 1"

COMMAND='cat "$("${BIN}" 5)"'
EXPECTED_STDOUT="echo last"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx 5"

COMMAND='cat "$("${BIN}" b)"'
EXPECTED_STDOUT="echo b"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx b"

COMMAND='"${BIN}" 6'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >6< not defined in >${WORK}/project/xx.cjs<"
EXPECTED_CODE="1"
test "exit code for number out of range"
