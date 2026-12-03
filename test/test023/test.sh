DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# source xx-broken.sh --init   (md5 in xx.sh changed): what the user sees when the contract
# between xx.sh and the binary is broken

# --init would work: templates are local
echo "{\"ts\": \"${ROOT}/templates/xx.ts\"}" > "${WORK}/init.json"
export XX_INIT_CONFIG="${WORK}/init.json"

# break the contract: md5 embedded in the wrapper is changed to another valid looking hash
BROKEN_MD5="00000000000000000000000000000000"
sed "s/^__XX_BIN_MD5=\".*\"\$/__XX_BIN_MD5=\"${BROKEN_MD5}\"/" "${XXSH}" > "${WORK}/xx-broken.sh"
grep -q -x -F "__XX_BIN_MD5=\"${BROKEN_MD5}\"" "${WORK}/xx-broken.sh" || fail "md5 was not changed in the copy of the wrapper"

if cmp -s "${XXSH}" "${WORK}/xx-broken.sh"; then
  fail "copy of the wrapper is identical with the original"
fi

# --init through the wrapper with changed md5, in the shell SHELL_BIN
broken_init() {
  "${SHELL_BIN}" -c "source \"${WORK}/xx-broken.sh\" --init; echo \"code=\${?}\""
}

for SHELL_BIN in /bin/bash zsh; do
  # the error has md5 of the binary in it, that's why fragments
  COMMAND='broken_init 2>&1 | contains "xx.sh error: XX_BIN=>${BIN}< - it is not the xx binary this xx.sh was built with"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: error"

  COMMAND='broken_init 2>&1 | contains "md5 xx.sh expects    : ${BROKEN_MD5}"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: md5 from the wrapper"

  COMMAND='broken_init 2>&1 | contains "version of xx.sh     : dev"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: version of the wrapper"

  COMMAND='broken_init 2>&1 | contains ": xx dev"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: version of the binary"

  COMMAND='broken_init 2>&1 | contains "come from different versions"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: suggestion"

  # the whole error is on stderr, stdout has only the code
  COMMAND='broken_init 2> /dev/null'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: return code"

  # the binary was never asked to do --init
  COMMAND='ls -A'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: nothing was created in the directory"
done

# the same directory, the same command, the wrapper which was not tampered with: works
COMMAND='/bin/bash -c "source \"${XXSH}\" --init; echo \"code=\${?}\""'
EXPECTED_STDOUT="    file:
        ${WORK}/project/xx.ts
    generated from:
        ${ROOT}/templates/xx.ts
    listed in:
        ${WORK}/init.json
code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "untouched wrapper: return code"

COMMAND='cmp xx.ts "${ROOT}/templates/xx.ts"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "untouched wrapper: xx.ts was created"
