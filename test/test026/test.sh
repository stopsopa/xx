DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# --config <path> / XX_CONFIG: config pointed directly, used from any directory.
# The config and files next to it live in ${TOOLS}, xx is called in ${WORK}/project and ${WORK}/other

TOOLS="${WORK}/tools dir"
mkdir -p "${TOOLS}/xx" "${TOOLS}/.git" "${WORK}/other" "${WORK}/empty"

cat <<'EEE' > "${TOOLS}/xx/tool.sh"
echo "tool: pwd=$(pwd -P) args=${*}"
EEE

echo 'module.exports = { text: "from-shared" };' > "${TOOLS}/shared.cjs"

# any file name is allowed
cat <<'EEE' > "${TOOLS}/menu.cjs"
const shared = require("./shared.cjs");
module.exports = (setup, ctx) => ({
  ctx: {
    command: `echo "ctx: args=${ctx.args.join("+")} cwd=${ctx.cwd} configPath=${ctx.configPath} configDir=${ctx.configDir} shared=${shared.text}"`,
  },
  tool: {
    command: `/bin/bash "${ctx.configDir}/xx/tool.sh" "\${@}" "\${XX_REST[@]}"`,
    description: `runs <% name %>`,
  },
  first: { command: `echo first`, order: -1 },
  ask: { command: `echo asked "\${@}"`, confirm: true },
  src: { command: `cd /; XX_SOURCED="yes-\${1}"`, source: true },
  nested: { command: `source "${process.env.XXSH_FOR_TEST}" marker`, },
  marker: { command: `echo "marker of menu.cjs"` },
});
EEE

# directory: xx.* in it, .git of the directory is not searched
echo 'export default () => ({ indir: { command: `echo indir` } });' > "${TOOLS}/xx.mjs"
echo 'module.exports = () => ({ ingit: { command: `echo ingit` } });' > "${TOOLS}/.git/xx.cjs"

echo 'module.exports = () => ({ marker: { command: `echo "marker of other.cjs"` } });' > "${TOOLS}/other.cjs"

# the normal lookup must be skipped completely
mkdir .git || fail "mkdir .git"
echo 'module.exports = () => ({ local: { command: `echo local` }, marker: { command: `echo "marker of project"` } });' > xx.cjs
echo 'module.exports = () => ({ home: { command: `echo home` } });' > "${HOME}/xx.cjs"

CFG="${TOOLS}/menu.cjs"
PROJECT="${WORK}/project"

# ---- the binary alone -------------------------------------------------------------------------

LOCAL_LIST="  1 - local
  2 - marker"

MENU_LIST="$(printf '  1 - first\n  2 - ctx\n  3 - tool\truns tool\n  4 - ask\n  5 - src\n  6 - nested\n  7 - marker')"

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="${LOCAL_LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "without --config nothing changes"

COMMAND='"${BIN}" --config "${CFG}" --list'
EXPECTED_STDOUT="${MENU_LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--config <file> --list (order, <% name %>)"

COMMAND='"${BIN}" --config="${CFG}" --list'
EXPECTED_STDOUT="${MENU_LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--config=<file>"

COMMAND='XX_CONFIG="${CFG}" "${BIN}" --list'
EXPECTED_STDOUT="${MENU_LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "XX_CONFIG"

COMMAND='"${BIN}" --config "${CFG}" --list --json | contains "\"name\":\"tool\""'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list --json"

# relative to the current directory, ~/ means home
COMMAND='"${BIN}" --config "../tools dir/other.cjs" --list'
EXPECTED_STDOUT="  1 - marker"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "relative path"

cp "${TOOLS}/other.cjs" "${HOME}/tools.cjs"

COMMAND='XX_CONFIG="~/tools.cjs" "${BIN}" --list'
EXPECTED_STDOUT="  1 - marker"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "~/ in XX_CONFIG"

COMMAND='"${BIN}" --config "~/tools.cjs" --list'
EXPECTED_STDOUT="  1 - marker"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "~/ in --config"

# directory
COMMAND='"${BIN}" --config "${TOOLS}" --list'
EXPECTED_STDOUT="  1 - indir"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--config <directory>: xx.* in it, not in its .git"

# the argument wins over the env var
COMMAND='XX_CONFIG="${TOOLS}/other.cjs" "${BIN}" --config "${TOOLS}" --list'
EXPECTED_STDOUT="  1 - indir"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--config wins over XX_CONFIG"

