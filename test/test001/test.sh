DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx --list

cat <<'EEE' > xx.cjs
module.exports = (setup) => ({
  zeta: { command: `echo z` },
  alpha: { command: `echo a`, description: `this is <% name %> command` },
  "with space": { command: `echo s`, description: `spaced` },
  ...setup,
});
EEE

COMMAND='"${BIN}" --list'
EXPECTED_STDOUT="$(printf '  1 - zeta\n  2 - alpha\tthis is alpha command\n  3 - with space\tspaced')"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list output"

COMMAND='"${BIN}" --list --json | contains "\"name\":\"with space\""'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list --json: name"

COMMAND='"${BIN}" --list --json | contains "\"number\":3"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--list --json: number"
