DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx --gen one

mkdir .git || fail "mkdir .git"
GEN="${WORK}/project/.git/xx_generated.sh"

cat <<'EEE' > xx.cjs
module.exports = () => ({
  one: { command: `echo executed > executed.txt` },
  two: { command: `echo two > executed.txt` },
});
EEE

COMMAND='"${BIN}" --gen one'
EXPECTED_STDOUT="xx: script generated >${GEN}<, content:
echo executed > executed.txt"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of --gen one, info, content is printed"

COMMAND='cat "${GEN}"'
EXPECTED_STDOUT="echo executed > executed.txt"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "script is written"

COMMAND='/bin/bash -c "source \"${XXSH}\" --gen 2; echo \"code=\${?}\""'
EXPECTED_STDOUT="xx: script generated >${GEN}<, content:
echo two > executed.txt

code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen 2 through wrapper, wrapper return code"

# the menu is drawn on stderr
COMMAND='XX_TEST_KEYS="down,enter" "${BIN}" --gen 2>/dev/null'
EXPECTED_STDOUT="xx: script generated >${GEN}<, content:
echo two > executed.txt"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen with the menu"

# no executed.txt
COMMAND='ls -A'
EXPECTED_STDOUT=".git
xx.cjs"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen didn't execute the script"
