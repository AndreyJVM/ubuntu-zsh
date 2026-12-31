# Только интерактивные сеансы.
[[ -o interactive ]] || return

# Общая история для нескольких SSH-сессий. Начальный пробел скрывает
# команду из файла истории, но не защищает секреты от других журналов.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=120000
SAVEHIST=100000
setopt SHARE_HISTORY HIST_IGNORE_SPACE HIST_IGNORE_DUPS HIST_EXPIRE_DUPS_FIRST

# ASCII, без внешних команд. %? показывает код завершения, %~ сокращает HOME.
PROMPT='[%?] %n@%m:%~ %# '

# Tab и принятие подсказки стрелкой вправо в конце строки.
bindkey -e
autoload -Uz compinit
# Пропускаем небезопасные каталоги дополнений без запроса.
compinit -i

# Службы и журналы.
alias st='systemctl status --no-pager'
alias failed='systemctl --failed --no-pager'
alias logs='journalctl --no-pager -n 100 -u'
alias follow='journalctl -f -u'
# Сеть, диски, контейнеры.
alias ports='ss -lntup'
alias ips='ip -br address'
alias disks='df -hT'
alias size='du -sh'
alias dps='docker ps'
alias dlogs='docker logs --tail 100 -f'

# Пакеты Ubuntu. Отсутствие плагина не мешает входу.
if [[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
# Подсветку подключаем последней, после всех виджетов ZLE.
if [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
