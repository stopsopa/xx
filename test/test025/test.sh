DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "${DIR}/../../bash/test.sh" "${0}"
source "${DIR}/../_lib.sh"

# xx --update: both files (xx.sh and the binary) replaced in one go, from a release.
# Releases are faked in a local directory (XX_RELEASES), with the same layout github has:
#   <dir>/latest                    tag of the latest release (github: redirect)
#   <dir>/download/<tag>/<file>

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) ASSET="xx-darwin-arm64" ;;
  Linux-x86_64) ASSET="xx-linux-x64" ;;
  Linux-aarch64 | Linux-arm64) ASSET="xx-linux-arm64" ;;
  *)
    # the library needs at least one test to report a success
    COMMAND='echo "skipped: no released binaries for $(uname -s)-$(uname -m)"'
    EXPECTED_STDOUT="skipped: no released binaries for $(uname -s)-$(uname -m)"
    EXPECTED_STDERR=""
    EXPECTED_CODE="0"
    test "skipped: no released binaries for this system"
    exit 0
    ;;
esac

# --update refuses to touch local build (version "dev"), binaries with real versions are needed.
# build_version <version> <output>
build_version() {
  local BUILT="${ROOT}/target/release/xx"
  if [[ -n "${TARGET}" ]]; then
    XX_VERSION="${1}" HOME="${REAL_HOME}" cargo build --release --target "${TARGET}" --manifest-path "${ROOT}/Cargo.toml" > "${WORK}/cargo.log" 2>&1
    BUILT="${ROOT}/target/${TARGET}/release/xx"
  else
    XX_VERSION="${1}" HOME="${REAL_HOME}" cargo build --release --manifest-path "${ROOT}/Cargo.toml" > "${WORK}/cargo.log" 2>&1
  fi
  if [[ "${?}" != "0" ]]; then
    cat "${WORK}/cargo.log"
    fail "cargo build of version >${1}< failed"
  fi
  cp "${BUILT}" "${2}"
}

sha256() {
  if command -v sha256sum > /dev/null 2>&1; then
    sha256sum "${@}"
  else
    shasum -a 256 "${@}"
  fi
}

# release <directory of releases> <tag> <binary>
release() {
  local TARGET_DIR="${1}/download/${2}"
  mkdir -p "${TARGET_DIR}"
  cp "${3}" "${TARGET_DIR}/${ASSET}"
  /bin/bash "${ROOT}/bash/embed.sh" "${2}" "${TARGET_DIR}/xx.sh" "${TARGET_DIR}/${ASSET}" 2> /dev/null || fail "bash/embed.sh failed for >${2}<"
  (cd "${TARGET_DIR}" && sha256 "${ASSET}" xx.sh > SHA256SUMS.txt)
}

build_version v9.9.8 "${WORK}/bin-v9.9.8"

COMMAND='"${WORK}/bin-v9.9.8" --version'
EXPECTED_STDOUT="xx v9.9.8"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "version of the binary built for the test: v9.9.8"

build_version v9.9.9 "${WORK}/bin-v9.9.9"

COMMAND='"${WORK}/bin-v9.9.9" --version'
EXPECTED_STDOUT="xx v9.9.9"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "version of the binary built for the test: v9.9.9"

REL="${WORK}/releases"
release "${REL}" v9.9.8 "${WORK}/bin-v9.9.8"
release "${REL}" v9.9.9 "${WORK}/bin-v9.9.9"
echo "v9.9.9" > "${REL}/latest"

# installed: v9.9.8, the way README.md says
mkdir "${HOME}/.xx" || fail "mkdir ~/.xx"
cp "${REL}/download/v9.9.8/${ASSET}" "${HOME}/.xx/xx-bin"
cp "${REL}/download/v9.9.8/xx.sh" "${HOME}/.xx/xx.sh"
chmod 755 "${HOME}/.xx/xx-bin"
chmod 600 "${HOME}/.xx/xx.sh"

export XX_BIN="~/.xx/xx-bin"
export XX_RELEASES="${REL}"

