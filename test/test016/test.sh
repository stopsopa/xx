DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_INIT_CONFIG=/path/to/init.json xx --init ts

# json with absolute paths of templates from the repository:
# xx.ts is the source, xx.js xx.mjs xx.cjs are generated from it by transpile.sh (test.sh runs it)
cat <<EEE > "${WORK}/init.json"
{
  "ts": "${ROOT}/templates/xx.ts",
  "js": "file://${ROOT}/templates/xx.js",
  "mjs": "${ROOT}/templates/xx.mjs",
  "cjs": "${ROOT}/templates/xx.cjs"
}
EEE
export XX_INIT_CONFIG="${WORK}/init.json"

# what --init and --esm print after the file is created
# created <created file> <template as it is written in the json> <the json as it is given in XX_INIT_CONFIG>
created() {
  cat <<EEE
    file:
        ${1}
    generated from:
        ${2}
    listed in:
        ${3}
EEE
}

# 1. default kind is ts, no .git -> ./xx.ts
COMMAND='"${BIN}" --init'
EXPECTED_STDOUT="$(created "${WORK}/project/xx.ts" "${ROOT}/templates/xx.ts" "${WORK}/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of --init without .git, path in the output"

COMMAND='cmp xx.ts "${ROOT}/templates/xx.ts"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "./xx.ts doesn't differ from the template"

COMMAND='"${BIN}" --list > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "template xx.ts loads"

# 2. existing file is never overwritten
echo "mine" > xx.ts

COMMAND='"${BIN}" --init'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: file >${WORK}/project/xx.ts< already exist"
EXPECTED_CODE="1"
test "exit code and error when target exists"

COMMAND='cat xx.ts'
EXPECTED_STDOUT="mine"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "existing file is untouched"

rm xx.ts

# 3. every kind, with .git -> .git/xx.<kind>, through the wrapper, and it loads
mkdir .git || fail "mkdir .git"
for KIND in ts js mjs cjs; do
  # the template as it is written in the json
  TEMPLATE="${ROOT}/templates/xx.${KIND}"
  if [[ "${KIND}" == "js" ]]; then
    TEMPLATE="file://${TEMPLATE}"
  fi

  COMMAND='/bin/bash -c "source \"${XXSH}\" --init ${KIND}"'
  EXPECTED_STDOUT="$(created "${WORK}/project/.git/xx.${KIND}" "${TEMPLATE}" "${WORK}/init.json")"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "exit code of --init ${KIND}"

  COMMAND='cmp ".git/xx.${KIND}" "${ROOT}/templates/xx.${KIND}"'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test ".git/xx.${KIND} doesn't differ from the template"

  COMMAND='ls -A .git'
  EXPECTED_STDOUT="xx.${KIND}"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "only .git/xx.${KIND} was created"

  COMMAND='"${BIN}" --list > /dev/null'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "template xx.${KIND} loads"

  rm ".git/xx.${KIND}"
done

COMMAND='ls -A'
EXPECTED_STDOUT=".git"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing created in pwd when .git exists"

COMMAND='"${BIN}" --init yaml'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: unknown kind of the config >yaml<, allowed: ts, js, mjs, cjs"
EXPECTED_CODE="1"
test "exit code and error for unknown kind"

# 4. --esm [path]: always the ts template, to given file or directory
COMMAND='/bin/bash -c "source \"${XXSH}\" --esm"'
EXPECTED_STDOUT="$(created "${WORK}/project/.git/xx.ts" "${ROOT}/templates/xx.ts" "${WORK}/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of --esm"

COMMAND='cmp .git/xx.ts "${ROOT}/templates/xx.ts"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--esm: .git/xx.ts doesn't differ from the template"

mkdir sub || fail "mkdir sub"

COMMAND='"${BIN}" --esm sub'
EXPECTED_STDOUT="$(created "${WORK}/project/sub/xx.ts" "${ROOT}/templates/xx.ts" "${WORK}/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of --esm <directory>"

COMMAND='cmp sub/xx.ts "${ROOT}/templates/xx.ts"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--esm sub: sub/xx.ts doesn't differ from the template"

COMMAND='"${BIN}" --esm "${WORK}/elsewhere.ts"'
EXPECTED_STDOUT="$(created "${WORK}/elsewhere.ts" "${ROOT}/templates/xx.ts" "${WORK}/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code of --esm <file>"

