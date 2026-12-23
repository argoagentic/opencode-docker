# OpenCode Docker

Docker-образы opencode для Docker Desktop и Linux. Два тега: минимальный `slim` и `full` с Node.js, Python и Bun. Образы собраны из официального релизного бинарника opencode и опубликованы в GHCR.

Неофициальная сборка. Проект не связан с командой OpenCode и anomalyco. Исходный код opencode: https://github.com/anomalyco/opencode.

## Образы

| Тег | Размер | Состав |
| --- | --- | --- |
| `latest`, `slim` | 305 МБ | opencode, bash, git, curl, ca-certificates, openssh-client, tar, gzip, less, tini, su-exec |
| `full` | 679 МБ | `slim` плюс Node.js 22, npm, Bun 1.4.4, Python 3.12, pip, uv, ripgrep, jq |

Архитектура: `linux/amd64` (x86_64). Бинарник opencode лежит в образе в сжатом виде и распаковывается в том при первом запуске. Контейнер стартует от root только для `chown` тома, затем сбрасывает права на UID/GID `PUID`/`PGID` (по умолчанию 1000:1000). Внутри работает пользователь `opencode`.

## Быстрый старт из GHCR

Права администратора на хосте не нужны, если Docker Desktop уже установлен и пользователь входит в группу `docker-users`.

Windows:

```powershell
docker pull ghcr.io/argoagentic/opencode-docker:latest
cd docker
.\run.ps1 -Image ghcr.io/argoagentic/opencode-docker:latest -NoBuild
```

Полный образ:

```powershell
docker pull ghcr.io/argoagentic/opencode-docker:full
.\run.ps1 -Image ghcr.io/argoagentic/opencode-docker:full -NoBuild
```

Linux:

```bash
docker pull ghcr.io/argoagentic/opencode-docker:latest
cd docker
./run.sh --image ghcr.io/argoagentic/opencode-docker:latest --no-build
```

Если PowerShell запрещает запуск скриптов, один раз разрешите локальные скрипты для своего пользователя:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

### Запуск двойным кликом

`docker\OpenCode.cmd` запускает TUI без ручного ввода команды. Скрипт создаёт том `opencode-home`, монтирует текущую папку, все локальные диски и профиль пользователя, выбирает существующий образ `opencode-docker:slim` или образ из GHCR, а при их отсутствии загружает `image.tar` из папки `docker`.

Скопируйте папку `docker` из репозитория на компьютер с Docker Desktop и запустите `OpenCode.cmd`. Чтобы открыть в opencode конкретный проект, создайте ярлык на `OpenCode.cmd` и укажите проект в поле «Рабочая папка» ярлыка или запустите скрипт из терминала в нужной папке:

```powershell
C:\путь\к\opencode-docker\docker\OpenCode.cmd
```

Сервер с веб-интерфейсом: `OpenCode.cmd -Serve`.

`run.ps1` создаёт том `opencode-home`, монтирует:

- текущий каталог в `/workspace` (рабочий каталог открывается сразу);
- все локальные диски `C:\`, `D:\`, ... в `/host/c`, `/host/d`, ...;
- профиль пользователя `%USERPROFILE%` в `/host/home`;
- том `opencode-home` в `/home/opencode` (конфиг, авторизация, сессии, плагины, навыки, MCP, бинарник после обновления).

## Сборка из исходников

Windows:

```powershell
git clone https://github.com/argoagentic/opencode-docker.git
cd opencode-docker\docker
.\build.ps1
.\run.ps1
```

`run.ps1` собирает `slim`, если образа ещё нет. Полный образ:

```powershell
.\build.ps1 -Target full
.\run.ps1 -Tag full
```

Контрольная сумма бинарника сверяется с `SHA256SUMS` релиза. `build.ps1` без `-Version` берёт последний стабильный релиз через GitHub API.

Linux и macOS:

```bash
cd docker
./build.sh
./run.sh
```

`run.sh` передаёт `PUID`/`PGID` текущего пользователя, монтирует `/` в `/host/root`, домашний каталог в `/host/home` и текущий каталог в `/workspace`. Полный образ: `./run.sh --full`. Сервер: `./run.sh --serve`.

## Сервер и аргументы opencode

Запуск сервера с веб-интерфейсом:

```powershell
.\run.ps1 -Serve
```

Сервер слушает `127.0.0.1:4096` на хосте. Пароль сервер печатает в лог при старте; свой пароль задаётся переменной `OPENCODE_PASSWORD`, например `$env:OPENCODE_PASSWORD='секрет'; .\run.ps1 -Serve`. Порт меняется через `-Port`.

Произвольные аргументы opencode передаются после параметров скрипта:

```powershell
.\run.ps1 -- --continue
.\run.ps1 -Tag full -- auth login
.\run.ps1 -- bash
```

## Docker Compose

```powershell
cd docker
Copy-Item .env.example .env
# поправить OPENCODE_HOST_HOME и OPENCODE_WORKDIR в .env
docker compose run --rm opencode
```

Запуск сервера через Compose:

```powershell
docker compose run --rm -p 127.0.0.1:4096:4096 opencode serve --hostname 0.0.0.0 --port 4096
```

В `.env.example` значения для Windows и закомментированный пример для Linux.

## Модель по локальной сети

Контейнер использует стандартные настройки opencode: провайдеры, ключи и модели задаются через `opencode auth login` и конфиг в `/home/opencode/.config/opencode`. Ничего не зашито в образ.

Для модели на том же компьютере используйте `host.docker.internal`:

- Ollama: `http://host.docker.internal:11434/v1`
- LM Studio: `http://host.docker.internal:1234/v1`
- vLLM и другие OpenAI-совместимые серверы: `http://host.docker.internal:<порт>/v1`

