#!/usr/bin/env bash

# Check that the @plannotator/pi-extension version in config/omp/plugins.json
# matches the plannotator version in config/mise/config.toml.

set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
readonly ROOT
readonly MISE_TOML="${ROOT}/config/mise/config.toml"
readonly PLUGINS_JSON="${ROOT}/config/omp/plugins.json"
readonly PACKAGE='@plannotator/pi-extension'

err() {
   echo "$*" >&2
}

mise_version() {
   local -r key='"github:backnotprop/plannotator"'
   sed -nE "s|^${key}[[:space:]]*=[[:space:]]*\"([^\"]+)\".*|\1|p" "${MISE_TOML}"
}

plugin_version() {
   jq -r --arg package "${PACKAGE}" '.[$package] // empty' "${PLUGINS_JSON}"
}

main() {
   local pinned version

   pinned="$(plugin_version)"
   if [[ -z "${pinned}" ]]; then
      return 0
   fi

   version="$(mise_version)"
   if [[ -z "${version}" ]]; then
      err "${PACKAGE} is listed in ${PLUGINS_JSON#"${ROOT}"/}" \
         "but plannotator is not pinned in ${MISE_TOML#"${ROOT}"/}"
      return 1
   fi

   if [[ "${pinned}" != "${version}" ]]; then
      err "version mismatch: ${PACKAGE}@${pinned} (mise: ${version})"
      return 1
   fi
}

main "$@"
