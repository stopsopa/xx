DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_TEST_KEYS=n xx ask

mkdir .git || fail "mkdir .git"
GEN="${WORK}/project/.git/xx_generated.sh"

cat <<'EEE' > xx.cjs
module.exports = () => ({
  ask: { command: `echo ask`, confirm: true },
  noask: { command: `echo noask`, confirm: false },
  default: { command: `echo default` },
});
EEE

# the question goes to stderr with colors and cursor movements: only its text is checked (separately),
# where there should be no question stderr has to be empty

COMMAND='XX_TEST_KEYS="n" "${BIN}" ask 2> /dev/null'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="10"
test "exit code after answering no"

COMMAND='cat "${GEN}"'
EXPECTED_STDOUT="echo ask"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "script is written even when not confirmed"

COMMAND='XX_TEST_KEYS="n" "${BIN}" ask 2>&1 > /dev/null | contains "Run command?"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "question is shown"

COMMAND='XX_TEST_KEYS="y" "${BIN}" ask 2> /dev/null'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code after answering y"

COMMAND='XX_TEST_KEYS="enter" "${BIN}" ask 2> /dev/null'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code after Enter (default is yes)"

COMMAND='XX_TEST_KEYS="ctrlc" "${BIN}" ask 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="130"
test "exit code after Ctrl+C on the question"

COMMAND='XX_CONFIRM=false XX_TEST_KEYS="n" "${BIN}" ask'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code with XX_CONFIRM=false, no question with XX_CONFIRM=false"

# the old name XXCONFIRM is not recognised anymore
COMMAND='XXCONFIRM=false XX_TEST_KEYS="n" "${BIN}" ask 2> /dev/null'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="10"
test "exit code with the old XXCONFIRM=false"

COMMAND='XXCONFIRM=false XX_TEST_KEYS="n" "${BIN}" ask 2>&1 > /dev/null | contains "Run command?"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "question is asked with the old XXCONFIRM=false"

COMMAND='XX_TEST_KEYS="n" "${BIN}" noask'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code with confirm: false, no question with confirm: false"

COMMAND='XX_TEST_KEYS="n" "${BIN}" default'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code without confirm (default is false), no question without confirm"

# through the wrapper: not confirmed script is not executed (no line "ask" in the output)
COMMAND='XX_TEST_KEYS="n" /bin/bash -c "source \"${XXSH}\" ask; echo \"code=\${?}\"" 2> /dev/null'
EXPECTED_STDOUT="
    xx info: generating ${GEN} success - no confirmation to execute

code=10"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "wrapper info, wrapper return code, script was not executed"
