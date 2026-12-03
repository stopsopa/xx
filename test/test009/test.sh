DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# printf 'first\nsecond\n' | source xx.sh upper

cat <<'EEE' > xx.cjs
// config trying to read stdin must not steal it from the script
try { require("fs").readFileSync(0); } catch (e) {}
module.exports = () => ({
  upper: { command: `tr a-z A-Z`, confirm: false },
  srcread: { command: `IFS= read -r XX_LINE; echo "line=\${XX_LINE}"`, confirm: false, source: true },
});
EEE

printf 'first\nsecond\n' > input.txt

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='printf "first\nsecond\n" | "${SHELL_BIN}" -c "source \"${XXSH}\" upper"'
  EXPECTED_STDOUT="$(printf 'FIRST\nSECOND')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: pipe"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" upper < input.txt"'
  EXPECTED_STDOUT="$(printf 'FIRST\nSECOND')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: redirection"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" srcread < input.txt; echo \"still=\${XX_LINE}\""'
  EXPECTED_STDOUT="$(printf 'line=first\nstill=first')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: source: true"

  # the menu is drawn on stderr
  COMMAND='printf "first\n" | XX_TEST_KEYS="enter" "${SHELL_BIN}" -c "source \"${XXSH}\"" 2> /dev/null'
  EXPECTED_STDOUT="FIRST"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command picked from the menu"
done
