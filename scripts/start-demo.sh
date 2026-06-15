#!/usr/bin/env bash
set -euo pipefail

cat <<'EOF'
UAV Telemetry Mission Monitoring demo commands

Run each command in a separate terminal:

1. PostgreSQL
   cd backend
   docker compose up -d postgres

2. Backend
   cd backend
   npm run start:dev

3. Flutter Web
   cd frontend
   flutter run -d chrome

4. Multi-drone alert scenario
   cd simulator
   python main.py --scenario scenarios/multi_drone_alert_demo.json --duration-sec 120

This helper prints commands only. It does not start or kill long-running processes.
EOF
