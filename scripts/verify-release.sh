#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

section() {
  printf '\n==> %s\n' "$1"
}

section "Simulator tests"
cd "$ROOT_DIR/simulator"
python -m pytest

section "Backend typecheck"
cd "$ROOT_DIR/backend"
npm run typecheck

section "Backend tests"
npm test

section "Backend build"
npm run build

section "Prisma validation"
npx prisma validate

section "Flutter analyze"
cd "$ROOT_DIR/frontend"
flutter analyze

section "Flutter tests"
flutter test

section "Flutter Web build"
flutter build web

section "Release verification complete"
