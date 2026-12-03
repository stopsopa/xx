DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx <name>   (config in ./xx.ts, ./xx.js, ./xx.mjs, ./xx.cjs)

# without .git
check_config xx.ts ts "./xx.ts"
check_config xx.js esm "./xx.js (es module)"
check_config xx.js cjs "./xx.js (commonjs)"
check_config xx.mjs esm "./xx.mjs"
check_config xx.cjs cjs "./xx.cjs"

# with empty .git next to it
mkdir .git || fail "mkdir .git"

check_config xx.ts ts "./xx.ts with .git"
check_config xx.js esm "./xx.js (es module) with .git"
check_config xx.js cjs "./xx.js (commonjs) with .git"
check_config xx.mjs esm "./xx.mjs with .git"
check_config xx.cjs cjs "./xx.cjs with .git"

# nothing anywhere: error lists what was looked for and where
COMMAND='"${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: config not found, looked for xx.ts, xx.js, xx.mjs, xx.cjs in:
  ${WORK}/project/.git
  ${WORK}/project
  ${WORK}/home

  to create one run: xx --init"
EXPECTED_CODE="1"
test "no config: exit code, the error lists file names, .git, pwd and home"
