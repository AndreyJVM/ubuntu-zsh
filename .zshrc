# Interactive sessions only.
[[ -o interactive ]] || return

# Share history across SSH sessions. A leading space skips the history file
# but does not hide sensitive commands from other logs.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=120000
SAVEHIST=100000
setopt SHARE_HISTORY HIST_IGNORE_SPACE HIST_IGNORE_DUPS HIST_EXPIRE_DUPS_FIRST

# ASCII prompt. %? shows the exit status and %~ abbreviates HOME.
PROMPT='[%?] %n@%m:%~ %# '

# Tab completion and right-arrow suggestions at the end of the line.
bindkey -e
autoload -Uz compinit
# Skip insecure completion directories without prompting.
compinit -i

# Services and logs.
alias st='systemctl status --no-pager'
alias failed='systemctl --failed --no-pager'
alias logs='journalctl --no-pager -n 100 -u'
alias follow='journalctl -f -u'
# Networking, disks and containers.
alias ports='ss -lntup'
alias ips='ip -br address'
alias disks='df -hT'
alias size='du -sh'
alias dps='docker ps'
alias dlogs='docker logs --tail 100 -f'

# Load Ubuntu packages if available.
if [[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
# Load syntax highlighting after all other ZLE widgets.
if [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
