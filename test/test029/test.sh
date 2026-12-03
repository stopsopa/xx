DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# The env file, part 2: <repository>/.env (no .git/.env)
#
# Like in test028: the shell exports XX_CONFIG (command "from-shell"),
# the env file defines another config (command "from-file").

CFG="${WORK}/cfg dir"
mkdir -p "${CFG}"
echo 'module.exports = () => ({ "from-shell": { command: `echo "shell config executed"` } });' > "${CFG}/shell.cjs"
echo 'module.exports = () => ({ "from-file": { command: `echo "file config executed"` } });' > "${CFG}/file.cjs"

REPO="${WORK}/project"
git init -q "${REPO}" || fail "git init"
mkdir -p "${REPO}/sub/deep"
ENVFILE="${REPO}/.env"

export XX_CONFIG="${CFG}/shell.cjs"

# ---- .env of a project, the variable of xx among other things
cat <<EEE > "${ENVFILE}"
# settings of the project
NODE_ENV=production
DATABASE_URL="postgres://user:secret@localhost:5432/db"

export XX_CONFIG="${CFG}/file.cjs"
PORT=3000
XX_CONFIRM=false # a comment after the value
XXCONFIRM=old
EEE

IMPORTED="${ENVFILE} found and imported: XX_CONFIG, XX_CONFIRM"
LIST="${IMPORTED}
  1 - from-file"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list, stdout and stderr"

COMMAND='cd sub/deep && "${BIN}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list from a subdirectory"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "cd sub; source \"${XXSH}\" from-file; echo \"code=\${?}\""'
  EXPECTED_STDOUT="file config executed
code=0"
  EXPECTED_STDERR="${IMPORTED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command, stdout and stderr"
done

# --env: only variables of xx, nothing else of that file
COMMAND='"${BIN}" --env | grep -v "^XX_" | wc -l | tr -d " "'
EXPECTED_STDOUT="0"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "--env: only variables of xx, stderr"

COMMAND='"${BIN}" --env | grep -E "^XX_(CONFIRM|CONFIG)="'
EXPECTED_STDOUT="XX_CONFIRM=false
XX_CONFIG='${CFG}/file.cjs'"
EXPECTED_STDERR="# ${IMPORTED}"
EXPECTED_CODE="0"
test "--env: values of the file, in the order of --help"

COMMAND='"${BIN}" --env 2> /dev/null | lacks "XXCONFIRM"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--env: a name which is not a variable of xx"

# ---- the format: double quotes, single quotes, a comment after a value, nothing expanded
cat <<'EEE' > "${ENVFILE}"
XX_INIT_CONFIG="${HOME}/a \"b\" \\ $(date) #not a comment"   # a comment
XX_TMP='single $quoted #value \" ~'
  export   XX_RELEASES=plain value ${HOME} $(date)    # a comment
XX_NODE_OPTIONS=" "
XX_CONFIRM=first
XX_CONFIRM=last
XX_CONFIG = not a line at all
not a line at all
EEE

COMMAND='"${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# ${ENVFILE} found and imported: XX_INIT_CONFIG, XX_TMP, XX_RELEASES, XX_NODE_OPTIONS, XX_CONFIRM"
EXPECTED_CODE="0"
test "format: imported names, in the order of the file"

# FRAGMENT: what --env has to print, with the end of the line
FRAGMENT='XX_INIT_CONFIG='\''${HOME}/a "b" \ $(date) #not a comment'\''
'
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: double quotes"

FRAGMENT='XX_TMP='\''single $quoted #value \" ~'\''
'
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: single quotes"

FRAGMENT='XX_RELEASES='\''plain value ${HOME} $(date)'\''
'
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: without quotes"

FRAGMENT="XX_NODE_OPTIONS=' '
"
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: a space in quotes"

FRAGMENT="XX_CONFIRM=last
"
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: name twice, the last one counts"

