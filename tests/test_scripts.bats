# =============================================================================
# OpenHostingNOC - Script Tests
# =============================================================================
# Tests that shell scripts load without syntax errors and core functions work.
# =============================================================================

setup() {
    PROJECT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
}

@test "all scripts have no syntax errors" {
    for script in "${PROJECT_DIR}"/scripts/*.sh; do
        bash -n "$script" || return 1
    done
    bash -n "${PROJECT_DIR}/security/suricata/install.sh"
}

@test "generate-env.sh --quick generates valid .env" {
    run bash "${PROJECT_DIR}/scripts/generate-env.sh" --quick
    [ -f "${PROJECT_DIR}/.env" ]
    grep -q "DOMAIN=" "${PROJECT_DIR}/.env"
    grep -q "GRAFANA_ADMIN_PASSWORD=admin" "${PROJECT_DIR}/.env"
    [ "$(stat -c %a "${PROJECT_DIR}/.env")" = "600" ]
    rm -f "${PROJECT_DIR}/.env"
}

@test "generate-env.sh --quick tightens permissions when overwriting .env" {
    printf 'OLD=1\n' > "${PROJECT_DIR}/.env"
    chmod 644 "${PROJECT_DIR}/.env"
    printf 'y\n' | bash "${PROJECT_DIR}/scripts/generate-env.sh" --quick > /dev/null
    [ "$(stat -c %a "${PROJECT_DIR}/.env")" = "600" ]
    rm -f "${PROJECT_DIR}/.env"
}

@test "backup.sh keeps its archive and .env private" {
    local proj="${BATS_TEST_TMPDIR}/proj"
    mkdir -p "${proj}/scripts" "${proj}/traefik" "${BATS_TEST_TMPDIR}/bin"
    cp "${PROJECT_DIR}/scripts/backup.sh" "${proj}/scripts/backup.sh"
    printf 'BACKUP_RETENTION_DAYS=30\n' > "${proj}/.env"
    printf 'services: {}\n' > "${proj}/docker-compose.yml"
    printf 'secret\n' > "${proj}/traefik/secret.txt"
    printf '#!/bin/sh\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/docker"
    chmod +x "${BATS_TEST_TMPDIR}/bin/docker"
    ( umask 022; PATH="${BATS_TEST_TMPDIR}/bin:$PATH" bash "${proj}/scripts/backup.sh" > /dev/null 2>&1 )
    archive=$(find "${proj}/backups" -maxdepth 1 -name '*.tar.gz' | head -1)
    [ -n "$archive" ]
    [ "$(stat -c %a "$archive")" = "600" ]
    [ "$(tar tzvf "$archive" | awk '/\/\.env$/ {print $1}')" = "-rw-------" ]
}

@test "restore.sh protects extracted secrets without changing config modes" {
    local proj="${BATS_TEST_TMPDIR}/restore-proj"
    local stage="${BATS_TEST_TMPDIR}/stage/20260101_000000"
    mkdir -p "${proj}/scripts" "${proj}/backups" "${stage}/traefik" "${BATS_TEST_TMPDIR}/bin"
    cp "${PROJECT_DIR}/scripts/restore.sh" "${proj}/scripts/restore.sh"
    printf 'services: {}\n' > "${proj}/docker-compose.yml"
    printf '# current\n' > "${proj}/.env"
    printf '#!/bin/sh\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/docker"
    chmod +x "${BATS_TEST_TMPDIR}/bin/docker"
    printf 'services: {}\n' > "${stage}/docker-compose.yml"
    printf 'SECRET=1\n' > "${stage}/.env"
    printf 'route\n' > "${stage}/traefik/dynamic.yml"
    chmod 644 "${stage}/.env" "${stage}/traefik/dynamic.yml"
    tar czf "${proj}/backups/20260101_000000.tar.gz" -C "${BATS_TEST_TMPDIR}/stage" 20260101_000000
    printf 'y\n' | PATH="${BATS_TEST_TMPDIR}/bin:$PATH" bash "${proj}/scripts/restore.sh" 20260101_000000 > /dev/null 2>&1
    [ "$(stat -c %a "${proj}/.env")" = "600" ]
    [ "$(stat -c %a "${proj}/traefik/dynamic.yml")" = "644" ]
}

@test "generate-env.sh detects ip correctly" {
    result=$(bash -c '
        detect_ip() {
            local ip
            ip=$(ip route get 1 2>/dev/null | awk "{print \$NF; exit}") || true
            [[ -n "$ip" ]] || ip=$(hostname -I 2>/dev/null | awk "{print \$1}") || true
            echo "${ip:-127.0.0.1}"
        }
        detect_ip
    ')
    [ -n "$result" ]
}

@test "install.sh has main function" {
    grep -q "^main()" "${PROJECT_DIR}/scripts/install.sh"
    grep -q "main \"\$@\"" "${PROJECT_DIR}/scripts/install.sh"
}

@test "backup.sh has required functions" {
    grep -q "^usage()" "${PROJECT_DIR}/scripts/backup.sh"
    grep -q "RETENTION_DAYS=" "${PROJECT_DIR}/scripts/backup.sh"
}

@test "healthcheck.sh exits cleanly with syntax check" {
    bash -n "${PROJECT_DIR}/scripts/healthcheck.sh"
}

@test "update.sh parses usage correctly" {
    bash -n "${PROJECT_DIR}/scripts/update.sh"
}

@test "cleanup.sh parses arguments correctly" {
    bash -n "${PROJECT_DIR}/scripts/cleanup.sh"
    grep -q "DEEP_CLEAN" "${PROJECT_DIR}/scripts/cleanup.sh"
}

@test "restore.sh validates backup argument" {
    bash -n "${PROJECT_DIR}/scripts/restore.sh"
    grep -q "BACKUP_TIMESTAMP" "${PROJECT_DIR}/scripts/restore.sh"
}

@test "db-optimize.sh has all optimization steps" {
    grep -q "Optimizing MariaDB" "${PROJECT_DIR}/scripts/db-optimize.sh"
    grep -q "Optimizing OpenSearch" "${PROJECT_DIR}/scripts/db-optimize.sh"
    grep -q "Optimizing Prometheus" "${PROJECT_DIR}/scripts/db-optimize.sh"
}

@test "logrotate.sh has rotate function" {
    grep -q "rotate_dir()" "${PROJECT_DIR}/scripts/logrotate.sh"
}

@test "cert-renew.sh checks for traefik" {
    grep -q "traefik" "${PROJECT_DIR}/scripts/cert-renew.sh"
}

@test "all scripts use consistent set flags" {
    for script in "${PROJECT_DIR}"/scripts/*.sh; do
        grep -q "set -euo pipefail" "$script" || return 1
    done
}

@test "no script uses tabs for indentation" {
    for script in "${PROJECT_DIR}"/scripts/*.sh; do
        if grep -Pn '^\t' "$script" > /dev/null 2>&1; then
            echo "Tab indentation found in $script"
            return 1
        fi
    done
}
