DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx <name> with the config in .git/xx.ts, .git/xx.js, .git/xx.mjs, .git/xx.cjs

mkdir .git || fail "mkdir .git"

check_config .git/xx.ts ts ".git/xx.ts"
check_config .git/xx.js esm ".git/xx.js (es module)"
check_config .git/xx.js cjs ".git/xx.js (commonjs)"
check_config .git/xx.mjs esm ".git/xx.mjs"
check_config .git/xx.cjs cjs ".git/xx.cjs"

COMMAND='ls -A'
EXPECTED_STDOUT=".git"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing was created in pwd"
