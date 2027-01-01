#!/bin/bash
set -euo pipefail
if command -v sudo; then exit 1; fi
useradd -ms /bin/bash tester
as_user() { runuser -u tester -- "$@"; }
if bash /fixture/install.sh --user-only; then exit 1; fi
if as_user bash /fixture/install.sh --user-only 2>/tmp/missing; then exit 1; fi
grep -q 'apt-get install -y .*zsh' /tmp/missing
# Even if sudo is on PATH, user-only mode must never invoke it.
mkdir /tmp/probe
printf '%s\n' '#!/bin/sh' 'touch /tmp/sudo-called' 'exit 1' > /tmp/probe/sudo
chmod 755 /tmp/probe/sudo
if as_user env PATH="/tmp/probe:$PATH" bash /fixture/install.sh --user-only; then exit 1; fi
test ! -e /tmp/sudo-called
test ! -e /home/tester/.config/ubuntu-zsh
test ! -e /home/tester/.zshrc
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  zsh zsh-autosuggestions zsh-syntax-highlighting iproute2 procps openssl curl ca-certificates
if command -v sudo; then exit 1; fi
as_user bash -eo pipefail -c '
  export UBUNTU_ZSH_BASE_URL=file:///fixture
  curl -fsSL file:///fixture/install.sh | bash -s -- --user-only
  echo "export SAVED=yes" >> "$HOME/.config/ubuntu-zsh/local.zsh"
  bash /fixture/install.sh --user-only --update
  cmp "$HOME/.zshrc" /fixture/.zshrc
  test -O "$HOME/.zshrc"
  test -O "$HOME/.config/ubuntu-zsh/local.zsh"
'
as_user zsh -ic '[[ $SAVED == yes ]] && whence -w zhelp'
test ! -e /root/.zshrc
test ! -e /root/.config/ubuntu-zsh
echo PASS
