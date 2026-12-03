DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# python3 test/test018/terminal.py zsh "$(command -v zsh)" xx.sh
# (Ctrl+C, arrows, Enter and Esc typed into a real interactive terminal, in every shell found)

cat <<'EEE' > xx.cjs
module.exports = () => ({
  slow: {
    command: `
set -e
echo slow-started
sleep 30
echo slow-finished
`,
    confirm: false,
    source: true,
  },
  second: { command: `echo picked-second`, confirm: false },
});
EEE

# Every shell gets its own pseudo terminal, all of them run at the same time
# start <name> <bash|zsh> <path to shell binary>
NAMES=()
#
# Every shell also gets its own directory with a copy of the config. Without .git the generated
# script is one file per directory: in a shared directory one shell deletes / rewrites the script
# the other one is just about to source (it then sources an empty file and nothing happens).
start() {
  NAMES+=("${1}")
  mkdir "${WORK}/dir-${1}"
  cp "${WORK}/project/xx.cjs" "${WORK}/dir-${1}/xx.cjs"
  (cd "${WORK}/dir-${1}" && python3 "${DIR}/terminal.py" "${2}" "${3}" "${XXSH}" > "${WORK}/${1}.out") &
}

# transcript <name>: everything the terminal of that shell showed
transcript() {
  cat "${WORK}/${1}.out"
}

# errexit <name>: options of the shell ($-) printed after Ctrl+C in the sourced script with "set -e".
# Prints "off" when they were printed and have no "e" among them, otherwise what was found
errexit() {
  local OUT
  OUT="$(transcript "${1}")"

  local OPTS="${OUT##*OPTS=}"
  OPTS="${OPTS%%[^a-zA-Z0-9]*}"
  if [[ -z "${OPTS}" || "${OPTS}" == *e* ]]; then
    echo "'set -e' of the script leaked to the shell, shell options >${OPTS}<"
  else
    echo "off"
  fi
}

# after_last_menu <name>: what the terminal showed after the last menu was drawn
after_last_menu() {
  local OUT
  OUT="$(transcript "${1}")"

  printf '%s\n' "${OUT##*navigate}"
}

# escape sequence which shows the cursor
CURSOR_ON=$'\033[?25h'

# check <name>
check() {
  local NAME="${1}"

  COMMAND='transcript "${NAME}" | contains "slow-started"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: sourced script started"

  COMMAND='transcript "${NAME}" | lacks "slow-finished"'
  EXPECTED_STDOUT="lacks"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: Ctrl+C stops sourced script"

  COMMAND='transcript "${NAME}" | contains "ALIVE1"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: shell is alive after Ctrl+C in sourced script and failing command after it"

  COMMAND='errexit "${NAME}"'
  EXPECTED_STDOUT="off"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: 'set -e' of the script didn't leak to the shell"

  COMMAND='transcript "${NAME}" | contains "picked-second"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: arrow down and Enter in real terminal"

  COMMAND='transcript "${NAME}" | contains "CODE=130"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: Ctrl+C in the menu returns 130"

  COMMAND='transcript "${NAME}" | contains "ALIVE2"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: shell is alive after Ctrl+C in the menu"

  COMMAND='transcript "${NAME}" | contains "ESCCODE=130"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: lone Esc in the menu returns 130"

  COMMAND='transcript "${NAME}" | contains "ESCFILTER=130"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: Esc with a filter typed in returns 130"

  COMMAND='after_last_menu "${NAME}" | contains "${CURSOR_ON}"'
  EXPECTED_STDOUT="contains"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${NAME}: cursor restored after the menu"
}

start "bash-system" bash /bin/bash

# macOS: /bin/bash is 3.2, check modern bash too if installed
for MODERN_BASH in /opt/homebrew/bin/bash /usr/local/bin/bash; do
  if [[ -x "${MODERN_BASH}" ]]; then
    start "bash-$(basename "$(dirname "$(dirname "${MODERN_BASH}")")")" bash "${MODERN_BASH}"
  fi
done

start "zsh" zsh "$(command -v zsh)"

wait

for NAME in "${NAMES[@]}"; do
  check "${NAME}"
done
