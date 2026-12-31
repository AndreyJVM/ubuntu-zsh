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
