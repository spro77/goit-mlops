#!/usr/bin/env bash
# Checks and prepares the environment: Docker, Docker Compose V2, Python >= 3.13,
# pip, torch, torchvision, pillow. Safe to run repeatedly: whatever is already
# in place is left alone. Everything is logged to install.log.
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_FILE="$PROJECT_DIR/install.log"
VENV_DIR="$PROJECT_DIR/.venv"
REQUIREMENTS="$PROJECT_DIR/requirements.txt"
MISSING=0

log()  { printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" | tee -a "$LOG_FILE"; }
ok()   { log "OK" "$1"; }
info() { log "INFO" "$1"; }
fail() { log "MISSING" "$1"; MISSING=$((MISSING + 1)); }

check_docker() {
    if ! command -v docker >/dev/null 2>&1; then
        fail "Docker not found"
        case "$(uname -s)" in
            Darwin) info "Install Docker Desktop: brew install --cask docker" ;;
            *)      info "Install Docker Engine: https://docs.docker.com/engine/install/" ;;
        esac
        return
    fi
    ok "$(docker --version)"
    docker info >/dev/null 2>&1 || info "Docker daemon is not running: start it before building images"
}

check_compose() {
    local version
    if version="$(docker compose version 2>/dev/null)"; then
        ok "$version"
    else
        fail "Docker Compose V2 not found ('docker compose version' failed)"
        info "Docker Desktop includes it; on Linux: sudo apt-get install docker-compose-plugin"
    fi
}

# Prints the first interpreter that is Python >= 3.13. 3.13 itself is preferred,
# because the pinned torch version has no wheels for newer releases.
find_python() {
    local candidate
    for candidate in python3.13 python3 "$HOME"/.pyenv/versions/3.13*/bin/python3; do
        if "$candidate" -c 'import sys; sys.exit(sys.version_info < (3, 13))' >/dev/null 2>&1; then
            command -v "$candidate"
            return 0
        fi
    done
    return 1
}

check_python() {
    if ! PYTHON="$(find_python)"; then
        fail "Python >= 3.13 not found"
        case "$(uname -s)" in
            Darwin) info "Install it: brew install python@3.13" ;;
            *)      info "Install it: https://www.python.org/downloads/ (or 'uv python install 3.13')" ;;
        esac
        return 1
    fi
    ok "$("$PYTHON" --version) ($PYTHON)"
}

# A virtual environment keeps the system Python clean and also works where
# system-wide pip installs are blocked (PEP 668: Homebrew, Debian, Ubuntu).
check_venv() {
    if [ -x "$VENV_DIR/bin/python3" ] &&
        "$VENV_DIR/bin/python3" -c 'import sys; sys.exit(sys.version_info < (3, 13))' 2>/dev/null; then
        ok "Virtual environment exists: $VENV_DIR"
    else
        info "Creating virtual environment: $VENV_DIR"
        if ! "$PYTHON" -m venv --clear "$VENV_DIR" >>"$LOG_FILE" 2>&1; then
            fail "Could not create the virtual environment (Debian/Ubuntu: sudo apt-get install python3-venv)"
            return 1
        fi
        ok "Virtual environment created"
    fi
    VENV_PYTHON="$VENV_DIR/bin/python3"
}

check_pip() {
    "$VENV_PYTHON" -m pip --version >/dev/null 2>&1 ||
        "$VENV_PYTHON" -m ensurepip --upgrade >>"$LOG_FILE" 2>&1
    if ! "$VENV_PYTHON" -m pip --version >/dev/null 2>&1; then
        fail "pip not found and could not be installed"
        return 1
    fi
    ok "$("$VENV_PYTHON" -m pip --version)"
}

# Prints the installed version of a package, fails if it cannot be imported.
installed_version() {
    "$VENV_PYTHON" -c "import $1; print($1.__version__)" 2>/dev/null
}

check_package() {
    local package="$1" module="$2" pinned version
    pinned="$(grep -E "^${package}==" "$REQUIREMENTS" | cut -d= -f3)"

    version="$(installed_version "$module")"
    # torch reports a local suffix such as 2.7.0+cpu
    if [ "${version%%+*}" = "$pinned" ]; then
        ok "$package $version already installed"
        return
    fi

    info "Installing $package==$pinned"
    if "$VENV_PYTHON" -m pip install "$package==$pinned" >>"$LOG_FILE" 2>&1 &&
        version="$(installed_version "$module")"; then
        ok "$package $version installed"
    else
        fail "$package==$pinned could not be installed, see $LOG_FILE"
    fi
}

info "=== Environment check started ==="
check_docker
check_compose
if check_python && check_venv && check_pip; then
    check_package torch torch
    check_package torchvision torchvision
    check_package pillow PIL
fi

if [ "$MISSING" -gt 0 ]; then
    info "=== Finished: $MISSING item(s) need attention ==="
    exit 1
fi
info "=== Finished: everything is ready ==="
echo "Activate the environment: source .venv/bin/activate"
