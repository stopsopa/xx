DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# source bin/<arch>/xx.sh --version

echo 'module.exports = () => ({ one: { command: `echo executed-one`, confirm: false } });' > xx.cjs

COMMAND='"${BIN}" --version'
EXPECTED_STDOUT="xx dev"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "version of the binary"

# what the build embedded in the wrapper
MD5="$(md5sum "${BIN}" 2> /dev/null | cut -d ' ' -f 1)"
if [[ -z "${MD5}" ]]; then
  MD5="$(md5 -q "${BIN}")"
fi

COMMAND='grep -x -F "__XX_BIN_MD5=\"${MD5}\"" "${XXSH}"'
EXPECTED_STDOUT="__XX_BIN_MD5=\"${MD5}\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "md5 of the binary is embedded in the wrapper"

COMMAND='grep -x -F "__XX_VERSION=\"dev\"" "${XXSH}"'
EXPECTED_STDOUT='__XX_VERSION="dev"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "version is embedded in the wrapper"

# xx.sh in the repository must stay unbuilt: bash/embed.sh replaces exactly these two lines
COMMAND='grep -x -F "__XX_BIN_MD5=\"\"" "${ROOT}/xx.sh"'
EXPECTED_STDOUT='__XX_BIN_MD5=""'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "line __XX_BIN_MD5=\"\" in xx.sh of the repository"

COMMAND='grep -x -F "__XX_VERSION=\"dev\"" "${ROOT}/xx.sh"'
EXPECTED_STDOUT='__XX_VERSION="dev"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "line __XX_VERSION=\"dev\" in xx.sh of the repository"

# wrapper built for more binaries (release: one xx.sh for all platforms) accepts each of them
cp "${BIN}" "${WORK}/other-platform"
echo "pretend this is binary for other platform" >> "${WORK}/other-platform"

# on stderr it says what was generated, with md5 of every binary
COMMAND='/bin/bash "${ROOT}/bash/embed.sh" v9.9.9 "${WORK}/xx-release.sh" "${WORK}/other-platform" "${BIN}" 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of bash/embed.sh"

# the binary changed after the wrapper was built
cp "${BIN}" "${WORK}/modified"
echo "x" >> "${WORK}/modified"

echo "data" > "${WORK}/plain"

# for XX_BIN="~/..."
mkdir "${HOME}/.xx" || fail "mkdir ~/.xx"
cp "${BIN}" "${HOME}/.xx/xx-bin"

NOT_DEFINED="
xx.sh error: env var XX_BIN is not defined

  It has to contain path to the xx binary (the file downloaded together with xx.sh from
  https://github.com/stopsopa/xx/releases), add to ~/.bashrc or ~/.zshrc, e.g.:

    export XX_BIN=\"~/.xx/xx-bin\""

for SHELL_BIN in /bin/bash zsh; do
  # all good
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="executed-one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: binary the wrapper was built with"

  COMMAND='"${SHELL_BIN}" -c "source \"${WORK}/xx-release.sh\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="executed-one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: wrapper built for more binaries"

  # "~/" at the beginning of XX_BIN means home directory (the shell doesn't expand it inside of quotes)
  COMMAND='XX_BIN="~/.xx/xx-bin" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="executed-one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN starting with ~/"

  COMMAND='XX_BIN="~/.xx/nothing" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="
xx.sh error: XX_BIN=>${HOME}/.xx/nothing< - file doesn't exist

  download the xx binary from https://github.com/stopsopa/xx/releases (version dev)
  or fix the path in XX_BIN"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: error shows expanded XX_BIN"

  # XX_BIN not defined: nothing is searched
  COMMAND='unset XX_BIN; "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="${NOT_DEFINED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN not defined, return code, nothing executed"

  # points to nothing
  COMMAND='XX_BIN="${WORK}/nothing-here" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="
xx.sh error: XX_BIN=>${WORK}/nothing-here< - file doesn't exist

  download the xx binary from https://github.com/stopsopa/xx/releases (version dev)
  or fix the path in XX_BIN"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN points to nothing, return code"

  # not executable
  COMMAND='XX_BIN="${WORK}/plain" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="
xx.sh error: XX_BIN=>${WORK}/plain< - file is not executable, run:

    chmod a+x \"${WORK}/plain\""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN not executable, return code"

  # other program
  # the error is long (explanation what to do), stdout alone first, then fragments of the error
  COMMAND='XX_BIN="${FAKE}" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2> /dev/null'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: return code when XX_BIN is other program"

  COMMAND='XX_BIN="${FAKE}" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains "xx.sh error: XX_BIN=>${FAKE}< - it is not the xx binary this xx.sh was built with"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_BIN is other program"

  COMMAND='XX_BIN="${FAKE}" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains "md5 xx.sh expects    : ${MD5}"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: expected md5 is shown"

  COMMAND='XX_BIN="${FAKE}" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains ": I am something else"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: answer of the other program to --version is shown"

  # real xx binary, but not the one the wrapper was built with
  COMMAND='XX_BIN="${WORK}/modified" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2> /dev/null'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: return code for modified binary, nothing executed"

  COMMAND='XX_BIN="${WORK}/modified" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains "xx.sh error: XX_BIN=>${WORK}/modified< - it is not the xx binary this xx.sh was built with"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: modified binary"

  COMMAND='XX_BIN="${WORK}/modified" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains "version of xx.sh     : dev"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: version of the wrapper is shown"

  COMMAND='XX_BIN="${WORK}/modified" "${SHELL_BIN}" -c "source \"${XXSH}\" one; echo \"code=\${?}\"" 2>&1 | contains ": xx dev"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: version of the binary is shown"

  # xx.sh straight from the repository has no md5 embedded
  COMMAND='"${SHELL_BIN}" -c "source \"${ROOT}/xx.sh\" one; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="
xx.sh error: this xx.sh has no md5 of the xx binary embedded, it is the source file from the repository

  use xx.sh generated by the build: bin/<arch>/xx.sh after \"/bin/bash compile.sh\"
  or xx.sh from https://github.com/stopsopa/xx/releases"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: xx.sh from the repository, return code"

  # --version: both parts answer
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --version; echo \"code=\${?}\""'
  EXPECTED_STDOUT="xx.sh dev
xx dev
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --version"

  # --version of the wrapper is printed also when the binary is missing
  COMMAND='unset XX_BIN; "${SHELL_BIN}" -c "source \"${XXSH}\" --version; echo \"code=\${?}\""'
  EXPECTED_STDOUT="xx.sh dev
code=1"
  EXPECTED_STDERR="${NOT_DEFINED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --version without the binary, return code"

  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --help" | contains "https://github.com/stopsopa/xx"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --help"

  # options dropped from this version are not special anymore
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" --lock; echo \"code=\${?}\""'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="xx error: function >--lock< not defined in >${WORK}/project/xx.cjs<
  it looks like an option of xx, there is no such option, see: xx --help"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --lock is not handled"
done
