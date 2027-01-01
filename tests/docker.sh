#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:?Specify an Ubuntu version}
# Send only the files under test. No host mounts or Git credentials.
COPYFILE_DISABLE=1 tar -cf - install.sh .zshrc config tests/install.sh tests/functions.zsh tests/no-sudo.sh |
  docker run --rm -i "ubuntu:$version" bash -euc '
    mkdir /fixture
    tar -xf - -C /fixture
    chmod -R a+rX /fixture
    if [[ ${1:-} == --no-sudo ]]; then
      exec bash /fixture/tests/no-sudo.sh
    fi
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends curl ca-certificates sudo
    useradd -ms /bin/bash tester
    echo "tester ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/tester
    chmod 440 /etc/sudoers.d/tester
    exec sudo -Hu tester bash /fixture/tests/install.sh
  ' bash "${2:-}"
