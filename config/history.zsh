# Share history across SSH sessions. A leading space skips the history file
# but does not hide sensitive commands from other logs.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=120000
SAVEHIST=100000
setopt SHARE_HISTORY HIST_IGNORE_SPACE HIST_IGNORE_DUPS HIST_EXPIRE_DUPS_FIRST
