DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_NODE_BINARY=/path/to/something-else xx --list

cat <<'EEE' > xx.cjs
module.exports = () => ({
  opts: { command: `echo "NODE_OPTIONS=${process.env.NODE_OPTIONS}"`, confirm: false },
});
EEE

NODE="${XX_NODE_BINARY}"

# every error about XX_NODE_BINARY ends with this (after an empty line)
HINT="  It has to contain absolute path to node binary, the real one, not a shim of a version manager
  (\"~/\" at the beginning means home directory).
  Add to ~/.bashrc or ~/.zshrc, e.g.:

    export XX_NODE_BINARY=\"/usr/local/bin/node\"

  to find out the path of node you are using right now:

    node -e 'console.log(process.execPath)'"

NOT_DEFINED="xx error: env var XX_NODE_BINARY is not defined, xx needs node to load the config (xx.ts, xx.js, xx.mjs, xx.cjs).

${HINT}"

# the whole error when XX_NODE_BINARY points to the program ${FAKE}
NOT_NODE="xx error: XX_NODE_BINARY=>${FAKE}< - it doesn't look like node: \"${FAKE} --version\" was expected to print something like >v24.1.0<
  exit code: 0
  stdout:    >I am something else<
  stderr:    ><
  NODE_OPTIONS:    not defined
  XX_NODE_OPTIONS: not defined (when not empty it replaces NODE_OPTIONS for node started by xx)

${HINT}"

# 1. not defined
COMMAND='unset XX_NODE_BINARY; "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="${NOT_DEFINED}"
EXPECTED_CODE="1"
test "XX_NODE_BINARY is not defined: exit code, the error, how to define it"

# node from PATH is never used as a fallback
COMMAND='unset XX_NODE_BINARY; PATH="$(dirname "${NODE}"):${PATH}" "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="${NOT_DEFINED}"
EXPECTED_CODE="1"
test "exit code when node is only in PATH"

# 2. points to nothing
COMMAND='XX_NODE_BINARY="${WORK}/nothing" "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: XX_NODE_BINARY=>${WORK}/nothing< - file doesn't exist (or it is not a file).

${HINT}"
EXPECTED_CODE="1"
test "XX_NODE_BINARY points to nothing: exit code and the error"

# 3. points to a file which is not executable
echo "not a program" > "${WORK}/plain"

# the error ends with the message of the system, that's why a fragment
NOT_EXECUTABLE="xx error: XX_NODE_BINARY=>${WORK}/plain< - can't execute it (is it executable?)"

COMMAND='XX_NODE_BINARY="${WORK}/plain" "${BIN}" --list 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "exit code when XX_NODE_BINARY is not executable"

COMMAND='XX_NODE_BINARY="${WORK}/plain" "${BIN}" --list 2>&1 | contains "${NOT_EXECUTABLE}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "error when not executable"

# 4. points to a program which is not node:
# the error names the program and shows what it answered
COMMAND='XX_NODE_BINARY="${FAKE}" "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="${NOT_NODE}"
EXPECTED_CODE="1"
test "XX_NODE_BINARY is not node: exit code and the error"

# 5. checked on every run which needs node: also direct run, --gen, --init, through the wrapper
for ARGS in "opts" "--gen opts" "--init" "--esm"; do
  COMMAND='XX_NODE_BINARY="${FAKE}" "${BIN}" ${ARGS}'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR="${NOT_NODE}"
  EXPECTED_CODE="1"
  test "exit code and error of >xx ${ARGS}< when XX_NODE_BINARY is not node"
done

COMMAND='XX_NODE_BINARY="${FAKE}" /bin/bash -c "source \"${XXSH}\" opts; echo \"code=\${?}\""'
EXPECTED_STDOUT="code=1"
EXPECTED_STDERR="${NOT_NODE}"
EXPECTED_CODE="0"
test "error and return code through the wrapper"

# "~/" at the beginning means home directory (the shell doesn't expand it inside of quotes)
ln -s "${NODE}" "${HOME}/node-link" || fail "ln -s node-link"

COMMAND='XX_NODE_BINARY="~/node-link" "${BIN}" --list'
EXPECTED_STDOUT="  1 - opts"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_NODE_BINARY starting with ~/"

COMMAND='XX_NODE_BINARY="~/no-node-here" "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: XX_NODE_BINARY=>${HOME}/no-node-here< - file doesn't exist (or it is not a file).

${HINT}"
EXPECTED_CODE="1"
test "error shows expanded path"

# --help and --version work without node, to be able to read about XX_NODE_BINARY
COMMAND='unset XX_NODE_BINARY; "${BIN}" --help > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help without XX_NODE_BINARY"

COMMAND='unset XX_NODE_BINARY; "${BIN}" --help | contains "XX_NODE_BINARY"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help describes XX_NODE_BINARY"

# 6. NODE_OPTIONS: passed as it is when XX_NODE_OPTIONS is not defined
COMMAND='cat "$(NODE_OPTIONS="--no-warnings" "${BIN}" opts)"'
EXPECTED_STDOUT="echo \"NODE_OPTIONS=--no-warnings\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "NODE_OPTIONS is passed through"

# replaced when XX_NODE_OPTIONS is defined
COMMAND='cat "$(NODE_OPTIONS="--no-warnings" XX_NODE_OPTIONS="--no-deprecation" "${BIN}" opts)"'
EXPECTED_STDOUT="echo \"NODE_OPTIONS=--no-deprecation\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_NODE_OPTIONS replaces NODE_OPTIONS"

# also when it is defined as empty: that is the way to clear NODE_OPTIONS only for xx
COMMAND='cat "$(NODE_OPTIONS="--no-warnings" XX_NODE_OPTIONS="" "${BIN}" opts)"'
EXPECTED_STDOUT="echo \"NODE_OPTIONS=--no-warnings\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "empty XX_NODE_OPTIONS means not defined"

# a single space: the way to give node empty NODE_OPTIONS
COMMAND='cat "$(NODE_OPTIONS="--no-warnings" XX_NODE_OPTIONS=" " "${BIN}" opts)"'
EXPECTED_STDOUT="echo \"NODE_OPTIONS= \""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_NODE_OPTIONS with a space clears NODE_OPTIONS"

# broken options are reported by the check, with both values shown
# (the error has the message of node in it, that's why a fragment)
COMMAND='XX_NODE_OPTIONS="--no-such-option-xx" "${BIN}" opts 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "exit code with broken XX_NODE_OPTIONS"

COMMAND='XX_NODE_OPTIONS="--no-such-option-xx" "${BIN}" opts 2>&1 | contains "XX_NODE_OPTIONS: >--no-such-option-xx<"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "error shows XX_NODE_OPTIONS"