FRAGMENT="XX_CONFIG='${CFG}/shell.cjs'"
COMMAND='"${BIN}" --env 2> /dev/null | contains "${FRAGMENT}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: a line which is not NAME=value is skipped"

# eval gives back exactly the values
COMMAND='eval "$("${BIN}" --env export 2> /dev/null)"; /bin/bash -c '\''echo ">${XX_INIT_CONFIG}< >${XX_TMP}< >${XX_RELEASES}< >${XX_NODE_OPTIONS}<"'\'''
EXPECTED_STDOUT='>${HOME}/a "b" \ $(date) #not a comment< >single $quoted #value \" ~< >plain value ${HOME} $(date)< > <'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "format: eval of --env export"

# ---- .env with nothing of xx in it: no line at the commands, the shell is used
cat <<EEE > "${ENVFILE}"
NODE_ENV=production
PORT=3000
EEE

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing of xx: --list"

COMMAND='"${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# ${ENVFILE} found, nothing in it is a variable of xx"
EXPECTED_CODE="0"
test "nothing of xx: --env, stderr"

COMMAND='"${BIN}" --help | contains "
Here: ${ENVFILE} found, nothing in it is a variable of xx
"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing of xx: --help"

# ---- .env tracked by git is not read
git add .env || fail "git add .env"

# nothing of xx in it: nothing to refuse
COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "tracked, nothing of xx: --list"

echo "XX_CONFIG=${CFG}/file.cjs" >> "${ENVFILE}"
REFUSED="${ENVFILE} is tracked by git: it is NOT read (a file which comes with a clone must not configure xx). Use .git/.env"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${REFUSED}
  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "tracked: --list, the message and the config of the shell, stderr"

COMMAND='cd sub/deep && "${BIN}" --list'
EXPECTED_STDOUT="${REFUSED}
  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "tracked: --list from a subdirectory"

COMMAND='"${BIN}" --env | contains "XX_CONFIG='\''${CFG}/shell.cjs'\''"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR="# ${REFUSED}"
EXPECTED_CODE="0"
test "tracked: --env, the value of the shell, stderr"

COMMAND='"${BIN}" --help | contains "
Here: ${REFUSED}
"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "tracked: --help"

# grep -c without a match: prints 0, exit code 1
COMMAND='"${BIN}" --help | grep -c "^    env file    : "'
EXPECTED_STDOUT="0"
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "tracked: --help, no env file line"

for SHELL_BIN in /bin/bash zsh; do
  COMMAND='"${SHELL_BIN}" -c "source \"${XXSH}\" from-shell"'
  EXPECTED_STDOUT="shell config executed"
  EXPECTED_STDERR="${REFUSED}"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: tracked, command and stderr"
done

# the same lines in .git/.env are used
cp "${ENVFILE}" "${REPO}/.git/.env"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${REPO}/.git/.env found and imported: XX_CONFIG
  1 - from-file"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test ".git/.env with the same lines: --list"

rm "${REPO}/.git/.env"

# not tracked anymore: read again
git rm -q -f --cached .env || fail "git rm --cached .env"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${ENVFILE} found and imported: XX_CONFIG
  1 - from-file"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not tracked anymore: --list"

# ---- a directory which is not a repository: its .env is read, nothing above it
PLAIN="${WORK}/plain"
mkdir -p "${PLAIN}/sub"
echo "XX_CONFIG='${CFG}/file.cjs'" > "${PLAIN}/.env"

COMMAND='cd "${PLAIN}" && "${BIN}" --list'
EXPECTED_STDOUT="${PLAIN}/.env found and imported: XX_CONFIG
  1 - from-file"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not a repository: --list"

COMMAND='cd "${PLAIN}/sub" && "${BIN}" --list'
EXPECTED_STDOUT="  1 - from-shell"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not a repository, subdirectory: .env of the directory above is not looked for"

COMMAND='cd "${PLAIN}/sub" && "${BIN}" --env > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR="# no env file (.git/.env, .env): only what the shell defines"
EXPECTED_CODE="0"
test "not a repository, subdirectory: --env"
