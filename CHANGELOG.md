# Changelog

All notable changes to this project will be documented in this file.

The format follows the spirit of [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses semantic versioning once public releases begin.

## [Unreleased]

### Added

- Public-release documentation, repository hygiene files, CI configuration, and verification scripts.
- Mission lifecycle documentation for single-drone and fleet mission runs.
- Safety and scope documentation for simulation-only use.
- Real application screenshots in `docs/images/`.

### Changed

- Root README now describes the current simulator, backend, database, realtime, and Flutter dashboard architecture.
- Fleet online/offline freshness now uses backend/client receive time instead of simulator packet timestamps, preventing false `LOST` status during slow multi-drone streams.

### Known Gaps

- Mission distance is not yet maintained by backend ingestion.

## [1.0.0] - Unreleased

### Planned Initial Public Release

- Deterministic Python simulator with single-drone and multi-drone scenarios.
- Shared drone type catalog.
- NestJS REST backend with Prisma and PostgreSQL.
- Socket.IO realtime telemetry, fleet, alert, drone status, and mission status events.
- Backend-authoritative alerts and mission lifecycle.
- Flutter Web dashboard with fleet map, selected drone telemetry, alerts, mission history, charts, and replay.
