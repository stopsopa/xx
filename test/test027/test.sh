DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx a b -- c d -- e f: arguments of nested menus
#
# Nested menus: "--" separates arguments of each nested xx, one segment per level
#
#   xx a b -- c d -- e f -- g h
#   level 1: command "a" gets "b"     XX_REST=(c d -- e f -- g h)
#   level 2: command "c" gets "d"     XX_REST=(e f -- g h)
#   level 3: command "e" gets "f"     XX_REST=(g h)
#   level 4: command "g" gets "h"     no XX_REST
#
# Four configs in ${MENUS}: l1.cjs ... l4.cjs. A command which is a submenu ("branch") reports
# what it got and calls xx with the config of the next level, passing XX_REST to it.

MENUS="${WORK}/menus dir"
mkdir -p "${MENUS}"

export XXSH_FOR_TEST="${XXSH}"

# show.sh <label> <number of own args> <own args...> <rest...>
cat <<'EEE' > "${MENUS}/show.sh"
LABEL="${1}"
N="${2}"
shift 2
A=""
R=""
for X in "${@}"; do
  if [[ "${N}" -gt 0 ]]; then
    A="${A}[${X}]"
    N="$((N - 1))"
  else
    R="${R}[${X}]"
  fi
done
echo "${LABEL}: args=${A} rest=${R}"
EEE

cat <<'EEE' > "${MENUS}/l1.cjs"
const xxsh = process.env.XXSH_FOR_TEST;
module.exports = (setup, ctx) => ({
  // branch: the pattern from README.md
  a: {
    command: `
/bin/bash "${ctx.configDir}/show.sh" "L1 a" "\${#}" "\${@}" "\${XX_REST[@]}"
source "${xxsh}" --config "${ctx.configDir}/l2.cjs" "\${XX_REST[@]}"
`,
  },
  // branch which is sourced in the shell of the user, it still needs XX_REST after nested xx ended
  sa: {
    source: true,
    command: `
/bin/bash "${ctx.configDir}/show.sh" "L1 sa" "\${#}" "\${@}" "\${XX_REST[@]}"
source "${xxsh}" --config "${ctx.configDir}/l2.cjs" "\${XX_REST[@]}"
XX_CODE="\${?}"
/bin/bash "${ctx.configDir}/show.sh" "L1 sa after" "\${#}" "\${@}" "\${XX_REST[@]}"
return "\${XX_CODE}"
`,
  },
  // the script is built from the arguments
  ctx: {
    command: `echo 'ctx: args=${JSON.stringify(ctx.args)} rest=${JSON.stringify(ctx.rest)}'`,
  },
  // bash 3.2 (macOS): "\${XX_REST[@]}" of an empty array fails under "set -u", this form doesn't
  strict: {
    command: `
set -eu
/bin/bash "${ctx.configDir}/show.sh" "L1 strict" "\${#}" "\${@}" \${XX_REST[@]+"\${XX_REST[@]}"}
`,
  },
  // leaf which uses the rest itself: literal "--" for the tool it calls
  tool: {
    command: `/bin/bash "${ctx.configDir}/show.sh" "L1 tool" "0" "\${@}" -- "\${XX_REST[@]}"`,
  },
  zzz: { command: `echo "L1 zzz"` },
});
EEE

cat <<'EEE' > "${MENUS}/l2.cjs"
const xxsh = process.env.XXSH_FOR_TEST;
module.exports = (setup, ctx) => ({
  c: {
    command: `
/bin/bash "${ctx.configDir}/show.sh" "L2 c" "\${#}" "\${@}" "\${XX_REST[@]}"
source "${xxsh}" --config "${ctx.configDir}/l3.cjs" "\${XX_REST[@]}"
`,
  },
  sc: {
    source: true,
    command: `
/bin/bash "${ctx.configDir}/show.sh" "L2 sc" "\${#}" "\${@}" "\${XX_REST[@]}"
source "${xxsh}" --config "${ctx.configDir}/l3.cjs" "\${XX_REST[@]}"
`,
  },
  zzz: { command: `echo "L2 zzz"` },
});
EEE

