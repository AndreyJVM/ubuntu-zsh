#!/bin/bash
{
set -euo pipefail
umask 077
die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }

(( EUID != 0 )) || die 'Запустите от обычного пользователя без sudo.'
[[ -n ${HOME:-} && $HOME == /* && -d $HOME && -O $HOME && -w $HOME ]] ||
  die 'Проверьте владельца и права домашнего каталога.'
[[ ${ZDOTDIR:-$HOME} == "$HOME" ]] || die 'Задан нестандартный ZDOTDIR.'
[[ -r /etc/os-release ]] || die 'Требуется Ubuntu.'
. /etc/os-release
[[ $ID == ubuntu && ( $VERSION_ID == 22.04 || $VERSION_ID == 24.04 ) ]] ||
  die 'Поддерживаются Ubuntu 22.04 и 24.04.'
dst="$HOME/.zshrc"
[[ ! -L $dst && ( ! -e $dst || -f $dst ) ]] || die "Проверьте $dst: нужен обычный файл."
[[ ! -e $dst.zwc && ! -L $dst.zwc ]] || die "Сначала переместите $dst.zwc."

tmp=$(mktemp "$HOME/.zshrc.tmp.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
if [[ -n ${BASH_SOURCE[0]:-} ]]; then
  src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/.zshrc"
  [[ -f $src && -r $src ]] || die 'Нет .zshrc рядом с install.sh.'
  cat -- "$src" > "$tmp"
else
  curl -fsSL https://raw.githubusercontent.com/AndreyJVM/ubuntu-zsh/main/.zshrc -o "$tmp"
fi
[[ -s $tmp ]] || die 'Получен пустой конфиг.'

missing=()
for pkg in zsh zsh-autosuggestions zsh-syntax-highlighting iproute2; do
  if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true) != 'install ok installed' ]]; then
    missing+=("$pkg")
  fi
done
if (( ${#missing[@]} )); then
  command -v sudo >/dev/null || die 'Для установки пакетов нужен sudo.'
  sudo apt-get update
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}"
fi
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  [[ -r /usr/share/$plugin/$plugin.zsh ]] || die "Не найден плагин $plugin."
done
/usr/bin/zsh -fn "$tmp"
if [[ -f $dst ]] && cmp -s -- "$tmp" "$dst"; then
  echo 'Конфигурация уже установлена.'
  exit 0
fi
if [[ -f $dst ]]; then
  backup=$(mktemp "$dst.bak.XXXXXXXX")
  cat -- "$dst" > "$backup"
  printf 'Резервная копия: %s\n' "$backup"
fi
mv -fT -- "$tmp" "$dst"
echo 'Готово. Для проверки запустите /usr/bin/zsh. Оболочка входа сохранена.'
}
