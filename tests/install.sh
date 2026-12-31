#!/bin/bash
set -euo pipefail
cd "$HOME"
shopt -s nullglob
# Fetch both files from the checkout, including PR changes from forks.
export UBUNTU_ZSH_BASE_URL=file:///fixture
run() {
  curl -fsSL "$UBUNTU_ZSH_BASE_URL/install.sh" | bash
  cmp .zshrc /fixture/.zshrc
  test "$(stat -c %a .zshrc)" = 600
}

echo 'Clean installation without Git'
test ! -e .zshrc
if command -v git; then exit 1; fi
run
original=$(stat -c %i .zshrc)
echo 'Unchanged configuration'
run
test "$original" = "$(stat -c %i .zshrc)"
copies=(.zshrc.bak.*)
test "${#copies[@]}" = 0

echo 'Back up local changes exactly once'
echo 'export CUSTOM=example' > .zshrc
cp .zshrc before
run
copies=(.zshrc.bak.*)
test "${#copies[@]}" = 1
cmp before "${copies[0]}"
test "$(stat -c %a "${copies[0]}")" = 600
run
cmp before "${copies[0]}"
after=(.zshrc.bak.*)
test "${#after[@]}" = 1

echo 'Login shell, plugins, aliases and prompt'
test "$(getent passwd tester | cut -d: -f7)" = /bin/bash
zsh -ic '
  (( $+functions[_zsh_autosuggest_start] && $+functions[_zsh_highlight] )) || exit 1
  [[ $aliases[logs] == "journalctl --no-pager -n 100 -u" ]] || exit 1
  false
  rendered=${(%)PROMPT}
  print -r -- "$rendered"
  [[ $rendered == "[1] tester@${HOST%%.*}:~ % " ]]
'
echo 'Server functions and interactive reload'
zsh -ic 'source /fixture/tests/functions.zsh'
printf '%s\n' 'whence -w sysinfo' 'exit' | zsh -ic 'zreload' > reload.out
grep -q 'sysinfo: function' reload.out
printf "\nPASS\n"
