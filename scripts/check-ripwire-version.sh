#!/usr/bin/env bash

# Check that the ripwire skill refs in config/apm/apm.yml match the ripwire version in config/mise/config.toml.

set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
readonly ROOT
readonly MISE_TOML="${ROOT}/config/mise/config.toml"
readonly APM_YML="${ROOT}/config/apm/apm.yml"

err() {
   echo "$*" >&2
}

mise_version() {
   local -r key='"github:redhat-et/ripwire"'
   sed -nE "s|^${key}[[:space:]]*=[[:space:]]*\"([^\"]+)\".*|\1|p" "${MISE_TOML}"
}

apm_refs() {
   grep -oE 'redhat-et/ripwire(/[^#[:space:]"]*)?(#[^[:space:]"]*)?' "${APM_YML}" || true
}

main() {
   local version
   local -a refs
   local ref
   local status=0

   mapfile -t refs < <(apm_refs)
   if ((${#refs[@]} == 0)); then
      return 0
   fi

   version="$(mise_version)"
   if [[ -z "${version}" ]]; then
      err "ripwire skills are listed in ${APM_YML#"${ROOT}"/} but ripwire is not pinned in ${MISE_TOML#"${ROOT}"/}"
      return 1
   fi

   for ref in "${refs[@]}"; do
      case "${ref}" in
      *"#v${version}" | *"#${version}") ;;
      *"#"*)
         err "version mismatch: ${ref} (mise: ${version})"
         status=1
         ;;
      *)
         err "unpinned: ${ref} (expected #v${version})"
         status=1
         ;;
      esac
   done

   return "${status}"
}

main "$@"
