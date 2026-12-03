DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_TEST_KEYS=down XX_TEST_SIZE=60x20 xx

cat <<'EEE' > xx.cjs
module.exports = () => ({
  "~/help": { command: `echo`, description: `help from ~/xx.cjs`, confirm: false },
  xx: { command: `echo`, description: `second description`, confirm: false },
  ["long".repeat(40)]: { command: `echo`, confirm: false },
});
EEE

REVERSE=$'\033[7m'
RESET=$'\033[0m'

# last frame is everything after last "clear to the end of screen"
XX_TEST_KEYS="down" XX_TEST_SIZE="60x20" "${BIN}" > /dev/null 2> "${WORK}/frames"
FRAME="$(NODE_OPTIONS="" "${XX_NODE_BINARY}" -e '
  const all = require("fs").readFileSync(process.argv[1], "utf8").split("\x1b[J");
  process.stdout.write(all[all.length - 2].replace(/\r/g, ""));
' "${WORK}/frames")"

COMMAND='echo "${FRAME}" | contains "Select command to run"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "header"

COMMAND='echo "${FRAME}" | contains "❯ ${REVERSE}▏   2 - xx${RESET}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "selected row is reversed"

COMMAND='echo "${FRAME}" | contains "  █   1 - ~/help"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not selected row"

COMMAND='echo "${FRAME}" | lacks "${REVERSE}█"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not selected row is not reversed"

COMMAND='echo "${FRAME}" | contains "second description"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "description of selected row"

COMMAND='echo "${FRAME}" | lacks "help from ~/xx.cjs"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "description of other row is not shown"

COMMAND='echo "${FRAME}" | contains "navigate"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "help line"

COMMAND='echo "${FRAME}" | grep -cF "${REVERSE}"'
EXPECTED_STDOUT="1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "number of reversed rows"

# width counted in characters, colors removed
LONGEST="$(NODE_OPTIONS="" "${XX_NODE_BINARY}" -e '
  const lines = process.argv[1].replace(/\x1b\[[0-9;]*[A-Za-z]/g, "").split("\n");
  console.log(Math.max(...lines.map((l) => [...l].length)));
' "${FRAME}")"

# prints nothing when the longest row fits in the terminal (60 columns)
COMMAND='[[ "${LONGEST}" -gt 0 && "${LONGEST}" -le 59 ]] || echo "row longer than terminal width: >${LONGEST}<"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "no row longer than terminal width"

COMMAND='XX_TEST_KEYS="down,enter" "${BIN}" 2>&1 > /dev/null | contains "✔"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "check mark after selection"

ERR="$(XX_TEST_KEYS="down,enter" "${BIN}" 2>&1 > /dev/null)"

# only what is after the last check mark
COMMAND='echo "${ERR##*✔}" | contains "2 - xx"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "selected row after the check mark"
