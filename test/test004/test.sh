DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx hello

mkdir .git || fail "mkdir .git"
GEN="${WORK}/project/.git/xx_generated.sh"

cat <<'EEE' > xx.cjs
module.exports = () => ({
  hello: {
    command: `
set -e
echo "name is <% name %>" > executed.txt
echo \${1}
`,
    confirm: false,
  },
});
EEE

COMMAND='"${BIN}" hello'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code, stdout is path of generated script"

CONTENT='
set -e
echo "name is hello" > executed.txt
echo ${1}
'

# "echo x": new lines at the end of the script are compared too (the library strips trailing new lines)
COMMAND='cat "${GEN}"; echo x'
EXPECTED_STDOUT="${CONTENT}x"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "content of generated script"

# no executed.txt: binary only generates the script, it doesn't execute it
COMMAND='ls -A'
EXPECTED_STDOUT=".git
xx.cjs"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "binary didn't execute the script, it should only generate it"
