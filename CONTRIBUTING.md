# Contributing

Thanks for helping improve this simulation-only UAV telemetry monitoring project. Contributions should stay within the scope of simulated telemetry, diagnostics, visualization, documentation, and portfolio-quality engineering practice.

## Prerequisites

- Docker with Compose.
- Node.js 22 or a current LTS compatible with the backend.
- npm.
- Python 3.11 or newer.
- Flutter stable.

## Repository Setup

1. Read [README.md](README.md) and [docs/guides/quick-start.md](docs/guides/quick-start.md).
2. Copy `backend/.env.example` to `backend/.env` for local development.
3. Start PostgreSQL from `backend/` with `docker compose up -d postgres`.
4. Install component dependencies only in the component folders that need them.

## Component Commands

Simulator:

```bash
cd simulator
python -m pip install -r requirements.txt
python -m pytest
```

Backend:

```bash
cd backend
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
npm run typecheck
npm test
npm run build
npx prisma validate
```

Frontend:

```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter build web
```

## Branch Naming

Use short descriptive names such as:

- `feature/mission-distance`
- `fix/socket-reconnect`
- `docs/readme-updates`
- `ci/frontend-checks`

## Tests and Formatting

- Run the relevant tests before opening a pull request.
- Do not commit generated dependency folders or build outputs.
- Let the native tools own formatting: TypeScript/Nest, Dart/Flutter, and Python should remain idiomatic for their ecosystems.
- If REST routes, WebSocket events, telemetry packets, Prisma models, or shared contracts change, update documentation in the same change.

## Pull Requests

Pull requests should include:

- Summary of the change.
- Affected components.
- Any API, WebSocket, Prisma, or contract changes.
- Screenshots only when real UI behavior changed.
- Tests/builds run.
- Documentation updates.
- Safety/scope confirmation.

## Bug Reports

Use the bug report issue template. Include reproduction steps, expected behavior, actual behavior, logs with secrets removed, and environment details.

## Secrets and Generated Files

Never commit:

- `.env` files.
- API keys, tokens, private keys, or real credentials.
- Database dumps.
- Generated dependency folders.
- Build outputs.
- JSONL telemetry logs or local simulator output.

## Safe Scope

This repository must not add real aircraft control, targeting, weapons integration, operational navigation commands, or safety-critical automation. Keep it simulation-only.