# empty XX_CONFIG = not defined
COMMAND='XX_CONFIG="" "${BIN}" --list'
EXPECTED_STDOUT="${LOCAL_LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "empty XX_CONFIG"

# errors: absolute path in the message, no fallback to ./xx.cjs
COMMAND='"${BIN}" --config nothing.ts --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config: config >${PROJECT}/nothing.ts< doesn't exist (it has to be a file or a directory)"
EXPECTED_CODE="1"
test "missing file"

COMMAND='"${BIN}" --config nothing.ts local'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config: config >${PROJECT}/nothing.ts< doesn't exist (it has to be a file or a directory)"
EXPECTED_CODE="1"
test "missing file, running a command"

COMMAND='"${BIN}" --config ../empty --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config: directory >${WORK}/empty< has no config in it, looked for xx.ts, xx.js, xx.mjs, xx.cjs"
EXPECTED_CODE="1"
test "directory without config"

COMMAND='"${BIN}" --config "${TOOLS}/xx/tool.sh" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config: config >${TOOLS}/xx/tool.sh< has unsupported extension >sh<, allowed: .ts, .js, .mjs, .cjs
  (the extension decides how node loads the file)"
EXPECTED_CODE="1"
test "unsupported extension"

COMMAND='"${BIN}" --config'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config needs a path: xx --config <file or directory> [name] [args]"
EXPECTED_CODE="1"
test "--config without a path"

COMMAND='"${BIN}" --config= --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config: the path is empty"
EXPECTED_CODE="1"
test "--config= without a path"

COMMAND='"${BIN}" --config "${CFG}" local'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: function >local< not defined in >${CFG}<"
EXPECTED_CODE="1"
test "command of ./xx.cjs is not visible"

COMMAND='XX_CONFIG="nothing.ts" "${BIN}" --list'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: XX_CONFIG: config >${PROJECT}/nothing.ts< doesn't exist (it has to be a file or a directory)"
EXPECTED_CODE="1"
test "missing file from XX_CONFIG"

# errors of the config itself keep the path
# (the second line of the error has the version and the path of node: only the first one is compared)
echo 'module.exports = () => ({ broken: "not an object" });' > "${TOOLS}/broken.cjs"

COMMAND='"${BIN}" --config "${TOOLS}/broken.cjs" --list 2>&1 | head -n 1'
EXPECTED_STDOUT="xx error: value for key >broken< in >${TOOLS}/broken.cjs< is not an object"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "broken config"

COMMAND='"${BIN}" --config "${TOOLS}/broken.cjs" --list 2> /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "broken config: exit code"

# --init / --esm
COMMAND='"${BIN}" --config "${WORK}/new.ts" --init'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config can't be used together with --init: --config points to a config which is used, --init creates one.
  To create the template at given path: xx --esm <file or directory>"
EXPECTED_CODE="1"
test "--init"

COMMAND='"${BIN}" --config "${WORK}/new.ts" --esm'
EXPECTED_STDOUT=""
EXPECTED_STDERR="xx error: --config can't be used together with --esm: --config points to a config which is used, --esm creates one.
  To create the template at given path: xx --esm <file or directory>"
EXPECTED_CODE="1"
test "--esm"

COMMAND='[[ -e "${WORK}/new.ts" ]]'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="1"
test "--init with --config created no file"

# ctx, --gen
COMMAND='"${BIN}" --config "${CFG}" --gen ctx a "b c" | contains "ctx: args=a+b c cwd=${PROJECT} configPath=${CFG} configDir=${TOOLS} shared=from-shared"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "ctx with --config, relative require, --gen"

COMMAND='"${BIN}" --config "${CFG}" --gen ctx a "b c" | lacks "args=--config"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--config is not in ctx.args"

# ctx.configDir without --config
echo 'module.exports = (setup, ctx) => ({ dir: { command: `echo "configDir=${ctx.configDir}"` } });' > "${WORK}/other/xx.cjs"

COMMAND='cd "${WORK}/other" && "${BIN}" --gen dir | contains "configDir=${WORK}/other"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "ctx.configDir without --config"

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

# the generated script: in tmp, not in .git of the current directory, not next to the config.
# One file per (directory, config)
COMMAND='"${BIN}" --config "${CFG}" marker | in_dir "${TMP_GEN_DIR}"'
EXPECTED_STDOUT="${TMP_GEN_DIR}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "generated script is in the tmp directory"

