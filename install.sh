#!/bin/bash
{
set -euo pipefail
umask 077
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

(( EUID != 0 )) || die 'Run as a regular user without sudo.'
[[ -n ${HOME:-} && $HOME == /* && -d $HOME && -O $HOME && -w $HOME ]] ||
  die 'Check ownership and permissions of your home directory.'
[[ ${ZDOTDIR:-$HOME} == "$HOME" ]] || die 'Custom ZDOTDIR is unsupported.'
[[ -r /etc/os-release ]] || die 'Ubuntu is required.'
. /etc/os-release
[[ $ID == ubuntu && ( $VERSION_ID == 22.04 || $VERSION_ID == 24.04 ) ]] ||
  die 'Only Ubuntu 22.04 and 24.04 are supported.'
dst="$HOME/.zshrc"
[[ ! -L $dst && ( ! -e $dst || -f $dst ) ]] || die "Expected a regular file at $dst."
[[ ! -e $dst.zwc && ! -L $dst.zwc ]] || die "Move $dst.zwc aside first."

tmp=$(mktemp "$HOME/.zshrc.tmp.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
if [[ -n ${BASH_SOURCE[0]:-} ]]; then
  src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/.zshrc"
  [[ -f $src && -r $src ]] || die 'Missing or unreadable .zshrc next to install.sh.'
  cat -- "$src" > "$tmp"
else
  base=${UBUNTU_ZSH_BASE_URL:-https://raw.githubusercontent.com/AndreyJVM/ubuntu-zsh/v1.1.0}
  curl -fsSL "$base/.zshrc" -o "$tmp"
fi
[[ -s $tmp ]] || die 'Empty configuration file.'

missing=()
for pkg in zsh zsh-autosuggestions zsh-syntax-highlighting iproute2 procps openssl curl ca-certificates; do
  if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true) != 'install ok installed' ]]; then
    missing+=("$pkg")
  fi
done
if (( ${#missing[@]} )); then
  command -v sudo >/dev/null || die 'sudo is required to install missing packages.'
  sudo apt-get update
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}"
fi
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  [[ -r /usr/share/$plugin/$plugin.zsh ]] || die "Plugin $plugin not found."
done
/usr/bin/zsh -fn "$tmp"
if [[ -f $dst ]] && cmp -s -- "$tmp" "$dst"; then
  echo 'Configuration already installed.'
  exit 0
fi
if [[ -f $dst ]]; then
  backup=$(mktemp "$dst.bak.XXXXXXXX")
  cat -- "$dst" > "$backup"
  printf 'Backup: %s\n' "$backup"
fi
mv -fT -- "$tmp" "$dst"
echo 'Done. Run /usr/bin/zsh to try it. Your login shell is unchanged.'
}