Для модели на другом компьютере используйте её LAN-адрес, например `http://192.168.1.50:11434/v1`. Скрипты и Compose добавляют `host.docker.internal` через `host-gateway`; исходящая сеть из контейнера не ограничена.

Пример добавления провайдера в `/home/opencode/.config/opencode/opencode.json`:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "provider": {
    "local": {
      "npm": "@ai-sdk/openai-compatible",
      "name": "Local model",
      "options": {
        "baseURL": "http://host.docker.internal:11434/v1"
      },
      "models": {
        "qwen3-coder": {
          "name": "qwen3-coder"
        }
      }
    }
  }
}
```

Точные имена провайдеров и моделей смотрите в выдаче `opencode auth login` и `opencode models`.

## Обновление opencode внутри контейнера

Бинарник opencode хранится в томе: `/home/opencode/.opencode/bin/opencode`. При первом запуске entrypoint распаковывает его из образа. После этого работают штатные способы:

- кнопка обновления в TUI: `Update`, затем `Restart`;
- команда `opencode upgrade` (внутри контейнера или через `.\run.ps1 -- upgrade`).

Обновление ставит новую версию в тот же путь, и она сохраняется в томе. После `Restart` TUI закрывается; entrypoint замечает смену версии и запускает новый TUI в том же контейнере. При пересоздании контейнера из того же образа версия из тома сохраняется. Если пересобрать образ с более новой версией, entrypoint заменит бинарник в томе на версию из образа; если в томе версия новее образа, она останется.

## MCP, плагины, навыки

`opencode` пишет конфиг, авторизацию, сессии, MCP, плагины и навыки в `~/.config/opencode`, `~/.local/share/opencode`, `~/.local/state/opencode`, `~/.cache/opencode`. Эти каталоги входят в том `opencode-home` и переживают пересоздание контейнера:

```powershell
.\run.ps1 -- mcp add ...
.\run.ps1 -- plugin add ...
```

Навыки и инструкции кладите в рабочие каталоги или в `/home/opencode/.config/opencode`. Для MCP на `npx`/`uvx` используйте тег `full`.

## Перенос на другой компьютер

Основной способ: образ плюс архив данных тома.

```powershell
.\export.ps1
```

Скрипт создаёт каталог `opencode-backup-<дата>` с файлами:

- `image.tar` — образ (`docker save`);
- `home.tar.gz` — содержимое тома `opencode-home`;
- `manifest.txt` — имя образа, имя тома, дата.

На другом компьютере:

```powershell
.\import.ps1 -Backup .\opencode-backup-20261223-120000
.\run.ps1
```

`import.ps1` загружает образ (`docker load`), создаёт том и распаковывает данные. Если том уже есть, скрипт остановится; заменить его можно флагом `-Force`.

Перенос через `docker commit`: скрипт коммитит существующий контейнер `opencode` в образ и кладёт его в тот же архив вместе с томом.

```powershell
.\export.ps1 -Commit
```

Вариант с `docker commit` включает в образ изменения файловой системы контейнера, например установленные через `apk` пакеты. Секреты и данные пользователя в образ не попадают: они остаются в `home.tar.gz`. Не публикуйте такой образ в открытый реестр.

На Linux те же операции выполняют `export.sh` и `import.sh`.

## GHCR

Образы публичные, вход в реестр для скачивания не нужен:

- `ghcr.io/argoagentic/opencode-docker:latest` и `:slim` — минимальный образ;
- `ghcr.io/argoagentic/opencode-docker:full` — с инструментами;
- теги с версией opencode: `:<версия>` и `:<версия>-full`.

Workflow `.github/workflows/docker-publish.yml` собирает и публикует образы при изменениях в `docker/`, раз в сутки по расписанию и вручную (`workflow_dispatch`). Он берёт последний стабильный релиз opencode. Для ручной публикации или входа в реестр:

```powershell
docker login ghcr.io -u argoagentic
```

## Сборка вручную

```powershell
docker build --target slim --build-arg OPENCODE_VERSION=2.6.7 -t opencode-docker:slim .\docker
docker build --target full --build-arg OPENCODE_VERSION=2.6.7 -t opencode-docker:full .\docker
```

## Ограничения и безопасность

- Контейнер получает чтение и запись ко всем локальным дискам и профилю пользователя. Модель и инструменты внутри контейнера видят эти файлы. Не подключайте этот образ к недоверенным моделям и не публикуйте порт сервера в LAN без пароля.
- Docker Desktop на Windows требует, чтобы пользователь входил в группу `docker-users`; назначение в группу делает администратор один раз при установке. Дальше права администратора не нужны.
- Docker Desktop может попросить разрешить доступ к дискам в Settings → Resources → File sharing.
- На Linux при UID, отличном от 1000, используйте `run.sh` или задайте `PUID`/`PGID`; entrypoint выставит владельца тома.
- В образе нет systemd и SSH-сервера. SSH-клиент `git` читает ключи из `/home/opencode/.ssh`. Ключи из `/host/home/.ssh` он не увидит, пока вы их не скопируете в том: `.\run.ps1 -- bash -c 'mkdir -p ~/.ssh && cp /host/home/.ssh/id_ed25519 ~/.ssh/ && chmod 600 ~/.ssh/id_ed25519'`. Для `ssh-agent` пробросьте сокет явно.
- Версия opencode в образе задаётся при сборке; обновление внутри контейнера сохраняется в томе. Для публикации нового образа workflow пересобирает теги из последнего стабильного релиза.
