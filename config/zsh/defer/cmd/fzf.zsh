source "${XDG_CONFIG_HOME}/fzf/.fzfrc"

type -p fzf &> /dev/null && source <(command fzf --zsh)

_fzf_compgen_path() {
   fd --hidden --color always . "$1"
}

_fzf_compgen_dir() {
   fd --type d --hidden --color always . "$1"
}

_fzf_comprun() {
   local command="$1"
   shift

   case "${command}" in
   cd) fzf --preview 'eza -T -L=2 --color=always --icons=always {}' "$@" ;;
   export | unset) fzf --preview "eval 'echo \$'{}" "$@" ;;
   *) fzf "$@" ;;
   esac
}
