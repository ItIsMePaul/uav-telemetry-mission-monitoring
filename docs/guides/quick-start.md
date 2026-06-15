# Quick Start

This guide starts PostgreSQL, the backend, the simulator, and the Flutter Web dashboard for a local simulation run.

## Prerequisites

- Docker with Compose.
- Node.js 22 or another current LTS compatible with the backend.
- npm.
- Python 3.11 or newer.
- Flutter stable.

## 1. PostgreSQL

Bash:

```bash
cd backend
docker compose up -d postgres
```

PowerShell:

```powershell
cd backend
docker compose up -d postgres
```

The database is exposed on host port `5433`.

## 2. Backend

Bash:

```bash
cd backend
cp .env.example .env
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
npm run start:dev
```

PowerShell:

```powershell
cd backend
Copy-Item .env.example .env
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
npm run start:dev
```

Check health:

```bash
curl http://localhost:3000/health
```

PowerShell:

```powershell
Invoke-RestMethod -Uri "http://localhost:3000/health" -Method Get
```

## 3. Frontend

In a second terminal:

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

The default REST and WebSocket URLs are `http://localhost:3000`.

## 4. First Single-Drone Run

In a third terminal:

```bash
cd simulator
python -m pip install -r requirements.txt
python main.py --scenario scenarios/single_random.json --duration-sec 60
```

Expected result:

- One drone appears on the dashboard map.
- Fleet summary shows active drone count.
- Selected-drone telemetry updates.
- Mission history receives the run after lifecycle events.

## 5. First Multi-Drone Run

```bash
cd simulator
python main.py --scenario scenarios/multi_drone_random.json --duration-sec 60
```

Expected result:

- Multiple drone markers move independently.
- Each drone has its own route.
- The backend creates one fleet mission parent and one child mission per drone.

## Useful Verification Commands

Simulator:

```bash
cd simulator
python -m pytest
```

Backend:

```bash
cd backend
npm run typecheck
npm test
npm run build
npx prisma validate
```

Frontend:

```bash
cd frontend
flutter analyze
flutter test
flutter build web
```
