DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx --list   (with broken xx.cjs)

CONFIG_PATH="${WORK}/project/xx.cjs"

# second line of the error when the loader (node) ended with an error:
# it has version and path of node, which differ between machines
NODE_VERSION="$("${XX_NODE_BINARY}" --version)"
LOADING_FAILED="xx error: loading config >${CONFIG_PATH}< failed (node ${NODE_VERSION} >${XX_NODE_BINARY}<)"

# check <content of xx.cjs> <expected error (whole stderr)>
check() {
  echo "${1}" > xx.cjs

  COMMAND='"${BIN}" --list'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR="${2}"
  EXPECTED_CODE="1"
  test "exit code and error with path of config for config >${1}<"
}

check 'module.exports = { a: { command: `echo` } };' "xx error: default export is not a function in module >${CONFIG_PATH}<
${LOADING_FAILED}"

check 'module.exports = () => "string";' "xx error: object is not returned from default function exported from >${CONFIG_PATH}<
${LOADING_FAILED}"

check 'module.exports = () => ({ bad: "string" });' "xx error: value for key >bad< in >${CONFIG_PATH}< is not an object
${LOADING_FAILED}"

check 'module.exports = () => ({ bad: { command: 5 } });' "xx error: value.command for key >bad< in >${CONFIG_PATH}< is not a string"

check 'module.exports = () => ({ bad: { description: "no command" } });' "xx error: value.command for key >bad< in >${CONFIG_PATH}< is not a string"

check 'module.exports = () => ({});' "xx error: no commands defined in >${CONFIG_PATH}<"

# syntax error: the error has stack trace of node in it, only fragments can be compared
echo 'module.exports = () => ({' > xx.cjs

COMMAND='"${BIN}" --list 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "exit code for config with syntax error"

COMMAND='"${BIN}" --list 2>&1 | contains "SyntaxError"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "error for config with syntax error"

COMMAND='"${BIN}" --list 2>&1 | contains "xx error: loading >${CONFIG_PATH}< failed:"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "path of config in error for config with syntax error"

COMMAND='"${BIN}" --list 2>&1 | contains "${LOADING_FAILED}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "version and path of node in error for config with syntax error"

echo 'module.exports = () => ({ good: { command: `echo`, confirm: false } });' > xx.cjs

COMMAND='"${BIN}" missing'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >missing< not defined in >${CONFIG_PATH}<"
EXPECTED_CODE="1"
test "exit code and error for unknown command"

COMMAND='/bin/bash -c "source \"${XXSH}\" missing; echo \"code=\${?}\""'
EXPECTED_STDOUT="code=1"
EXPECTED_STDERR="xx error: function >missing< not defined in >${CONFIG_PATH}<"
EXPECTED_CODE="0"
test "wrapper return code for unknown command"
