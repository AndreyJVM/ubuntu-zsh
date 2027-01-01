#!/bin/bash
{
set -euo pipefail
umask 077
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

action=install
dry=0
user_only=0
for arg in "$@"; do
  case "$arg" in
    --user-only) user_only=1 ;;
    --dry-run) dry=1 ;;
    --update|--restore|--uninstall)
      [[ $action == install ]] || die 'Choose one action only.'
      action=${arg#--} ;;
    --help|-h) echo 'Usage: bash install.sh [--update|--restore|--uninstall] [--user-only] [--dry-run]'; exit 0 ;;
    *) die "Unknown option: $arg" ;;
  esac
done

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
[[ ! -e $cfg || ( -d $cfg && -O $cfg && -w $cfg ) ]] || die "Check ownership and permissions of $cfg."
modules=(history prompt completion aliases functions plugins)
for name in "${modules[@]}" local; do
  file="$cfg/$name.zsh"
  [[ ! -L $file && ( ! -e $file || -f $file ) ]] || die "Expected a regular file at $file."
  [[ ! -e $file.zwc && ! -L $file.zwc ]] || die "Move $file.zwc aside first."
done

state="$cfg/.state"
[[ ! -L $state && ( ! -e $state || ( -d $state && -O $state ) ) ]] || die 'Invalid state directory.'
files=(.zshrc)
for name in "${modules[@]}"; do files+=("$name.zsh"); done
target() {
  if [[ $1 == .zshrc ]]; then printf '%s' "$dst"; else printf '%s/%s' "$cfg" "$1"; fi
}

# A single metadata file points to the baseline and the last real update.
original=-
previous=-
legacy=0
if [[ -e $state/current || -L $state/current ]]; then
  [[ -f $state/current && ! -L $state/current ]] || die 'Invalid state file.'
  read -r original previous < "$state/current" || die 'Unreadable state.'
  for id in "$original" "$previous"; do
    [[ $id == - || $id =~ ^snapshot\.[a-zA-Z0-9]{8}$ ]] || die 'Invalid snapshot ID.'
  done
  [[ $original != - ]] || die 'Missing baseline.'
elif [[ -f $dst && $(sha256sum < "$dst") == 65b330e2fac69515c652736f498ffdcf75151a598e74677319c33c93c5888ed5* ]]; then
  # Exact v1.2.0 loader. Earlier .bak files have no reliable chronology.
  legacy=1
fi

case $action in
  restore)
    [[ $previous != - ]] || die 'No update to restore. Use --uninstall to return to the initial configuration.'
    source_id=$previous ;;
  uninstall)
    if [[ $original == - ]]; then
      if (( legacy )); then die 'Run --update once to register v1.2.0 first.'; fi
      echo 'No managed installation. Nothing changed.'
      exit 0
    fi
    source_id=$original ;;
  update)
    [[ $original != - || $legacy == 1 ]] || die 'No managed installation. Run without --update to install.'
    ;;
esac

missing=()
if [[ $action == install || $action == update ]]; then
  for pkg in zsh zsh-autosuggestions zsh-syntax-highlighting iproute2 procps openssl curl ca-certificates; do
    if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true) != 'install ok installed' ]]; then
      missing+=("$pkg")
    fi
  done
else
  source_dir="$state/$source_id"
  [[ -d $source_dir && ! -L $source_dir ]] || die 'Missing snapshot.'
  for key in "${files[@]}"; do
    file="$source_dir/$key"
    [[ ! -L $file && ( -f $file || -f $file.absent ) ]] || die "Incomplete snapshot: $key"
  done
fi

if (( ${#missing[@]} )); then
  if (( user_only )) || ! command -v sudo >/dev/null; then
    printf 'Missing packages. Ask root to run:\napt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y %s\n' "${missing[*]}" >&2
    if (( ! dry )); then exit 1; fi
  fi
fi

if (( dry )); then
  echo "Dry run: $action. No changes will be made."
  if (( ${#missing[@]} && ! user_only )) && command -v sudo >/dev/null; then echo "Install packages: ${missing[*]}"; fi
  for key in "${files[@]}"; do
    file=$(target "$key")
    if [[ $action == restore || $action == uninstall ]]; then
      if [[ -f $source_dir/$key ]]; then echo "Restore: $file"
      elif [[ -f $file ]]; then echo "Remove: $file"; fi
    else
      echo "Install if different: $file"
    fi
  done
  if [[ ! -e $cfg/local.zsh && ( $action == install || $action == update ) ]]; then
    echo "Create: $cfg/local.zsh"
  else
    echo "Leave untouched: $cfg/local.zsh"
  fi
  exit 0
fi

mkdir -p -- "$state"
snapshot() {
  local dir key path
  dir=$(mktemp -d "$state/snapshot.XXXXXXXX") || return 1
  for key in "${files[@]}"; do
    path=$(target "$key")
    if [[ -f $path && $1 == copy ]]; then
      cat -- "$path" > "$dir/$key" || return 1
    else
      touch "$dir/$key.absent" || return 1
    fi
  done
  printf '%s' "${dir##*/}"
}
save_state() {
  local meta
  meta=$(mktemp "$state/meta.XXXXXXXX")
  printf '%s %s\n' "$original" "$previous" > "$meta"
  mv -fT -- "$meta" "$state/current"
}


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
if [[ $action == restore || $action == uninstall ]]; then
  saved=$(snapshot copy)
  echo "Safety copy: $state/$saved"
  # Restore the startup file before removing modules it used to load.
  for key in "${files[@]}"; do
    file=$(target "$key")
    if [[ -f $source_dir/$key ]]; then
      replace_file "$source_dir/$key" "$file"
    elif [[ -f $file ]]; then
      rm -- "$file"
    fi
  done
  if [[ $action == uninstall ]]; then
    rm -- "$state/current"
  else
    previous=-
    save_state
  fi
  echo "Completed $action. Personal settings, packages and login shell are unchanged."
  exit 0
fi


stage=$(mktemp -d "$cfg/.stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=
if [[ -n ${BASH_SOURCE[0]:-} ]]; then
  src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
else
  base=${UBUNTU_ZSH_BASE_URL:-https://raw.githubusercontent.com/AndreyJVM/ubuntu-zsh/v1.3.0}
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

if [[ $original == - ]]; then
  if (( legacy )); then
    original=$(snapshot empty)
    previous=$(snapshot copy)
  else
    original=$(snapshot copy)
  fi
  save_state
else
  for key in "${files[@]}"; do
    if ! cmp -s "$stage/$key" "$(target "$key")"; then
      previous=$(snapshot copy)
      save_state
      break
    fi
  done
fi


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
