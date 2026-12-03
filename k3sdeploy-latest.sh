#!/usr/bin/env bash

# PoeCluster latest stable-release bootstrapper.
# This file is also published at https://cyberpoe.uk/poecluster-latest.

set -Eeuo pipefail

YELLOW='\033[1;33m'
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

enable_launcher_colours() { YELLOW='\033[1;33m'; GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'; }
disable_launcher_colours() { YELLOW=; GREEN=; RED=; NC=; }
if [[ ! -t 1 || ${TERM:-dumb} == dumb || -n ${NO_COLOR:-} ]]; then disable_launcher_colours; fi

readonly REPOSITORY_URL="${POECLUSTER_REPOSITORY_URL:-${K3S_DEPLOY_REPOSITORY_URL:-https://github.com/cyberpoe-uk/PoeCluster.git}}"
TEMP_DIR=""

info() { printf '%b\n' "${YELLOW}[POECLUSTER]${NC} $*"; }
success() { printf '%b\n' "${GREEN}[SUCCESS]${NC} $*"; }
die() { printf '%b\n' "${RED}[ERROR]${NC} $*" >&2; exit 1; }

cleanup() {
    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" && "$TEMP_DIR" == /tmp/poecluster-installer-* ]]; then
        rm -rf -- "$TEMP_DIR"
    fi
}

detect_operating_system() {
    local os_release=${OS_RELEASE_FILE:-/etc/os-release} os_name
    [[ -r $os_release ]] || return 1
    os_name=$(os_release_value PRETTY_NAME "$os_release")
    [[ -n $os_name ]] || os_name=$(os_release_value NAME "$os_release")
    OS_NAME=${os_name:-Unknown Linux}
    if command -v apt-get >/dev/null 2>&1; then OS_PACKAGE_MANAGER=apt
    elif command -v dnf >/dev/null 2>&1; then OS_PACKAGE_MANAGER=dnf
    elif command -v yum >/dev/null 2>&1; then OS_PACKAGE_MANAGER=yum
    elif command -v zypper >/dev/null 2>&1; then OS_PACKAGE_MANAGER=zypper
    else OS_PACKAGE_MANAGER=unsupported
    fi
    export OS_NAME OS_PACKAGE_MANAGER
}

os_release_value() {
    local key=$1 file=${2:-/etc/os-release}
    [[ -r $file ]] || return 0
    awk -v key="$key" '
        index($0, key "=") == 1 {
            value=substr($0, length(key)+2)
            if (value ~ /^".*"$/) { sub(/^"/, "", value); sub(/"$/, "", value) }
            else if (value ~ /^\047.*\047$/) { sub(/^\047/, "", value); sub(/\047$/, "", value) }
            gsub(/\\"/, "\"", value)
            print value
            exit
        }
    ' "$file"
}

package_refresh() {
    case "${OS_PACKAGE_MANAGER:-unsupported}" in
        apt) sudo apt-get update ;;
        dnf) sudo dnf -y makecache ;;
        yum) sudo yum -y makecache ;;
        zypper) sudo zypper --non-interactive refresh ;;
        *) die "Automatic Git installation is not supported on ${OS_NAME:-this operating system}. Install Git and CA certificates manually, then rerun the installer." ;;
    esac
}

package_install_git() {
    case "${OS_PACKAGE_MANAGER:-unsupported}" in
        apt) sudo apt-get install -y git ca-certificates ;;
        dnf) sudo dnf install -y git ca-certificates ;;
        yum) sudo yum install -y git ca-certificates ;;
        zypper) sudo zypper --non-interactive install --auto-agree-with-licenses git ca-certificates ;;
        *) die "Automatic Git installation is not supported on ${OS_NAME:-this operating system}. Install Git and CA certificates manually, then rerun the installer." ;;
    esac
}

