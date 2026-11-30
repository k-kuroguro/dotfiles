#!/usr/bin/env bash

# Check that the plannotator skill refs in config/apm/apm.yml match the plannotator version in config/mise/config.toml.

set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
readonly ROOT
readonly MISE_TOML="${ROOT}/config/mise/config.toml"
readonly APM_YML="${ROOT}/config/apm/apm.yml"

err() {
   echo "$*" >&2
}

mise_version() {
   local -r key='"github:backnotprop/plannotator"'
   sed -nE "s|^${key}[[:space:]]*=[[:space:]]*\"([^\"]+)\".*|\1|p" "${MISE_TOML}"
}

# Print each plannotator dependency as "<repo>[/<path>][#<ref>]", for both the
# string form and the object form (git/path/ref) of an apm dependency.
apm_refs() {
   yq -r '
      .dependencies.apm // [] | .[] |
      select(tag == "!!str") |
      select(test("^backnotprop/plannotator([/#]|$)"))
   ' "${APM_YML}"
   yq -r '
      .dependencies.apm // [] | .[] |
      select(tag == "!!map") |
      select(.git == "backnotprop/plannotator") |
      .git + (.path | select(.) | "/" + .) + (.ref | select(.) | "#" + .)
   ' "${APM_YML}"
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
      err "plannotator skills are listed in ${APM_YML#"${ROOT}"/} but plannotator is not pinned in ${MISE_TOML#"${ROOT}"/}"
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
