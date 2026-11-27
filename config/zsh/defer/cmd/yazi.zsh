function yazi() (
   local yazirc="${YAZI_CONFIG_HOME:-${XDG_CONFIG_HOME}/yazi}/.yazirc"
   if [[ -f "${yazirc}" ]]; then
      source "${yazirc}" || return $?
   fi
   command yazi "$@"
)

function _ypick_widget() {
   local selected

   zle -I
   {
      selected=$(command ypick --quoted) || return $?
      LBUFFER+="${selected}"
   } always {
      zle reset-prompt
   }
}

if [[ -o interactive && "${TUIOS_ENV}" != 1 ]]; then
   zle -N _ypick_widget
   bindkey '^T' _ypick_widget
fi
