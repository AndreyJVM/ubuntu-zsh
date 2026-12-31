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

cfg="$HOME/.config/ubuntu-zsh"
[[ ! -L $cfg ]] || die "Expected a directory at $cfg."
mkdir -p -- "$cfg"
[[ -O $cfg && -w $cfg ]] || die "Check ownership and permissions of $cfg."
modules=(history prompt completion aliases functions plugins)
for name in "${modules[@]}" local; do
  file="$cfg/$name.zsh"
  [[ ! -L $file && ( ! -e $file || -f $file ) ]] || die "Expected a regular file at $file."
  [[ ! -e $file.zwc && ! -L $file.zwc ]] || die "Move $file.zwc aside first."
done

stage=$(mktemp -d "$cfg/.stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=
if [[ -n ${BASH_SOURCE[0]:-} ]]; then
  src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
else
  base=${UBUNTU_ZSH_BASE_URL:-https://raw.githubusercontent.com/AndreyJVM/ubuntu-zsh/v1.2.0}
fi
fetch() {
  if [[ -n $src ]]; then
    cat -- "$src/$1" > "$stage/${1##*/}"
  else
    curl -fsSL "$base/$1" -o "$stage/${1##*/}"
  fi
  [[ -s $stage/${1##*/} ]] || die "Empty file: $1"
}
fetch .zshrc
for name in "${modules[@]}"; do fetch "config/$name.zsh"; done
if [[ ! -e $cfg/local.zsh ]]; then fetch config/local.zsh.example; fi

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
# Validate the entire download before changing the installed configuration.
for file in "$stage/.zshrc" "$stage"/*; do /usr/bin/zsh -fn "$file"; done
if [[ -f $cfg/local.zsh ]]; then /usr/bin/zsh -fn "$cfg/local.zsh"; fi

changed=0
replace_file() {
  local from=$1 to=$2 backup tmp
  if [[ -f $to ]]; then
    if cmp -s -- "$from" "$to"; then return 0; fi
    backup=$(mktemp "$to.bak.XXXXXXXX")
    cat -- "$to" > "$backup"
    printf 'Backup: %s\n' "$backup"
  fi
  tmp=$(mktemp "$to.tmp.XXXXXXXX")
  if ! cat -- "$from" > "$tmp" || ! mv -fT -- "$tmp" "$to"; then
    rm -f -- "$tmp"
    die "Cannot install $to."
  fi
  changed=1
}
for name in "${modules[@]}"; do
  replace_file "$stage/$name.zsh" "$cfg/$name.zsh"
done
if [[ -f $stage/local.zsh.example ]]; then
  ln -- "$stage/local.zsh.example" "$cfg/local.zsh"
  changed=1
fi
replace_file "$stage/.zshrc" "$dst"
if (( changed )); then
  echo 'Done. Run /usr/bin/zsh to try it. Your login shell is unchanged.'
else
  echo 'Configuration already installed.'
fi
}
