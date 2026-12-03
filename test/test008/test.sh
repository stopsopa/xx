DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# source xx.sh args one 'two words' ''

cat <<'EEE' > xx.cjs
module.exports = () => ({
  args: { command: `echo "count=\${#} 1=>\${1}< 2=>\${2}< 3=>\${3}<"; exit 54`, confirm: false },
  srcargs: { command: `echo "count=\${#} 1=>\${1}< 2=>\${2}< 3=>\${3}<"; return 53`, confirm: false, source: true },
});
EEE

# the arguments: one, "two words" and an empty one
for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" args one \"two words\" \"\"; echo \"code=\${?}\""'
  EXPECTED_STDOUT="$(printf 'count=3 1=>one< 2=>two words< 3=><\ncode=54')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: args"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" srcargs one \"two words\" \"\"; echo \"code=\${?}\""'
  EXPECTED_STDOUT="$(printf 'count=3 1=>one< 2=>two words< 3=><\ncode=53')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: args with source: true"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" args; echo \"code=\${?}\""'
  EXPECTED_STDOUT="$(printf 'count=0 1=>< 2=>< 3=><\ncode=54')"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: no args"
done