echo 'module.exports = () => ({ one: { command: `echo executed-one`, confirm: false } });' > xx.cjs

# xx <shell> <args...>
# "code=..." is the exit code of the sourced xx.sh, stderr is not redirected
xx() {
  local SHELL_BIN="${1}"
  shift
  "${SHELL_BIN}" -c "source ~/.xx/xx.sh ${*}; echo \"code=\${?}\""
}

# what xx prints on stdout before it asks / downloads
FILES_TO_REPLACE="files to replace:
  ${HOME}/.xx/xx.sh
  ${HOME}/.xx/xx-bin"

# installed <tag> <label>
installed() {
  INSTALLED_TAG="${1}"

  COMMAND='cmp "${HOME}/.xx/xx-bin" "${REL}/download/${INSTALLED_TAG}/${ASSET}"'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: binary is the one from ${1}"

  COMMAND='cmp "${HOME}/.xx/xx.sh" "${REL}/download/${INSTALLED_TAG}/xx.sh"'
  EXPECTED_STDOUT=""
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: xx.sh is the one from ${1}"

  COMMAND='ls -A "${HOME}/.xx" | sort | tr "\n" " "'
  EXPECTED_STDOUT="xx-bin xx.sh "
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: no other files left in the directory"

  COMMAND='xx /bin/bash --version'
  EXPECTED_STDOUT="xx.sh ${1}
xx ${1}
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: xx --version in bash"

  COMMAND='xx zsh --version'
  EXPECTED_STDOUT="xx.sh ${1}
xx ${1}
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: xx --version in zsh"

  COMMAND='xx zsh one'
  EXPECTED_STDOUT="executed-one
code=0"
  EXPECTED_STDERR=""
  EXPECTED_CODE="0"
  test "${2}: commands work"
}

installed v9.9.8 "before"

# --check: only information
COMMAND='xx /bin/bash --update --check'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9
to install it: xx --update
code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "--update --check"

installed v9.9.8 "after --check"

# answer "no" (the question is drawn on stderr)
COMMAND='XX_TEST_KEYS="n" xx /bin/bash --update 2> /dev/null'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9
${FILES_TO_REPLACE}
nothing changed
code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "answer no"

installed v9.9.8 "after answer no"

# release with broken download: checksum doesn't match
# (the error has checksums in it: only the fragment is compared)
BAD="${WORK}/releases-bad-checksum"
cp -R "${REL}" "${BAD}"
echo "x" >> "${BAD}/download/v9.9.9/${ASSET}"

COMMAND='XX_RELEASES="${BAD}" XX_CONFIRM=false xx /bin/bash --update 2>&1 > /dev/null | contains "xx error: checksum of downloaded >${ASSET}< doesn'"'"'t match"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "broken download"

COMMAND='XX_RELEASES="${BAD}" XX_CONFIRM=false xx /bin/bash --update 2> /dev/null'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9
${FILES_TO_REPLACE}
code=1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "broken download: exit code"

installed v9.9.8 "after broken download"

# release where checksums are fine, but xx.sh was built for other binary: caught by the test of the pair
# (the error has names of temporary files and md5 in it: only the fragment is compared)
BAD="${WORK}/releases-bad-pair"
cp -R "${REL}" "${BAD}"
cp "${REL}/download/v9.9.8/xx.sh" "${BAD}/download/v9.9.9/xx.sh"
(cd "${BAD}/download/v9.9.9" && sha256 "${ASSET}" xx.sh > SHA256SUMS.txt)

COMMAND='XX_RELEASES="${BAD}" XX_CONFIRM=false xx /bin/bash --update 2>&1 > /dev/null | contains "xx error: downloaded files don'"'"'t work together, nothing was changed"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "files of the release don't match each other"

COMMAND='XX_RELEASES="${BAD}" XX_CONFIRM=false xx /bin/bash --update 2> /dev/null'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9
${FILES_TO_REPLACE}
code=1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "files of the release don't match each other: exit code"

installed v9.9.8 "after release with not matching files"

