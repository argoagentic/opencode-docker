# OpenCode Docker

Неофициальные Docker-образы OpenCode для Docker Desktop: `slim` (305 МБ) и `full` (679 МБ, Node.js, Python, Bun). Исходный код OpenCode: https://github.com/anomalyco/opencode.

## Запуск за 5 шагов

1. Запустите Docker Desktop и скачайте образ:

```powershell
docker pull ghcr.io/argoagentic/opencode-docker:latest
```

Для полного образа: `docker pull ghcr.io/argoagentic/opencode-docker:full`.

2. Скачайте репозиторий кнопкой Code → Download ZIP и распакуйте или клонируйте:

```powershell
git clone https://github.com/argoagentic/opencode-docker.git
```

3. Откройте PowerShell в папке проекта, который хотите открыть в OpenCode.

4. Запустите TUI:

```powershell
C:\путь\к\opencode-docker\docker\OpenCode.cmd -NoBuild
```

Для полного образа добавьте `-Tag full`:

```powershell
C:\путь\к\opencode-docker\docker\OpenCode.cmd -Tag full -NoBuild
```

5. Для веб-интерфейса запустите:

```powershell
C:\путь\к\opencode-docker\docker\OpenCode.cmd -NoBuild -Serve
```

Откройте `http://127.0.0.1:4096`, логин `opencode`, пароль выводится в консоль.

`/workspace` — папка проекта, `/host/c`, `/host/d`, ... — локальные диски, `/host/home` — профиль пользователя. Настройки, MCP, плагины и обновления хранятся в томе `opencode-home`.
