#!/usr/bin/env bash
# Compatibility entry point for existing scripts and commands.
# shellcheck source=poecluster-bootstrap.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/poecluster-bootstrap.sh"

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