# release which doesn't exist
# (the message of the system is cut off: "... No such file or directory (os error 2)")
COMMAND='XX_CONFIRM=false xx /bin/bash --update v1.2.3 2>&1 > /dev/null | contains "  is >v1.2.3< a published release with all files? see ${REL}"'
EXPECTED_STDOUT="contains"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not existing release"

COMMAND='XX_CONFIRM=false xx /bin/bash --update v1.2.3 2> /dev/null'
EXPECTED_STDOUT="installed: v9.9.8
requested: v1.2.3
${FILES_TO_REPLACE}
code=1"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "not existing release: exit code"

installed v9.9.8 "after not existing release"

# the update, from bash, confirmed with Enter
# It can be executed only once: stdout is compared here, stderr goes to the file for the next test
COMMAND='XX_TEST_KEYS="enter" xx /bin/bash --update 2> "${WORK}/update.stderr"'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9
${FILES_TO_REPLACE}
xx updated: v9.9.8 -> v9.9.9
code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "update"

# stderr of the update, without the line of the question (it is redrawn, with escape codes)
COMMAND='grep -v "Update xx?" "${WORK}/update.stderr"'
EXPECTED_STDOUT="  downloading ${REL}/download/v9.9.9/SHA256SUMS.txt
  downloading ${REL}/download/v9.9.9/${ASSET}
  checksum ok: ${ASSET}
  downloading ${REL}/download/v9.9.9/xx.sh
  checksum ok: xx.sh
  test ok: downloaded xx.sh works with downloaded binary
  test ok: installed xx.sh works with installed binary"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "update: pair tested after replacing"

installed v9.9.9 "after update"

# GNU stat first: on Linux "stat -f" means "filesystem" and prints something else
COMMAND='stat -c "%a" "${HOME}/.xx/xx.sh" 2> /dev/null || stat -f "%Lp" "${HOME}/.xx/xx.sh"'
EXPECTED_STDOUT="600"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "xx.sh keeps its permissions"

# nothing to do
COMMAND='xx zsh --update'
EXPECTED_STDOUT="installed: v9.9.9
latest: v9.9.9
xx is up to date
code=0"
EXPECTED_STDERR=""
EXPECTED_CODE="0"
test "up to date"

# given release, also older one, this time from zsh (the wrapper finds its own path differently)
COMMAND='XX_CONFIRM=false xx zsh --update v9.9.8'
EXPECTED_STDOUT="installed: v9.9.9
requested: v9.9.8
${FILES_TO_REPLACE}
xx updated: v9.9.9 -> v9.9.8
code=0"
EXPECTED_STDERR="  downloading ${REL}/download/v9.9.8/SHA256SUMS.txt
  downloading ${REL}/download/v9.9.8/${ASSET}
  checksum ok: ${ASSET}
  downloading ${REL}/download/v9.9.8/xx.sh
  checksum ok: xx.sh
  test ok: downloaded xx.sh works with downloaded binary
  test ok: installed xx.sh works with installed binary"
EXPECTED_CODE="0"
test "downgrade"

installed v9.9.8 "after downgrade"

# the binary alone doesn't know where xx.sh is
COMMAND='XX_CONFIRM=false "${HOME}/.xx/xx-bin" --update'
EXPECTED_STDOUT="installed: v9.9.8
latest: v9.9.9"
EXPECTED_STDERR="xx error: path of xx.sh is not known: --update has to be called through xx.sh (xx --update), not by executing the binary directly"
EXPECTED_CODE="1"
test "binary executed directly"

installed v9.9.8 "after executing the binary directly"

# local build is not a release
COMMAND='XX_BIN="${BIN}" /bin/bash -c "source \"${XXSH}\" --update; echo \"code=\${?}\""'
EXPECTED_STDOUT="code=1"
EXPECTED_STDERR="xx error: this binary is a local build (version >dev<), not a release, there is nothing to update.
  Releases: https://github.com/stopsopa/xx/releases"
EXPECTED_CODE="0"
test "local build"