cat <<'EEE' > "${MENUS}/l3.cjs"
const xxsh = process.env.XXSH_FOR_TEST;
module.exports = (setup, ctx) => ({
  e: {
    command: `
/bin/bash "${ctx.configDir}/show.sh" "L3 e" "\${#}" "\${@}" "\${XX_REST[@]}"
source "${xxsh}" --config "${ctx.configDir}/l4.cjs" "\${XX_REST[@]}"
`,
  },
  // leaves
  leaf: { command: `/bin/bash "${ctx.configDir}/show.sh" "L3 leaf" "\${#}" "\${@}" "\${XX_REST[@]}"` },
  code: { command: `exit "\${1}"` },
  stdin: { command: `echo "L3 stdin: \$(cat)"` },
  sleaf: { source: true, command: `XX_SOURCED="L3-\${1}-\${XX_REST[*]}"` },
  zzz: { command: `echo "L3 zzz"` },
});
EEE

cat <<'EEE' > "${MENUS}/l4.cjs"
module.exports = (setup, ctx) => ({
  g: { command: `/bin/bash "${ctx.configDir}/show.sh" "L4 g" "\${#}" "\${@}" "\${XX_REST[@]}"` },
  zzz: { command: `echo "L4 zzz"` },
});
EEE

CFG="${MENUS}/l1.cjs"

# ---- the binary alone -------------------------------------------------------------------------

# the same directory = the same file for every generated script of this test, --gen prints its path
GENERATED="$("${BIN}" --config "${CFG}" zzz)" || fail "path of the generated script"

# without "--" the script is exactly the script of the command
COMMAND='"${BIN}" --config "${CFG}" --gen zzz one two'
EXPECTED_STDOUT="xx: script generated >${GENERATED}<, content:
echo \"L1 zzz\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen without --: no XX_REST in the script"

COMMAND='cat "$("${BIN}" --config "${CFG}" zzz one two)"'
EXPECTED_STDOUT="echo \"L1 zzz\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "without -- the generated script is untouched"

# with "--": one line at the top, split on the FIRST "--" only, every word quoted
COMMAND='cat "$("${BIN}" --config "${CFG}" zzz one -- c "d d" -- e "it'\''s" "\$HOME" "*" -x)"'
EXPECTED_STDOUT="XX_REST=('c' 'd d' '--' 'e' 'it'\\''s' '\$HOME' '*' '-x')
echo \"L1 zzz\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "generated script with --"

COMMAND='"${BIN}" --config "${CFG}" --gen zzz one -- c "d d" -- e'
EXPECTED_STDOUT="xx: script generated >${GENERATED}<, content:
XX_REST=('c' 'd d' '--' 'e')
echo \"L1 zzz\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--gen shows XX_REST"

COMMAND='cat "$("${BIN}" --config "${CFG}" zzz --)"'
EXPECTED_STDOUT="XX_REST=()
echo \"L1 zzz\""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "nothing after --: empty XX_REST"

# ctx.args are own arguments only, ctx.rest is always an array
COMMAND='"${BIN}" --config "${CFG}" --gen ctx a "b c" -- d -- e'
EXPECTED_STDOUT="xx: script generated >${GENERATED}<, content:
XX_REST=('d' '--' 'e')
echo 'ctx: args=[\"a\",\"b c\"] rest=[\"d\",\"--\",\"e\"]'"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "ctx.args and ctx.rest"

COMMAND='"${BIN}" --config "${CFG}" --gen ctx a'
EXPECTED_STDOUT="xx: script generated >${GENERATED}<, content:
echo 'ctx: args=[\"a\"] rest=[]'"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "ctx.rest without --"

COMMAND='"${BIN}" --config "${CFG}" --gen ctx --'
EXPECTED_STDOUT="xx: script generated >${GENERATED}<, content:
XX_REST=()
echo 'ctx: args=[] rest=[]'"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "ctx.rest with -- only"

# --list ignores it
LIST="  1 - a
  2 - sa
  3 - ctx
  4 - strict
  5 - tool
  6 - zzz"

COMMAND='"${BIN}" --config "${CFG}" --list'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list"

COMMAND='"${BIN}" --config "${CFG}" --list -- x'
EXPECTED_STDOUT="${LIST}"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list with --"

