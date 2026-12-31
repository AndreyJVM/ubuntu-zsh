setopt err_exit pipefail
cd "$HOME"
sysinfo > summary
for label in Host OS Kernel CPU Uptime Load Memory Disk IP; do
  grep -q "^$label" summary
done
localip > addresses
ports > sockets
topcpu > cpu
topmem > mem
grep -q PID cpu
grep -q PID mem
mkcd 'sample dir/sub'
[[ $PWD == "$HOME/sample dir/sub" ]]
printf test > small
truncate -s 8192 large
bigfiles .. > "$HOME/files"
grep -q 'sub/large$' <(head -1 "$HOME/files")
dirsize .. > "$HOME/sizes"
grep -q '/sub$' "$HOME/sizes"
if listening 65536 || listening 0 || certinfo '-bad' || mkcd; then exit 1; fi

# No public IP service or external TLS endpoint needed.
curl() { [[ $* == *https://api.ipify.org ]] && print -n 192.0.2.1; }
[[ $(myip) == 192.0.2.1 ]]
unfunction curl
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost -keyout key -out crt 2>/dev/null
openssl s_server -accept 127.0.0.1:18443 -cert crt -key key -www >server.log 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for i in {1..50}; do
  listening 18443 > listeners
  if grep -q ':18443' listeners; then break; fi
  sleep .1
done
grep -q ':18443' listeners
certinfo 127.0.0.1 18443 > details
grep -q localhost details
grep -q notAfter details
zhelp > help.txt
for fn in sysinfo localip myip listening topcpu topmem mkcd bigfiles dirsize certinfo zhelp zreload; do
  grep -qw "$fn" help.txt
done
