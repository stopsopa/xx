DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx --list in different combinations of .git/xx.cjs ./xx.cjs ~/xx.cjs

NAMES="xx.ts, xx.js, xx.mjs, xx.cjs"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: config not found, looked for ${NAMES} in:
  ${WORK}/project
  ${WORK}/home

  to create one run: xx --init"
EXPECTED_CODE="1"
test "no config exists: the error lists file names, pwd and home"

echo 'module.exports = () => ({ fromhome: { command: `echo` } });' > "${HOME}/xx.cjs"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - fromhome"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "~/xx.cjs used when nothing else exists"

echo 'module.exports = () => ({ fromlocal: { command: `echo` } });' > xx.cjs

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - fromlocal"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "./xx.cjs wins over ~/xx.cjs"

mkdir .git || fail "mkdir .git"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - fromlocal"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "./xx.cjs still used when .git has no xx.cjs"

echo 'module.exports = () => ({ fromgit: { command: `echo` } });' > .git/xx.cjs

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - fromgit"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test ".git/xx.cjs wins over ./xx.cjs"

# mistyped option of xx is taken for a name of a command, the error gives a hint
COMMAND='"${BIN}" --verion'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >--verion< not defined in >${WORK}/project/.git/xx.cjs<
  it looks like an option of xx, did you mean: xx --version
  all options: xx --help"
EXPECTED_CODE="1"
test "mistyped option: the error as before and the hint"

COMMAND='"${BIN}" --something-else'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >--something-else< not defined in >${WORK}/project/.git/xx.cjs<
  it looks like an option of xx, there is no such option, see: xx --help"
EXPECTED_CODE="1"
test "unknown option: hint"

COMMAND='"${BIN}" nosuchcommand'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >nosuchcommand< not defined in >${WORK}/project/.git/xx.cjs<"
EXPECTED_CODE="1"
test "unknown command: no hint about options"
