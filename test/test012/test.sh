DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_TEST_KEYS=esc xx

mkdir .git || fail "mkdir .git"
GEN="${WORK}/project/.git/xx_generated.sh"

cat <<'EEE' > xx.cjs
module.exports = () => ({
  one: { command: `echo executed-one`, confirm: false },
});
EEE

for KEYS in "esc" "ctrlc" "down" ""; do
  echo "echo stale" > "${GEN}"

  # the menu is drawn on stderr
  COMMAND='XX_TEST_KEYS="${KEYS}" "${BIN}" 2> /dev/null'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="130"
  test "exit code and nothing on stdout for keys >${KEYS}<"

  # the stale script is removed: .git is empty again
  COMMAND='ls -A .git'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "generated script doesn't exist after cancel, keys >${KEYS}<"
done

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='XX_TEST_KEYS="esc" "${SHELL_BIN}" -c "source \"${XXSH}\"; echo \"code=\${?}\"" 2> /dev/null'
  EXPECTED_STDOUT="code=130"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: wrapper after cancel"
done
