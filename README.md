# Zsh для Ubuntu Server 22.04 / 24.04 LTS

[![Docker tests](https://github.com/AndreyJVM/ubuntu-zsh/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/AndreyJVM/ubuntu-zsh/actions/workflows/test.yml)

Два плагина из Ubuntu, стандартное дополнение по Tab и ASCII-приглашение. Без Oh My Zsh, специальных шрифтов, сетевых запросов и вызовов Git при отрисовке строки.
[Релиз v1.0.0](https://github.com/AndreyJVM/ubuntu-zsh/releases/tag/v1.0.0) · [История изменений](CHANGELOG.md) · [Лицензия MIT](LICENSE)

## Быстрый старт

Запустите от обычного пользователя без sudo. Нужен только curl, Git не требуется.

```bash
curl -fsSL https://raw.githubusercontent.com/AndreyJVM/ubuntu-zsh/v1.0.0/install.sh | bash
```

Команда выполняет [install.sh](./install.sh) из выпуска v1.0.0. Скрипт скачивает [.zshrc](./.zshrc) во временный файл. Если curl отсутствует, установите его через `sudo apt-get update && sudo apt-get install -y curl`.

Для установки из локальной копии выполните в корне репозитория

```bash
bash ./install.sh
```

Скрипт запрашивает sudo только для недостающих пакетов. Возможен запрос пароля. Он проверяет синтаксис, сохраняет отличающийся файл в ~/.zshrc.bak.XXXXXXXX и атомарно заменяет ~/.zshrc. При совпадении содержимого копия не создаётся. Символические ссылки, отдельный ZDOTDIR и скомпилированный ~/.zshrc.zwc требуют ручной настройки.

**Смена оболочки входа выполняется отдельно.** Для пробы запустите `/usr/bin/zsh`, для возврата выполните `exit`.

## Установка вручную

Если используете install.sh, пропустите этот раздел. Команды выполняйте из корня репозитория.

```bash
sudo apt-get update
sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y \
  zsh zsh-autosuggestions zsh-syntax-highlighting iproute2
/usr/bin/zsh -fn ./.zshrc && cp -i -- ./.zshrc "$HOME/.zshrc"
```

При запросе на перезапись сохраните старый конфиг перед заменой. Если apt не находит плагины, проверьте подключение компонента universe.

В конце .zshrc после compinit и привязок клавиш подключены оба плагина. В существующий конфиг можно перенести только эти строки после установки пакетов.

```zsh
source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
```

Стрелка вправо в конце строки принимает подсказку из истории. Подсветку подключайте последней.

## Оболочка входа по SSH

1. Оставьте текущую SSH-сессию открытой. Запустите `/usr/bin/zsh`, проверьте Tab, историю и приглашение. Вернитесь через `exit`.
2. Для своей обычной учётной записи выберите разрешённый путь из /etc/shells.

```bash
shell_path=$(grep -Ex '/(usr/)?bin/zsh' /etc/shells | head -n 1)
[ "$(id -u)" -ne 0 ] && [ -x "$shell_path" ] && chsh -s "$shell_path"
getent passwd "$(id -un)" | cut -d: -f7
```

3. Откройте второе SSH-соединение и проверьте `echo "$ZSH_VERSION"`. Только затем закройте первое.

chsh может запросить пароль. При входе только по ключу для локальной учётной записи с правами sudo можно выполнить в том же терминале `[ "$(id -u)" -ne 0 ] && [ -x "$shell_path" ] && sudo chsh -s "$shell_path" "$(id -un)"`.

**Оставьте root штатную оболочку.** При удалении Zsh или ошибке запуска можно потерять аварийный вход под root. Команда sudo chsh без имени пользователя меняет оболочку root.

## Шпаргалка

`[0] anna@web01:~/app %` — последняя команда завершилась успешно. После `false` появится `[1]`. Формат задаёт `PROMPT='[%?] %n@%m:%~ %# '`.

| Команда | Действие |
|---|---|
| `st ssh` | Статус SSH-службы |
| `failed` | Юниты systemd с ошибками |
| `logs ssh` / `follow ssh` | Последние 100 записей / новые записи до Ctrl+C |
| `ips` / `ports` | Адреса интерфейсов / слушающие TCP и UDP сокеты |
| `disks` / `size /var/log` | Место по файловым системам / размер каталога |
| `dps` / `dlogs web` | Работающие контейнеры / последние 100 строк и новые логи контейнера web |

Docker устанавливается отдельно. Если прав мало, используйте полные команды, например `sudo ss -lntup` или `sudo journalctl -u ssh -n 100 --no-pager`.

История общая для SSH-сессий. В памяти до 120 000 команд, в ~/.zsh_history сохраняется около 100 000. Ctrl+R ищет по истории. Начальный пробел исключает команду из сохранённой истории Zsh. Секреты в аргументах команд всё равно могут быть видны другим процессам.

## Troubleshooting

**Сломался конфиг.** В открытом терминале запустите Zsh без пользовательских файлов и найдите ошибку.

```bash
/usr/bin/zsh -f
/usr/bin/zsh -fn ~/.zshrc
ls -lt ~/.zshrc.bak.*
```

Для восстановления подставьте точное имя копии вместо XXXXXXXX.

```bash
cp -- ~/.zshrc.bak.XXXXXXXX ~/.zshrc
/usr/bin/zsh
```

Если обычный вход зависает из-за .zshrc, попробуйте с клиентской машины `ssh -t anna@web01 'exec /usr/bin/zsh -f'`. Если сама оболочка отсутствует или сломан .zshenv, используйте сохранённую сессию, другую учётную запись администратора или консоль провайдера.

**Возврат к Bash.** Сначала верните оболочку входа, проверьте новое SSH-соединение и только потом удаляйте Zsh.

```bash
chsh -s /bin/bash
exec /bin/bash -l
```

**Bash-скрипты.** Сохраняйте первую строку `#!/bin/bash` и запускайте файл через `bash script.sh` или `./script.sh` с правом исполнения. Команда `source script.sh` выполняет код в текущей оболочке, игнорируя shebang. В Zsh отличаются индексация массивов, разбиение переменных на слова и обработка шаблонов без совпадений.

## Автотесты

При каждом push и pull request GitHub Actions запускает два контейнера Ubuntu. В тестах curl читает оба файла из проверяемого коммита через `file://`. Так изменения в pull request проверяются до слияния с main. Доступность GitHub по HTTPS проверка не охватывает.

Локально из корня репозитория при запущенном Docker выполните

```bash
bash tests/docker.sh 22.04
bash tests/docker.sh 24.04
```
