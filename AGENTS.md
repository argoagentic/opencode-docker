# AGENTS.md

Проект: неофициальные Docker-образы opencode для Docker Desktop и Linux. В репозитории только Docker-обвязка, workflow и документация; исходники opencode лежат в `anomalyco/opencode`.

## Структура

- `docker/Dockerfile`: multi-stage сборка `linux/amd64`, цели `slim` и `full`, загрузка официального релизного бинарника с проверкой SHA256.
- `docker/entrypoint.sh`: `PUID`/`PGID`, распаковка бинарника в `/home/opencode/.opencode/bin/opencode`, выбор более новой версии из тома, перезапуск TUI после обновления, режимы `OPENCODE_MODE=auto|tui|server`, пароль сервера в томе.
- `docker/build.ps1`, `build.sh`, `run.ps1`, `run.sh`, `export.ps1`, `export.sh`, `import.ps1`, `import.sh`: сборка, запуск, перенос образа и тома.
- `docker/OpenCode.cmd`: запуск `run.ps1` двойным кликом из проводника Windows.
- `docker/compose.yaml`, `docker/.env.example`: запуск через Compose.
- `.github/workflows/docker-publish.yml`: публикация в `ghcr.io/argoagentic/opencode-docker` тегов `latest`, `slim`, `full`, `<версия>`, `<версия>-full`.

## Команды

- Сборка: `powershell -ExecutionPolicy Bypass -File .\docker\build.ps1 -Target all -Version latest`.
- Проверка образа: `docker run --rm opencode-docker:slim --version`.
- Сервер: `powershell -ExecutionPolicy Bypass -File .\docker\run.ps1 -NoBuild -Serve`.
- Проверка скриптов: `bash -n` для `docker/*.sh`, `[System.Management.Automation.Language.Parser]::ParseFile` для `docker/*.ps1`.

## Правила

- Образ должен оставаться компактным; новые пакеты добавлять только при необходимости.
- Значения по умолчанию из README (`OPENCODE_MODE=auto`, порты 4096, том `opencode-home`, `PUID`/`PGID=1000`) должны оставаться в образе и скриптах.
- Секреты, конфиги и обновлённый бинарник живут в томе `opencode-home`, не в образе.
- Скрипты хранить с LF и правами `100755` для `.sh`.
- После изменения `Dockerfile` или `entrypoint.sh` пересобрать `slim` и `full` и проверить версию, `PUID`/`PGID`, `serve`, обновление, экспорт и импорт.
- Git remote: `https://github.com/argoagentic/opencode-docker`, ветка `dev`. Локальный email для push: `36089506+argoagentic@users.noreply.github.com`.
