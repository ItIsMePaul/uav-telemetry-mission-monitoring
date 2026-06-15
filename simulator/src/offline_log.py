# Offline JSONL telemetry logger.

from __future__ import annotations

import json
from pathlib import Path
from types import TracebackType
from typing import Any

from models import TelemetryPacket


class OfflineTelemetryLog:
    # Context-managed writer for contract-shaped telemetry records.

    def __init__(self, path: str | Path) -> None:
        self.path = Path(path)
        self._file = None
        self.packets_written = 0

    def __enter__(self) -> "OfflineTelemetryLog":
        # Create the parent directory here, not in __init__, so constructing the
        # logger remains side-effect free until the caller actually starts using
        # it.
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self._file = self.path.open("w", encoding="utf-8", newline="\n")
        return self

    def __exit__(
        self,
        exc_type: type[BaseException] | None,
        exc: BaseException | None,
        traceback: TracebackType | None,
    ) -> None:
        if self._file is not None:
            self._file.close()
            self._file = None

    def write_packet(self, packet: TelemetryPacket) -> None:
        # Keep offline logs in the same shape as backend payloads.
        self.write_contract_dict(packet.to_contract_dict())

    def write_contract_dict(self, packet: dict[str, Any]) -> None:
        if self._file is None:
            raise RuntimeError("offline telemetry log is not open")

        # Compact JSON keeps JSONL files readable and small. `sort_keys=False`
        # preserves the natural telemetry contract field order.
        self._file.write(json.dumps(packet, separators=(",", ":")) + "\n")
        self._file.flush()
        self.packets_written += 1