# the way described for AI agents: the binary generates, the script gets only its own arguments
COMMAND='"${BIN}" --config "${CFG}" a b -- c d -- e f -- g h > "${WORK}/agent.txt"'
EXPECTED_STDOUT=""
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "agent way: exit code"

FILE="$(cat "${WORK}/agent.txt")"

COMMAND='/bin/bash "${FILE}" b'
EXPECTED_STDOUT="L1 a: args=[b] rest=[c][d][--][e][f][--][g][h]
L2 c: args=[d] rest=[e][f][--][g][h]
L3 e: args=[f] rest=[g][h]
L4 g: args=[h] rest="
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "agent way: 4 levels"

COMMAND='"${BIN}" --help | contains "xx a b -- c d -- e f"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--help describes nested menus"

# ---- through xx.sh, in bash and zsh -----------------------------------------------------------

for SHELL_BIN in /bin/bash zsh; do
  # xx <args...>     every argument reaches xx exactly as given here
  xx() {
    "${SHELL_BIN}" -c 'source "${0}" "${@}"; echo "code=${?}"' "${XXSH}" --config "${CFG}" "${@}"
  }

  # the same with the menu: what the menu draws (stderr) is dropped
  xxmenu() {
    "${SHELL_BIN}" -c 'source "${0}" "${@}"; echo "code=${?}"' "${XXSH}" --config "${CFG}" "${@}" 2> /dev/null
  }

  # 4 levels, every level gets its own segment
  COMMAND='xx a b -- c d -- e f -- g h'
  EXPECTED_STDOUT="L1 a: args=[b] rest=[c][d][--][e][f][--][g][h]
L2 c: args=[d] rest=[e][f][--][g][h]
L3 e: args=[f] rest=[g][h]
L4 g: args=[h] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: 4 levels"

  # 3 levels, more arguments on one level, none on another
  COMMAND='xx a x y -- c -- leaf z'
  EXPECTED_STDOUT="L1 a: args=[x][y] rest=[c][--][leaf][z]
L2 c: args= rest=[leaf][z]
L3 leaf: args=[z] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: 3 levels"

  # what is left after the last level is simply not used
  COMMAND='xx a -- c -- leaf z -- not used'
  EXPECTED_STDOUT="L1 a: args= rest=[c][--][leaf][z][--][not][used]
L2 c: args= rest=[leaf][z][--][not][used]
L3 leaf: args=[z] rest=[not][used]
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: rest on the last level"

  # arguments survive all levels untouched
  COMMAND='xx a "two words" -- c "it'\''s" "\$HOME" -- leaf "*" -x "\"q\"" "a
b" ""'
  EXPECTED_STDOUT="L1 a: args=[two words] rest=[c][it's][\$HOME][--][leaf][*][-x][\"q\"][a
b][]
L2 c: args=[it's][\$HOME] rest=[leaf][*][-x][\"q\"][a
b][]
L3 leaf: args=[*][-x][\"q\"][a
b][] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: spaces, quotes, \$, *, leading dash, new line, empty argument"

  # number instead of name works on every level (l1: a=1, l2: c=1, l3: leaf=2)
  COMMAND='xx 1 -- 1 -- 2 z'
  EXPECTED_STDOUT="L1 a: args= rest=[1][--][2][z]
L2 c: args= rest=[2][z]
L3 leaf: args=[z] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: numbers"

  # empty segment = menu on that level. XX_TEST_KEYS is seen by every level, only the one
  # which opens the menu uses it
  COMMAND='XX_TEST_KEYS="a,enter" xxmenu -- c d -- leaf z'
  EXPECTED_STDOUT="L1 a: args= rest=[c][d][--][leaf][z]
L2 c: args=[d] rest=[leaf][z]
L3 leaf: args=[z] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: menu on level 1"

  COMMAND='XX_TEST_KEYS="c,enter" xxmenu a b -- -- leaf z'
  EXPECTED_STDOUT="L1 a: args=[b] rest=[--][leaf][z]
L2 c: args= rest=[leaf][z]
L3 leaf: args=[z] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: menu on level 2"

  COMMAND='XX_TEST_KEYS="leaf,enter" xxmenu a b -- c d --'
  EXPECTED_STDOUT="L1 a: args=[b] rest=[c][d][--]
