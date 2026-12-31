# ubuntu-zsh v1.3.0
# Interactive sessions only.
[[ -o interactive ]] || return

# Load user settings after defaults and before plugin widget registration.
source "$HOME/.config/ubuntu-zsh/history.zsh"
source "$HOME/.config/ubuntu-zsh/prompt.zsh"
source "$HOME/.config/ubuntu-zsh/completion.zsh"
source "$HOME/.config/ubuntu-zsh/aliases.zsh"
source "$HOME/.config/ubuntu-zsh/functions.zsh"
if [[ -r "$HOME/.config/ubuntu-zsh/local.zsh" ]]; then
  source "$HOME/.config/ubuntu-zsh/local.zsh"
fi
source "$HOME/.config/ubuntu-zsh/plugins.zsh"