A="$("${BIN}" --config "${CFG}" marker)"

COMMAND='cd "${WORK}/other" && "${BIN}" --config "${CFG}" marker | lacks "${A}"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "the same config used in two directories doesn't share the generated script"

B="$(cd "${WORK}/other" && "${BIN}" --config "${CFG}" marker)"

COMMAND='"${BIN}" --config "${TOOLS}/other.cjs" marker | lacks "${A}"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "two configs used in one directory don't share the generated script"

C="$("${BIN}" --config "${TOOLS}/other.cjs" marker)"

COMMAND='"${BIN}" marker'
EXPECTED_STDOUT="${PROJECT}/.git/xx_generated.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "without --config the script is where it always was"

COMMAND='cat "${A}"'
EXPECTED_STDOUT='echo "marker of menu.cjs"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "script of the first call is not overwritten by the others"

COMMAND='cat "${B}"'
EXPECTED_STDOUT='echo "marker of menu.cjs"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "script generated in other directory"

COMMAND='cat "${C}"'
EXPECTED_STDOUT='echo "marker of other.cjs"'
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "script of other config"

COMMAND='ls "${TOOLS}" | sort | tr "\n" " "'
EXPECTED_STDOUT="broken.cjs menu.cjs other.cjs shared.cjs xx xx.mjs "
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing is written next to the config"

# the way described for AI agents (stdin is not a terminal: "test" gives /dev/null)
COMMAND='XX_CONFIRM=false "${BIN}" --config "${CFG}" "ask" arg1 | in_dir "${TMP_GEN_DIR}"'
EXPECTED_STDOUT="${TMP_GEN_DIR}/*.sh"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "agent way: path of the script"

COMMAND='XX_CONFIRM=false "${BIN}" --config "${CFG}" "ask" arg1 > /dev/null'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "agent way: exit code"

FILE="$(XX_CONFIRM=false "${BIN}" --config "${CFG}" "ask" arg1 < /dev/null)"

COMMAND='/bin/bash "${FILE}" arg1'
EXPECTED_STDOUT="asked arg1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "agent way: script"

# the menu: one line with the path of the config, only when it was pointed directly
# (the menu is drawn on stderr)
COMMAND='XX_TEST_KEYS="esc" XX_TEST_SIZE="400x20" "${BIN}" --config "${CFG}" 2>&1 > /dev/null | contains "config: ${CFG}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "menu shows the config in use"

# narrow terminal: the beginning of the path is cut, the name of the file stays
COMMAND='XX_TEST_KEYS="esc" XX_TEST_SIZE="40x20" "${BIN}" --config "${CFG}" 2>&1 > /dev/null | contains "/tools dir/menu.cjs"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "menu in narrow terminal keeps the end of the path"

COMMAND='XX_TEST_KEYS="esc" "${BIN}" 2>&1 > /dev/null | lacks "config:"'
EXPECTED_STDOUT="lacks"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "menu without --config is unchanged"

# the list of env vars in --help
COMMAND='"${BIN}" --config "${CFG}" --help | contains ">${CFG}< (from --config, it wins)"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help with --config"

COMMAND='XX_CONFIG="../tools dir" "${BIN}" --help | grep -A 6 "^XX_CONFIG:" | tail -n 3'
EXPECTED_STDOUT="    default     : ><
    shell       : >../tools dir<
    used by xx  : >${TOOLS}/xx.mjs<"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help with XX_CONFIG"

COMMAND='"${BIN}" --help | grep -A 6 "^XX_CONFIG:" | contains "used by xx  : >< (not used, the config is searched"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help without config"

COMMAND='"${BIN}" --help | contains "alias ai='"'"'xx --config"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help has the alias example"

# ---- through xx.sh, in bash and zsh -----------------------------------------------------------

export XXSH_FOR_TEST="${XXSH}"

# xx <args as one string for the shell>
# "code=..." is the exit code of the sourced xx.sh, stderr is not redirected
xx() {
  "${SHELL_BIN}" -c "source \"${XXSH}\" ${1}; echo \"code=\${?}\""
}