L2 c: args=[d] rest=
L3 leaf: args= rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: menu on level 3"

  # "xx a b --" is the same as "xx a b": the next level shows its menu (Esc = 130, travels back)
  COMMAND='XX_TEST_KEYS="esc" xxmenu a b --'
  EXPECTED_STDOUT="L1 a: args=[b] rest=
code=130"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: nothing after --"

  COMMAND='XX_TEST_KEYS="esc" xxmenu a b'
  EXPECTED_STDOUT="L1 a: args=[b] rest=
code=130"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: no -- at all"

  # exit code of the leaf travels back through all levels, also "not found" of a nested level
  COMMAND='xx a -- c -- code 7'
  EXPECTED_STDOUT="L1 a: args= rest=[c][--][code][7]
L2 c: args= rest=[code][7]
code=7"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: exit code of the leaf"

  COMMAND='xx a -- nope'
  EXPECTED_STDOUT="L1 a: args= rest=[nope]
code=1"
  EXPECTED_STDERR="xx error: function >nope< not defined in >${MENUS}/l2.cjs<"
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: unknown command on level 2"

  # stdin reaches the leaf
  COMMAND='echo "piped data" | xx a -- c -- stdin'
  EXPECTED_STDOUT="L1 a: args= rest=[c][--][stdin]
L2 c: args= rest=[stdin]
L3 stdin: piped data
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: stdin through 3 levels"

  # bash 3.2 + set -u: the safe form works with no "--", with empty and with not empty rest
  COMMAND='xx strict x'
  EXPECTED_STDOUT="L1 strict: args=[x] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: set -u without --"

  COMMAND='xx strict x --'
  EXPECTED_STDOUT="L1 strict: args=[x] rest=
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: set -u with empty rest"

  COMMAND='xx strict x -- y "z z"'
  EXPECTED_STDOUT="L1 strict: args=[x] rest=[y][z z]
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: set -u with rest"

  # a leaf can use the rest itself, e.g. to pass literal "--" to a tool
  COMMAND='xx tool build -- --watch'
  EXPECTED_STDOUT="L1 tool: args= rest=[build][--][--watch]
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: literal -- for a tool"

  # source: true on every level: sourced branches keep their own XX_REST after nested xx ended,
  # the leaf changes the shell of the user, and XX_REST of the user is what it was before
  INNER='XX_REST=(mine); source "${0}" "${@}"; echo "code=${?} sourced=${XX_SOURCED} mine=${XX_REST[*]}"'

  COMMAND='"${SHELL_BIN}" -c "${INNER}" "${XXSH}" --config "${CFG}" sa b -- sc d -- sleaf f -- g h'
  EXPECTED_STDOUT="L1 sa: args=[b] rest=[sc][d][--][sleaf][f][--][g][h]
L2 sc: args=[d] rest=[sleaf][f][--][g][h]
L1 sa after: args=[b] rest=[sc][d][--][sleaf][f][--][g][h]
code=0 sourced=L3-f-g h mine=mine"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: source: true on 3 levels"

  # nothing is left behind when the user had no XX_REST
  INNER='source "${0}" "${@}"; echo "code=${?} left=${XX_REST[*]-nothing}"'

  COMMAND='"${SHELL_BIN}" -c "${INNER}" "${XXSH}" --config "${CFG}" sa -- c -- leaf z'
  EXPECTED_STDOUT="L1 sa: args= rest=[c][--][leaf][z]
L2 c: args= rest=[leaf][z]
L3 leaf: args=[z] rest=
L1 sa after: args= rest=[c][--][leaf][z]
code=0 left=nothing"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: XX_REST doesn't stay in the shell"

  # a sourced command called without "--" never sees XX_REST of somebody else
  # (level 2 gets nothing, so it opens its menu: Esc, otherwise it waits for a key in a real terminal)
  INNER='XX_REST=(mine); source "${0}" "${@}"; echo "code=${?}"'

  COMMAND='XX_TEST_KEYS="esc" "${SHELL_BIN}" -c "${INNER}" "${XXSH}" --config "${CFG}" sa b 2> /dev/null | head -n 1'
  EXPECTED_STDOUT="L1 sa: args=[b] rest="
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${SHELL_BIN}: sourced command without --"
done
