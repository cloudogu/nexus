#! /bin/bash
# Bind an unbound BATS variables that fail all tests when combined with 'set -o nounset'
export BATS_TEST_START_TIME="0"
export BATSLIB_FILE_PATH_REM=""
export BATSLIB_FILE_PATH_ADD=""

load '/workspace/target/bats_libs/bats-support/load.bash'
load '/workspace/target/bats_libs/bats-assert/load.bash'
load '/workspace/target/bats_libs/bats-mock/load.bash'
load '/workspace/target/bats_libs/bats-file/load.bash'

# util.sh calls 'doguctl random' twice while it is sourced (ADMINUSER and ADMINPW), so the calls
# made by the function under test start at index 3.
SOURCE_CALLS=2

setup() {
  export NEXUS_WORKDIR=/workspace

  doguctl="$(mock_create)"
  export doguctl
  ln -s "${doguctl}" "${BATS_TMPDIR}/doguctl"

  curl="$(mock_create)"
  export curl
  ln -s "${curl}" "${BATS_TMPDIR}/curl"

  export PATH="${BATS_TMPDIR}:${PATH}"
}

teardown() {
  unset NEXUS_WORKDIR
  rm "${BATS_TMPDIR}/doguctl"
  rm "${BATS_TMPDIR}/curl"
  rm -f "${BATS_TMPDIR}/uploaded.lic"
}

@test "encryptSecretEncryptionKey should do nothing if the key is already encrypted" {
  source /workspace/resources/util.sh

  mock_set_output "${doguctl}" "encrypted-value" $((SOURCE_CALLS + 1))
  # reading it with -e succeeds, so it is already encrypted
  mock_set_status "${doguctl}" 0 $((SOURCE_CALLS + 2))

  run encryptSecretEncryptionKey

  assert_success
  assert_equal "$(mock_get_call_args "${doguctl}" "$((SOURCE_CALLS + 2))")" "config -e secret_encryption/key"
  assert_equal "$(mock_get_call_num "${doguctl}")" "$((SOURCE_CALLS + 2))"
}

@test "encryptSecretEncryptionKey should re-encrypt a plain text key with its value unchanged" {
  source /workspace/resources/util.sh

  mock_set_output "${doguctl}" "plain-text-value" $((SOURCE_CALLS + 1))
  # reading it with -e fails, so the stored value is still plain text
  mock_set_status "${doguctl}" 1 $((SOURCE_CALLS + 2))
  mock_set_status "${doguctl}" 0 $((SOURCE_CALLS + 3))

  run encryptSecretEncryptionKey

  assert_success
  assert_equal "$(mock_get_call_args "${doguctl}" "$((SOURCE_CALLS + 3))")" "config -e secret_encryption/key plain-text-value"
  assert_line " - secret_encryption/key is now stored encrypted"
}
# Side effect for the curl mock: keep a copy of the uploaded file, because installLicense deletes it afterwards.
CAPTURE_UPLOAD='for arg in "$@"; do if [[ "${arg}" == @* ]]; then cp "${arg#@}" "${BATS_TMPDIR}/uploaded.lic"; fi; done'

@test "installLicense should do nothing if no license is configured" {
  source /workspace/resources/util.sh

  mock_set_status "${doguctl}" 1 $((SOURCE_CALLS + 1))

  run installLicense

  assert_success
  assert_line "No Nexus license configured, skipping license installation"
  assert_equal "$(mock_get_call_args "${doguctl}" "$((SOURCE_CALLS + 1))")" "config license"
  assert_equal "$(mock_get_call_num "${curl}")" "0"
}

@test "installLicense should upload the decoded license file" {
  source /workspace/resources/util.sh

  # binary content with a NUL byte, like a real .lic file
  printf 'lic\0binary\n' >"${BATS_TMPDIR}/expected.lic"
  mock_set_output "${doguctl}" "$(base64 -w0 "${BATS_TMPDIR}/expected.lic")" $((SOURCE_CALLS + 2))
  mock_set_output "${curl}" "200"
  mock_set_side_effect "${curl}" "${CAPTURE_UPLOAD}"

  run installLicense

  assert_success
  assert_line " - Nexus license installed"
  assert_equal "$(mock_get_call_num "${curl}")" "1"
  assert_equal "$(sha256sum <"${BATS_TMPDIR}/uploaded.lic")" "$(sha256sum <"${BATS_TMPDIR}/expected.lic")"
  local curlArgs
  curlArgs="$(mock_get_call_args "${curl}" 1)"
  assert [ "${curlArgs}" != "${curlArgs/Content-Type: application\/octet-stream/}" ]
  assert [ "${curlArgs}" != "${curlArgs/http:\/\/localhost:8081\/nexus\/service\/rest\/v1\/system\/license/}" ]
  rm "${BATS_TMPDIR}/expected.lic"
}

@test "installLicense should warn and not upload if the license decodes to nothing" {
  source /workspace/resources/util.sh

  mock_set_output "${doguctl}" "" $((SOURCE_CALLS + 2))

  run installLicense

  assert_success
  assert_line "WARNING: the config key 'license' could not be decoded into a license file, skipping license installation"
  assert_equal "$(mock_get_call_num "${curl}")" "0"
}

@test "installLicense should warn but not fail if Nexus rejects the license" {
  source /workspace/resources/util.sh

  mock_set_output "${doguctl}" "$(printf 'invalid license' | base64 -w0)" $((SOURCE_CALLS + 2))
  mock_set_output "${curl}" "400"

  run installLicense

  assert_success
  assert_line --partial "WARNING: installing the Nexus license failed with HTTP status 400"
}
