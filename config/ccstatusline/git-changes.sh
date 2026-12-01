#!/usr/bin/env bash

# Show git insertions and deletions as (+I-D).

set -euo pipefail

sum_shortstat() {
   local line
   local -i insertions=0 deletions=0

   while IFS= read -r line; do
      if [[ "${line}" =~ ([0-9]+)\ insertion ]]; then
         insertions+=${BASH_REMATCH[1]}
      fi
      if [[ "${line}" =~ ([0-9]+)\ deletion ]]; then
         deletions+=${BASH_REMATCH[1]}
      fi
   done

   echo "${insertions} ${deletions}"
}

main() {
   local dir insertions deletions
   local out=''

   dir="$(jq -r '.workspace.current_dir // .cwd // empty' 2> /dev/null || true)"
   cd -- "${dir:-.}" 2> /dev/null || return 0
   git rev-parse --is-inside-work-tree > /dev/null 2>&1 || return 0

   read -r insertions deletions < <(
      {
         git diff --shortstat
         git diff --cached --shortstat
      } | sum_shortstat
   )

   if ((insertions > 0)); then
      out+=$'\e[32m'"+${insertions}"$'\e[39m'
   fi
   if ((deletions > 0)); then
      out+=$'\e[31m'"-${deletions}"$'\e[39m'
   fi
   if [[ -n "${out}" ]]; then
      printf '(%s)' "${out}"
   fi
}

main "$@"
