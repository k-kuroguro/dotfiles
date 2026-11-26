export FZF_DEFAULT_OPTS=$'--height 70% --popup center,80%,border-native --reverse --ansi --bind \'ctrl-s:preview-half-page-down,ctrl-w:preview-half-page-up,ctrl-/:change-preview-window(80%|hidden|)\' --preview-border line --preview-window 50%,wrap'
export FZF_DEFAULT_COMMAND='fd --type f --hidden --color always'

# Disable key bindings.
export FZF_CTRL_R_COMMAND=
export FZF_CTRL_T_COMMAND=
export FZF_ALT_C_COMMAND=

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
