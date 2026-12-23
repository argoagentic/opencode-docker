# OpenCode Docker

Неофициальные Docker-образы OpenCode для Docker Desktop и Docker на Linux: `slim` (305 МБ) и `full` (679 МБ, Node.js, Python, Bun). Исходный код OpenCode: https://github.com/anomalyco/opencode.

## Запуск за 5 шагов

1. Запустите Docker Desktop (Windows) или Docker (Linux).

2. Скачайте образ:

```powershell
docker pull ghcr.io/argoagentic/opencode-docker:latest
```

Для полного образа используйте тег `:full`.

3. Запустите контейнер из папки проекта.

Windows PowerShell:

```powershell
$work = (Get-Location).Path
docker run -d --name opencode --restart unless-stopped `
  --add-host host.docker.internal:host-gateway `
  -p 127.0.0.1:4096:4096 `
  -v opencode-home:/home/opencode `
  -v "${work}:/workspace" `
  -v "C:\:/host/c" `
  -v "${env:USERPROFILE}:/host/home" `
  ghcr.io/argoagentic/opencode-docker:latest
```

Linux:

```bash
docker run -d --name opencode --restart unless-stopped \
  --add-host host.docker.internal:host-gateway \
  -p 127.0.0.1:4096:4096 \
  -e PUID=$(id -u) \
  -e PGID=$(id -g) \
  -v opencode-home:/home/opencode \
  -v "$PWD:/workspace" \
  -v "/:/host/root" \
  -v "$HOME:/host/home" \
  ghcr.io/argoagentic/opencode-docker:latest
```

4. Посмотрите пароль:

```powershell
docker logs opencode
```

5. Откройте `http://127.0.0.1:4096`, логин `opencode`, пароль из логов.

`/workspace` — папка проекта, `/host/c` (Windows) или `/host/root` (Linux) — диски, `/host/home` — профиль пользователя. Настройки, MCP, плагины и обновления хранятся в томе `opencode-home`.
