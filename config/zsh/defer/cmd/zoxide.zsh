source "${XDG_CONFIG_HOME}/zoxide/.zoxiderc"

command -v zoxide &> /dev/null && source <(zoxide init zsh --no-cmd)

if command -v zoxide > /dev/null 2>&1; then
   __zoxide_zi() {
      __zoxide_doctor
      builtin local result

      result="$(
         {
            zoxide query -ls -- "$@"
            ghq list -p | sed 's/^/0.0 /'
         } |
            perl -ne '
               s/^\s+//;
               /^(\S+)\s+(.+)$/ or next;
               print unless $seen{$2}++;
            ' |
            FZF_DEFAULT_OPTS="${_ZO_FZF_OPTS}" fzf
      )" && __zoxide_cd "${result#* }"
   }

   cd() {
      if [[ $# == 0 ]]; then
         __zoxide_zi
      else
         builtin cd "$@"
      fi
   }
fi
