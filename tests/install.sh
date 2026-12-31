#!/bin/bash
set -euo pipefail
cd "$HOME"
shopt -s nullglob
# Fetch all files from the checkout, including PR changes from forks.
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
echo 'Module layout and personal settings'
cfg=$HOME/.config/ubuntu-zsh
cmp "$cfg/local.zsh" /fixture/config/local.zsh.example
for file in /fixture/config/*.zsh; do
  cmp "$file" "$cfg/${file##*/}"
  test "$(stat -c %a "$cfg/${file##*/}")" = 600
done
cat > "$cfg/local.zsh" <<'LOCAL'
alias logs='echo personal'
PROMPT='custom> '
export PERSONAL_SETTING=kept
LOCAL
cp "$cfg/local.zsh" personal
inode=$(stat -c %i "$cfg/local.zsh")
echo '# edited module' >> "$cfg/prompt.zsh"
cp "$cfg/prompt.zsh" previous
run
cmp previous "$cfg"/prompt.zsh.bak.*
cmp /fixture/config/prompt.zsh "$cfg/prompt.zsh"
bash /fixture/install.sh
cmp personal "$cfg/local.zsh"
test "$inode" = "$(stat -c %i "$cfg/local.zsh")"
zsh -ic '[[ $aliases[logs] == "echo personal" && $PROMPT == "custom> " && $PERSONAL_SETTING == kept ]]'
zsh -ic 'zreload' <<< '[[ $PERSONAL_SETTING == kept && $PROMPT == "custom> " ]] && exit 0 || exit 1'

echo 'Reject broken modules before replacing any file'
cp -R /fixture/config "$HOME/config"
mkdir broken
mv config broken/
cp /fixture/{install.sh,.zshrc} broken/
echo '# new version' >> broken/config/history.zsh
echo 'if then' > broken/config/plugins.zsh
if bash broken/install.sh; then exit 1; fi
cmp "$cfg/history.zsh" /fixture/config/history.zsh
cmp "$cfg/plugins.zsh" /fixture/config/plugins.zsh
cmp personal "$cfg/local.zsh"
echo 'Preserve pre-existing personal settings on first install'
mkdir -p fresh/.config/ubuntu-zsh
cp personal fresh/.config/ubuntu-zsh/local.zsh
HOME="$HOME/fresh" bash /fixture/install.sh
cmp personal fresh/.config/ubuntu-zsh/local.zsh

echo 'Lifecycle and read-only previews'
export HOME="$PWD/lifecycle"
mkdir "$HOME"
cd "$HOME"
cli() { curl -fsSL file:///fixture/install.sh | bash -s -- "$@"; }
tree_state() {
  find . -printf '%p %i %m %T@\n' | sort
  find . -type f -exec sha256sum {} + | sort
}
preview() {
  local before
  before=$(tree_state)
  cli --dry-run "$@"
  test "$before" = "$(tree_state)"
}
preview
if cli --unknown || cli --update --uninstall || cli --update || cli --restore; then exit 1; fi
cfg="$HOME/.config/ubuntu-zsh"
mkdir -p "$cfg"
echo '# original' > .zshrc
echo '# existing module' > "$cfg/prompt.zsh"
echo '# unrelated' > "$cfg/other"
cli
echo 'export CUSTOM_VALUE=retained' > "$cfg/local.zsh"
inode=$(stat -c %i "$cfg/local.zsh")
echo '# custom loader' >> .zshrc
echo '# local edit' >> "$cfg/history.zsh"
cp .zshrc edited
cp "$cfg/history.zsh" history
preview --update
cli --update
cmp .zshrc /fixture/.zshrc
cmp "$cfg/history.zsh" /fixture/config/history.zsh
cli --update
preview --restore
cli --restore
cmp .zshrc edited
cmp "$cfg/history.zsh" history
zsh -ic '[[ $CUSTOM_VALUE == retained ]]'
if cli --restore; then exit 1; fi
preview --uninstall
cli --uninstall
grep -qx '# original' .zshrc
grep -qx '# existing module' "$cfg/prompt.zsh"
test ! -e "$cfg/history.zsh"
test -f "$cfg/other"
cli --uninstall
test "$inode" = "$(stat -c %i "$cfg/local.zsh")"
grep -qx 'export CUSTOM_VALUE=retained' "$cfg/local.zsh"
mkdir empty
HOME="$PWD/empty" bash /fixture/install.sh
HOME="$PWD/empty" bash /fixture/install.sh --uninstall
test ! -e empty/.zshrc
test -f empty/.config/ubuntu-zsh/local.zsh
printf "\nPASS\n"