COMMAND='cmp "${WORK}/elsewhere.ts" "${ROOT}/templates/xx.ts"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--esm <file> doesn't differ from the template"

rm .git/xx.ts

# 5. relative paths in the json are relative to the json, XX_INIT_CONFIG relative to pwd
mkdir "${WORK}/project/own" || fail "mkdir own"
echo "export default () => ({ own: { command: 'echo own' } });" > own/my.mjs
echo '{"mjs": "my.mjs"}' > own/init.json

COMMAND='XX_INIT_CONFIG="own/init.json" "${BIN}" --init mjs'
EXPECTED_STDOUT="$(created "${WORK}/project/.git/xx.mjs" "my.mjs" "own/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code with relative paths"

COMMAND='cmp .git/xx.mjs own/my.mjs'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "relative paths: .git/xx.mjs doesn't differ"

rm .git/xx.mjs

# "~/" at the beginning: in XX_INIT_CONFIG and in paths inside of the json
cp own/my.mjs "${HOME}/home.mjs"
echo '{"mjs": "~/home.mjs"}' > "${HOME}/init.json"

COMMAND='XX_INIT_CONFIG="~/init.json" "${BIN}" --init mjs'
EXPECTED_STDOUT="$(created "${WORK}/project/.git/xx.mjs" "~/home.mjs" "${HOME}/init.json")"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "exit code with paths starting with ~/"

COMMAND='cmp .git/xx.mjs own/my.mjs'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "paths starting with ~/: .git/xx.mjs doesn't differ"

rm .git/xx.mjs "${HOME}/home.mjs" "${HOME}/init.json"

# 6. errors: kind missing in json, broken json, missing json, missing template
COMMAND='XX_INIT_CONFIG="own/init.json" "${BIN}" --init ts'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: XX_INIT_CONFIG=>own/init.json<: key >ts< is missing or it is not a string, expected json:
  {\"ts\": \"url or path\", \"js\": \"url or path\", \"mjs\": \"url or path\", \"cjs\": \"url or path\"}"
EXPECTED_CODE="1"
test "exit code and error when kind is missing in json"

echo "not json" > "${WORK}/broken.json"

COMMAND='XX_INIT_CONFIG="${WORK}/broken.json" "${BIN}" --init 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "exit code for broken json"

# the rest of the error is the message of the json parser
COMMAND='XX_INIT_CONFIG="${WORK}/broken.json" "${BIN}" --init 2>&1 | contains "xx error: XX_INIT_CONFIG=>${WORK}/broken.json<: it is not valid json: "'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "error for broken json"

COMMAND='XX_INIT_CONFIG="${WORK}/missing.json" "${BIN}" --init'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: XX_INIT_CONFIG=>${WORK}/missing.json<: can't read file >${WORK}/missing.json<: No such file or directory (os error 2)"
EXPECTED_CODE="1"
test "exit code and error for missing json"

echo "{\"ts\": \"${WORK}/missing.ts\"}" > "${WORK}/dangling.json"

COMMAND='XX_INIT_CONFIG="${WORK}/dangling.json" "${BIN}" --init'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: template >ts< from XX_INIT_CONFIG=>${WORK}/dangling.json<: can't read file >${WORK}/missing.ts<: No such file or directory (os error 2)"
EXPECTED_CODE="1"
test "exit code and error for missing template"

COMMAND='ls -A .git'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing left in .git after failures"

# only xx.ts is maintained by hand, the rest must never be committed
for KIND in js mjs cjs; do
  COMMAND='git -C "${ROOT}" ls-files "templates/xx.${KIND}"'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "templates/xx.${KIND} is not committed, it has to be only generated by transpile.sh"
done

# 7. init.json published in the repository points to the four templates published on GitHub Pages
for KIND in ts js mjs cjs; do
  PUBLISHED="\"${KIND}\": \"https://stopsopa.github.io/xx/templates/xx.${KIND}\""

  COMMAND='cat "${ROOT}/init.json" | contains "${PUBLISHED}"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "init.json in the repository: ${KIND}"

  COMMAND='ls "${ROOT}/templates/xx.${KIND}"'
  EXPECTED_STDOUT="${ROOT}/templates/xx.${KIND}"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "templates/xx.${KIND} exists (generated by transpile.sh)"
done
