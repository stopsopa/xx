DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# source xx.sh src   (bash and zsh)

mkdir sub || fail "mkdir sub"
cat <<'EEE' > xx.cjs
module.exports = () => ({
  src: { command: `export XX_T6="from-source"; cd sub`, confirm: false, source: true },
  nosrc: { command: `export XX_T6="from-bash"; cd sub`, confirm: false },
  failing: { command: `return 7`, confirm: false, source: true },
  sete: { command: `set -e; false; export XX_T6="after-false"`, confirm: false, source: true },
});
EEE

# stdout is the path of the generated script: its name is a hash (no .git here)
COMMAND='"${BIN}" src > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="55"
test "exit code of binary for source: true"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" src; echo \"\${XX_T6}|\$(basename \"\$(pwd)\")\""'
  EXPECTED_STDOUT="from-source|sub"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: source: true changes current shell"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" nosrc; echo \"\${XX_T6}|\$(basename \"\$(pwd)\")\""'
  EXPECTED_STDOUT="|project"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: without source current shell is untouched"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" failing; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=7"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: return code of sourced script"

  # "set -e" in sourced script would close the terminal on first failing command, so it is neutralised
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" sete; echo \"\${XX_T6}\"; false; echo still-here"'
  EXPECTED_STDOUT="$(printf 'after-false\nstill-here')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: set -e of sourced script doesn't close or infect the shell"
done