ensure_git_dependency() {
    local answer

    [[ -n ${OS_PACKAGE_MANAGER:-} ]] || detect_operating_system

    if command -v git >/dev/null 2>&1; then
        success "Git is available."
        return 0
    fi

    info "Git is needed to download the latest tagged PoeCluster release."
    info "With your approval, ${OS_NAME} will install Git before the PoeCluster menu opens."
    info "sudo may request your password. The launcher itself continues as your normal user."
    if ! read -rp "Install Git and continue? [Y/n]: " answer ||
        [[ -n "$answer" && ! "$answer" =~ ^([Yy]|[Yy][Ee][Ss])$ ]]; then
        info "Launcher cancelled. Git was not installed."
        return 1
    fi

    package_refresh || die "${OS_NAME} package information could not be refreshed."
    package_install_git || die "Git installation failed on ${OS_NAME}."
}

stable_tags() {
    local remote_tags

    remote_tags=$(git ls-remote --tags --refs "$REPOSITORY_URL") ||
        die "Could not read release tags from ${REPOSITORY_URL}."

    awk '{
        sub("refs/tags/", "", $2)
        if ($2 ~ /^v?[0-9]+\.[0-9]+\.[0-9]+$/) print $2
    }' <<< "$remote_tags" |
        sort -Vr
}

main() {
    local tags tag release_version entrypoint argument colour_choice=auto
    trap cleanup EXIT

    for argument in "$@"; do
        case $argument in
            --color) colour_choice=on ;;
            --no-color) colour_choice=off ;;
        esac
    done
    case $colour_choice in
        on) [[ -t 1 && ${TERM:-dumb} != dumb ]] && enable_launcher_colours ;;
        off) disable_launcher_colours ;;
    esac

    info "Starting the PoeCluster launcher."
    info "It will download the latest stable tagged release and open its interactive menu."

    detect_operating_system || die "PoeCluster could not identify this operating system from /etc/os-release."
    [[ $OS_PACKAGE_MANAGER != unsupported ]] || die "PoeCluster detected $OS_NAME, but automatic dependency installation supports apt, dnf, yum, and zypper. Install Git manually or use a supported system."
    [[ $EUID -ne 0 ]] ||
        die "Run this launcher as a normal user, without sudo. PoeCluster requests sudo only when needed."
    command -v sudo >/dev/null 2>&1 ||
        die "sudo is required. Add this user to the sudo group before running PoeCluster."

    ensure_git_dependency || return 0

    info "Finding the latest stable PoeCluster release..."
    tags=$(stable_tags)
    [[ -n "$tags" ]] ||
        die "No stable version tag was found. A maintainer must publish a tag such as v0.1.0."

    while IFS= read -r tag; do
        TEMP_DIR=$(mktemp -d -t poecluster-installer-XXXXXX)
        info "Downloading ${tag} to a temporary directory..."
        git clone \
            --depth=1 \
            --branch "$tag" \
            -c advice.detachedHead=false \
            "$REPOSITORY_URL" \
            "$TEMP_DIR" || die "PoeCluster ${tag} could not be downloaded."

        release_version=
        entrypoint="$TEMP_DIR/poecluster-bootstrap.sh"
        if [[ ! -r "$entrypoint" ]]; then
            entrypoint="$TEMP_DIR/k3s-bootstrap.sh"
        fi
        if [[ -r "$TEMP_DIR/VERSION" && -r "$entrypoint" ]]; then
            release_version=$(tr -d '[:space:]' < "$TEMP_DIR/VERSION")
        fi
        if [[ -n "$release_version" && "${release_version#v}" == "${tag#v}" ]]; then
            break
        fi
        printf 'Skipping PoeCluster %s: missing installer files or mismatched VERSION (%s).\n' \
            "$tag" "${release_version:-missing}" >&2
        cleanup
        TEMP_DIR=
    done <<< "$tags"

    [[ -n "$TEMP_DIR" ]] || die "No stable PoeCluster release passed verification."
    info "Launching PoeCluster ${release_version} as user $(id -un)..."
    bash "$entrypoint" "$@"
    success "PoeCluster ${release_version} finished."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
