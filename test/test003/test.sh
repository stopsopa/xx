DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx one: where the generated script is written

CONFIG='module.exports = () => ({ one: { command: `echo one`, confirm: false } });'
USER_ID="$(id -u)"

# prints "<directory>/*.sh" for a path of a script directly in that directory, otherwise the path itself:
# name of the script is a hash, only the directory can be compared
in_dir() {
  local FILE
  FILE="$(cat)"
  if [[ "${FILE}" == "${1}/"*.sh && "${FILE#"${1}/"}" != */* ]]; then
    echo "${1}/*.sh"
  else
    echo "${FILE}"
  fi
}

# ./xx.cjs, no .git -> ${XX_TMP}/xx-<uid>/<hash of pwd>.sh
echo "${CONFIG}" > xx.cjs

COMMAND='"${BIN}" one | in_dir "${TMP_GEN_DIR}"'
EXPECTED_STDOUT="${TMP_GEN_DIR}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "./xx.cjs without .git: the script is in the tmp directory"

FIRST="$("${BIN}" one)"

COMMAND='cat "${FIRST}"'
EXPECTED_STDOUT="echo one"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "content of the script in tmp"

COMMAND='ls -ld "${TMP_GEN_DIR}" | cut -c1-10'
EXPECTED_STDOUT="drwx------"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "tmp directory is private"

COMMAND='"${BIN}" one'
EXPECTED_STDOUT="${FIRST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "the same directory, the same file"

# other directory -> other file, two terminals can't overwrite each other's script
mkdir "${WORK}/other" || fail "mkdir other"
cp xx.cjs "${WORK}/other/xx.cjs"

COMMAND='cd "${WORK}/other" && "${BIN}" one | in_dir "${TMP_GEN_DIR}"'
EXPECTED_STDOUT="${TMP_GEN_DIR}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "other directory: the script is in the tmp directory"

COMMAND='cd "${WORK}/other" && "${BIN}" one | lacks "${FIRST}"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "other directory: other file"

# XX_TMP not defined: TMPDIR of the system is used
mkdir "${WORK}/systmp" || fail "mkdir systmp"

COMMAND='unset XX_TMP; TMPDIR="${WORK}/systmp" "${BIN}" one | in_dir "${WORK}/systmp/xx-${USER_ID}"'
EXPECTED_STDOUT="${WORK}/systmp/xx-${USER_ID}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "without XX_TMP: TMPDIR of the system"

# "~/" at the beginning of XX_TMP means home directory
mkdir "${HOME}/mytmp" || fail "mkdir mytmp"

COMMAND='XX_TMP="~/mytmp" "${BIN}" one | in_dir "${HOME}/mytmp/xx-${USER_ID}"'
EXPECTED_STDOUT="${HOME}/mytmp/xx-${USER_ID}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_TMP=~/mytmp"

rm -r "${HOME}/mytmp"

COMMAND='TMPDIR="${WORK}/systmp" "${BIN}" one'
EXPECTED_STDOUT="${FIRST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_TMP wins over TMPDIR"

COMMAND='ls -A "${HOME}"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "home is untouched"

# ./xx.cjs, .git exists
mkdir .git || fail "mkdir .git"

COMMAND='"${BIN}" one'
EXPECTED_STDOUT="${WORK}/project/.git/xx_generated.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "./xx.cjs with .git"

# .git/xx.cjs
mv xx.cjs .git/xx.cjs

COMMAND='"${BIN}" one'
EXPECTED_STDOUT="${WORK}/project/.git/xx_generated.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test ".git/xx.cjs"

# ~/xx.cjs is the last place, also when .git exists. Script goes to tmp
mv .git/xx.cjs "${HOME}/xx.cjs"

COMMAND='"${BIN}" one'
EXPECTED_STDOUT="${FIRST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "~/xx.cjs"

# worktree: .git is a file
rm -rf .git "${HOME}/xx.cjs"
mkdir -p "${WORK}/realgit" || fail "mkdir realgit"
echo "gitdir: ${WORK}/realgit" > .git
echo "${CONFIG}" > xx.cjs

COMMAND='"${BIN}" one'
EXPECTED_STDOUT="${WORK}/realgit/xx_generated.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test ".git as a file"

# tmp directory prepared by somebody else (here: writable by others) is refused
rm .git
chmod 777 "${TMP_GEN_DIR}"

COMMAND='"${BIN}" one'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: directory >${TMP_GEN_DIR}< is writable by other users, refusing to write a script there"
EXPECTED_CODE="1"
test "tmp directory writable by others is refused"

chmod 700 "${TMP_GEN_DIR}"
