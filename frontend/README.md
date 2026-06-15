# Frontend

Flutter Web dashboard for UAV telemetry monitoring, fleet visualization, backend-authoritative alerts, mission history, charts, and replay.

## Prerequisites

- Flutter stable.
- Dart SDK compatible with `>=3.3.0 <4.0.0`.
- A running backend at the configured REST/WebSocket URL.

## Supported Platform

The primary supported target is Flutter Web. Local development usually runs with:

```bash
flutter run -d chrome
```

## Architecture

- `lib/main.dart`: app entry point and `ProviderScope`.
- `lib/app/app.dart`: loads saved settings and starts the app-wide Socket.IO connection.
- `lib/app/router.dart`: GoRouter routes.
- `lib/core/network/dio_client.dart`: REST client.
- `lib/core/websocket/socket_controller.dart`: Socket.IO event handling.
- `lib/features/*`: dashboard, fleet, alerts, missions, replay, telemetry, settings.

Riverpod providers own REST repositories, fleet state, active alerts, mission state, selected drone state, and live telemetry routes.

## Backend URL Configuration

Defaults:

- REST API: `http://localhost:3000`
- WebSocket: `http://localhost:3000`

Use the Settings screen to change either URL. For Android emulator use `http://10.0.2.2:3000`. For a physical device on the same LAN, use the host machine LAN address, for example `http://192.168.1.20:3000`.

## Main Screens

- Dashboard: connection banner, fleet summary, live map, selected drone, active alerts.
- Fleet: fleet table and summary.
- Alerts: active backend alerts with severity filters.
- Missions: mission history and fleet run grouping labels.
- Mission details: stats, player, route map, charts, and mission alerts.
- Settings: backend URL, WebSocket URL, and demo mode.

## Commands

```bash
flutter pub get
flutter run -d chrome
flutter analyze
flutter test
flutter build web
```

## Troubleshooting

- WebSocket disconnected: confirm backend is running and the WebSocket URL matches the backend base URL.
- Browser cannot reach backend: confirm backend CORS allows the frontend origin.
- No map tiles: confirm internet access to OpenStreetMap tile servers.
- No live mission updates: hard refresh the browser so the app root starts the socket connection.
- Phone cannot reach `localhost`: use the host machine LAN IP instead.
