#!/usr/bin/env bats

load '/workspace/target/bats_libs/bats-support/load.bash'
load '/workspace/target/bats_libs/bats-assert/load.bash'

start_with_postgresql() {
  local initial_configuration_done="$1"
  local postgresql_status="$2"
  export ADMINUSER=test-admin NEXUS_DATA_DIR="${BATS_TEST_TMPDIR}"

  # Replace the image's absolute /util.sh include with the startup fixture.
  source() { [[ "$1" == /util.sh ]] || builtin source "$@"; }
  validateDoguLogLevel() { :; }
  renderLoggingConfig() { :; }
  setNexusVmoptionsAndProperties() { :; }
  setPostgresEnvVariables() { :; }
  setNexusProperties() { :; }
  create_truststore.sh() { :; }
  timeout() {
    [[ "$1" == 600 ]] || return 1
    shift
    "$@"
  }

  doguctl() {
    case "$*" in
      'config --global admin_group') echo admins ;;
      'config upgrade_running') echo false ;;
      'config successfulInitialConfiguration') echo "${initial_configuration_done}" ;;
      'state installing') : ;;
      'healthy --wait --timeout 600 postgresql')
        if [[ "${postgresql_status}" == 0 ]]; then
          touch "${NEXUS_DATA_DIR}/postgresql-healthy"
        fi
        return "${postgresql_status}"
        ;;
      *) return 1 ;;
    esac
  }

  first_database_operation() {
    echo "$1"
    [[ -f "${NEXUS_DATA_DIR}/postgresql-healthy" ]] || exit 2
    exit 0
  }
  startNexus() { first_database_operation 'Launching Nexus'; }
  removeLastTemporaryAdminUser() { first_database_operation 'Running startup SQL'; }

  builtin source /workspace/resources/startup.sh
}

@test "startup exits before launching Nexus or running SQL when PostgreSQL is unhealthy" {
  for initial_configuration_done in false true; do
    run start_with_postgresql "${initial_configuration_done}" 1
    assert_failure 1
    assert_output --partial 'PostgreSQL did not become healthy'
    refute_line 'Launching Nexus'
    refute_line 'Running startup SQL'
  done
}

@test "startup waits for PostgreSQL before launching Nexus on first start" {
  run start_with_postgresql false 0
  assert_success
  assert_line 'Launching Nexus'
}

@test "startup waits for PostgreSQL before running SQL on restart" {
  run start_with_postgresql true 0
  assert_success
  assert_line 'Running startup SQL'
}