for SHELL_BIN in /bin/bash zsh; do
  # executed in the directory xx was called in, the script doesn't get --config
  COMMAND='cd "${WORK}/other" && xx "--config \"${CFG}\" tool restore \"two words\""'
  EXPECTED_STDOUT="tool: pwd=${WORK}/other args=restore two words
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: command executed in the current directory, arguments without --config"

  COMMAND='cd "${WORK}/other" && xx "--config=\"${CFG}\" tool one"'
  EXPECTED_STDOUT="tool: pwd=${WORK}/other args=one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --config=<path>"

  COMMAND='cd "${WORK}/other" && XX_CONFIG="${CFG}" xx "tool one"'
  EXPECTED_STDOUT="tool: pwd=${WORK}/other args=one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_CONFIG"

  # after the name of the command everything belongs to the command
  COMMAND='xx "--config \"${CFG}\" tool --config abc --config=def"'
  EXPECTED_STDOUT="tool: pwd=${PROJECT} args=--config abc --config=def
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --config after the name goes to the command"

  COMMAND='"${BIN}" --config "${CFG}" --gen ctx --config abc | contains "args=--config+abc "'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --config after the name is in ctx.args"

  # relative path, directory
  COMMAND='xx "--config \"../tools dir/menu.cjs\" tool x"'
  EXPECTED_STDOUT="tool: pwd=${PROJECT} args=x
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: relative path"

  COMMAND='xx "--config \"${TOOLS}\" indir"'
  EXPECTED_STDOUT="indir
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: directory"

  # info options
  COMMAND='xx "--config \"${TOOLS}\" --list"'
  EXPECTED_STDOUT="  1 - indir
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --list"

  COMMAND='xx "--config \"${CFG}\" --gen marker" | contains "echo \"marker of menu.cjs\""'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --gen"

  COMMAND='xx "--config \"${CFG}\" --help" | contains ">${CFG}< (from --config, it wins)"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --help"

  # menu, what is after -- is in XX_REST (test/test027)
  # (the menu is drawn on stderr, the command prints on stdout)
  COMMAND='XX_TEST_KEYS="tool,enter" xx "--config \"${CFG}\" -- a b" 2> /dev/null'
  EXPECTED_STDOUT="tool: pwd=${PROJECT} args=a b
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: menu with --config"

  # confirm: true
  COMMAND='XX_CONFIRM=false xx "--config \"${CFG}\" ask one"'
  EXPECTED_STDOUT="asked one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: confirm: true with XX_CONFIRM=false"

  # (the question is drawn on stderr)
  COMMAND='XX_TEST_KEYS="n" xx "--config \"${CFG}\" ask one" 2> /dev/null'
  EXPECTED_STDOUT="
    xx info: generating ${A} success - no confirmation to execute

code=10"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: confirm: true answered no"

  # source: true - sourced in the calling shell, in the directory xx was called in
  COMMAND='"${SHELL_BIN}" -c "cd \"${WORK}/other\"; source \"${XXSH}\" --config \"${CFG}\" src arg; echo \"code=\${?} sourced=\${XX_SOURCED} pwd=\$(pwd -P)\""'
  EXPECTED_STDOUT="code=0 sourced=yes-arg pwd=/"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: source: true"

  # errors
  COMMAND='xx "--config nothing.ts tool"'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="xx error: --config: config >${PROJECT}/nothing.ts< doesn't exist (it has to be a file or a directory)"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: missing file"

  COMMAND='xx "--config"'
  EXPECTED_STDOUT="code=1"
  EXPECTED_STDERR="xx error: --config needs a path: xx --config <file or directory> [name] [args]"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --config without a path"

  # nested call: --config is not inherited (xx in the command finds ./xx.cjs of the project)...
  COMMAND='xx "--config \"${CFG}\" nested"'
  EXPECTED_STDOUT="marker of project
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: --config is not inherited by nested xx"

  # ...XX_CONFIG is, it is an env var
  COMMAND='XX_CONFIG="${CFG}" "${SHELL_BIN}" -c "export XX_CONFIG; source \"${XXSH}\" nested; echo \"code=\${?}\""'
  EXPECTED_STDOUT="marker of menu.cjs
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_CONFIG is inherited by nested xx"

  # ...and nested --config overrides it
  COMMAND='XX_CONFIG="${TOOLS}/other.cjs" "${SHELL_BIN}" -c "export XX_CONFIG; source \"${XXSH}\" --config \"${CFG}\" nested; echo \"code=\${?}\""'
  EXPECTED_STDOUT="marker of other.cjs
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: outer --config wins over XX_CONFIG, nested xx sees only XX_CONFIG"
done
