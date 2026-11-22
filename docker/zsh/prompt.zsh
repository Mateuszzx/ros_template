# Host-style prompt: user@host ~/c/path (branch)>
# Uses fishy's collapsed path; branch in parentheses like:
#   mateuszzx@x ~/W/R/unitree_ws (main)
# shellcheck shell=zsh

# Fishy path collapse (same helper as OMZ fishy theme).
_fishy_collapsed_wd() {
  local i pwd
  pwd=("${(s:/:)PWD/#$HOME/~}")
  if (( $#pwd > 1 )); then
    for i in {1..$(($#pwd - 1))}; do
      if [[ "$pwd[$i]" = .* ]]; then
        pwd[$i]="${${pwd[$i]}[1,2]}"
      else
        pwd[$i]="${${pwd[$i]}[1]}"
      fi
    done
  fi
  echo "${(j:/:)pwd}"
}

local _user_color='green'
[[ $UID -eq 0 ]] && _user_color='red'
local _host_color='white'
[[ -n ${SSH_CLIENT:-} || -n ${SSH_TTY:-} ]] && _host_color='yellow'

PROMPT="%{$fg[$_user_color]%}%n%{$reset_color%}@%{$fg[$_host_color]%}%m %{$fg[$_user_color]%}\$(_fishy_collapsed_wd)%{$reset_color%}\$(git_prompt_info)%(!.#.>) "
PROMPT2='%{$fg[red]%}\ %{$reset_color%}'
RPROMPT='%{$fg_bold[red]%}%(?..%?)%{$reset_color%}'

ZSH_THEME_GIT_PROMPT_PREFIX=" %{$fg[yellow]%}("
ZSH_THEME_GIT_PROMPT_SUFFIX=")%{$reset_color%}"
ZSH_THEME_GIT_PROMPT_DIRTY=""
ZSH_THEME_GIT_PROMPT_CLEAN=""

unset _user_color _host_color
