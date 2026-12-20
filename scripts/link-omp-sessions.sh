#!/usr/bin/env bash

# After `omp config init-xdg`,
# omp stores sessions in $XDG_DATA_HOME/omp/sessions,
# but atuin reads them from $PI_CODING_AGENT_DIR/sessions.
# Link the second path to the first.

set -euo pipefail

readonly SESSIONS="${XDG_DATA_HOME}/omp/sessions"
readonly LINK="${PI_CODING_AGENT_DIR}/sessions"

err() {
   echo "$*" >&2
}

main() {
   mkdir -p "${SESSIONS}" "${PI_CODING_AGENT_DIR}"
   if [[ -e "${LINK}" && ! -L "${LINK}" ]]; then
      err "${LINK} exists and is not a symlink"
      return 1
   fi
   ln -sfn "${SESSIONS}" "${LINK}"
}

main "$@"
