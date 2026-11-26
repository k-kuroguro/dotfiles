autoload -Uz add-zsh-hook

zmodload zsh/datetime

export GPG_TTY="$(tty)"
export EDITOR="${EDITOR:-nvim}"
