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

# Server tools run only on demand.
myip() { curl -qfsS --max-time 8 https://api.ipify.org && print; }
localip() { ip -brief address show scope global; }

listening() {
  if [[ $# != 1 || $1 != <1-65535> || ${#1} -gt 5 ]]; then
    print -u2 'Usage: listening PORT (1-65535)'
    return 2
  fi
  ss -lntup "sport = :$1"
}

topcpu() { command ps -eo pid,user,pcpu,pmem,comm --sort=-pcpu | sed -n '1,11p'; }
topmem() { command ps -eo pid,user,pcpu,pmem,comm --sort=-pmem | sed -n '1,11p'; }

bigfiles() {
  setopt localoptions pipefail
  command find -- "${1:-.}" -xdev -type f -printf '%s\t%p\0' |
    sort -zrn | sed -z -n '1,10p' | numfmt -z --to=iec | tr '\0' '\n'
}
dirsize() {
  setopt localoptions pipefail
  du -xh --max-depth=1 -- "${1:-.}" | sort -hr
}

certinfo() {
  setopt localoptions pipefail
  if [[ $# -lt 1 || $# -gt 2 || $1 != [A-Za-z0-9]* || $1 == *[^A-Za-z0-9.-]* || ${2-443} != <1-65535> ]]; then
    print -u2 'Usage: certinfo HOST [PORT]'
    return 2
  fi
  timeout 10 openssl s_client -connect "$1:${2-443}" -servername "$1" -showcerts </dev/null |
    openssl x509 -noout -subject -issuer -dates
}

mkcd() {
  [[ $# == 1 && -n $1 ]] || { print -u2 'Usage: mkcd DIRECTORY'; return 2; }
  mkdir -p -- "$1" && builtin cd -- "$1"
}

sysinfo() (
  local PRETTY_NAME count
  source /etc/os-release
  print -r -- "Host     $HOST"
  print -r -- "OS       $PRETTY_NAME"
  print -r -- "Kernel   $(uname -r)"
  print -r -- "CPU      $(nproc) available"
  awk '{printf "Uptime   %dd %dh %dm\n",$1/86400,$1%86400/3600,$1%3600/60}' /proc/uptime
  awk '{print "Load    ",$1,$2,$3}' /proc/loadavg
  awk '/^MemTotal:/{t=$2} /^MemAvailable:/{printf "Memory   %.1f / %.1f GiB\n",(t-$2)/1048576,t/1048576}' /proc/meminfo
  LC_ALL=C df -h / | awk 'NR==2{print "Disk /  ",$3,"/",$2,$5}'
  print 'IP'
  localip
  if (( $+commands[docker] )) && count=$(timeout 3 docker info --format '{{.ContainersRunning}}' 2>/dev/null); then
    print -r -- "Docker   $count running"
  fi
  return 0
)

zreload() {
  /usr/bin/zsh -fn "${ZDOTDIR:-$HOME}/.zshrc" || return 1
  if [[ -o login ]]; then
    exec /usr/bin/zsh -il
  else
    exec /usr/bin/zsh -i
  fi
}

zhelp() {
  cat <<'HELP'
sysinfo                 Server summary
myip / localip          Public IP via ipify / local addresses
ports / listening PORT  TCP and UDP listeners
topcpu / topmem         Top 10 processes by CPU / memory
bigfiles [DIR]          Largest 10 files on this filesystem
dirsize [DIR]           Directory sizes, one level deep
certinfo HOST [PORT]    TLS certificate details (default 443)
mkcd DIR                Create and enter a directory
st / failed             Service status / failed units
logs / follow UNIT      Recent logs / follow logs
ips / disks / size      Interfaces / filesystems / disk usage
dps / dlogs NAME        Containers / container logs
zreload                 Check syntax and replace this shell
zhelp                   Show this list
HELP
}

# Load Ubuntu packages if available.
if [[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
# Load syntax highlighting after all other ZLE widgets.
if [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
