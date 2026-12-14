# TaskMind frontend deployment

## Build and run with Docker

Run `docker compose up -d --build`.

The web app is served on `127.0.0.1:8080`. In the combined VPS setup, Caddy terminates HTTPS and routes `/health`, `/workflows`, and `/api` to the backend while serving the rest from this container.

To build for a separate API origin, pass a deployment value:

```powershell
docker compose build --build-arg TASKMIND_API_URL=https://api.example.com
```
