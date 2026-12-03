DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# XX_T14='injected value' xx env

mkdir .git || fail "mkdir .git"
GEN="${WORK}/project/.git/xx_generated.sh"

cat <<'EEE' > xx.cjs
console.log("noise from config on stdout");
process.stdout.write("more noise\n");
module.exports = async (setup, ctx) => {
  await new Promise((res) => setTimeout(res, 5));
  return {
    env: { command: `echo "${process.env.XX_T14}"`, confirm: false },
    ctx: { command: `echo "${ctx.args.join("+")}|${ctx.cwd}|${ctx.configPath}"`, confirm: false },
    ...setup,
  };
};
EEE

COMMAND='XX_T14="injected value" "${BIN}" env'
EXPECTED_STDOUT="${GEN}"
EXPECTED_STDERR="noise from config on stdout
more noise"
EXPECTED_CODE="0"
test "exit code, stdout is only the path, config output goes to stderr"

COMMAND='cat "${GEN}"'
EXPECTED_STDOUT='echo "injected value"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "env var injected into the script"

COMMAND='cat "$("${BIN}" ctx a "b c" 2>/dev/null)"'
EXPECTED_STDOUT="echo \"a+b c|${WORK}/project|${WORK}/project/xx.cjs\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "context"

rm xx.cjs
cat <<'EEE' > xx.mjs
export default () => ({ esm: { command: `echo from esm`, confirm: false } });
EEE

COMMAND='cat "$("${BIN}" esm)"'
EXPECTED_STDOUT="echo from esm"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx.mjs"
