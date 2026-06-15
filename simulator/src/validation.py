# Validation helpers for user-editable simulator JSON files.

from __future__ import annotations

from collections.abc import Mapping, Sequence
from typing import Any


class ScenarioValidationError(ValueError):
    pass


class ProfileValidationError(ValueError):
    pass


def require_mapping(value: Any, path: str) -> Mapping[str, Any]:
    # Accept Mapping so tests can pass dict-like objects too.
    if not isinstance(value, Mapping):
        raise ScenarioValidationError(f"{path} must be an object")
    return value


def require_list(value: Any, path: str) -> Sequence[Any]:
    # Strings are also sequences in Python, but they are not valid JSON arrays
    # for our purposes. Reject them explicitly through the list/tuple check.
    if not isinstance(value, list):
        raise ScenarioValidationError(f"{path} must be an array")
    return value


def require_field(data: Mapping[str, Any], field_name: str, path: str) -> Any:
    # Centralizing required-field checks gives every missing key the same clear
    # error format.
    if field_name not in data:
        raise ScenarioValidationError(f"{path}.{field_name} is required")
    return data[field_name]


def require_string(value: Any, path: str) -> str:
    # Empty strings are almost always configuration mistakes for IDs, modes, and
    # URLs, so this helper rejects blank values too.
    if not isinstance(value, str) or not value.strip():
        raise ScenarioValidationError(f"{path} must be a non-empty string")
    return value


def require_int(value: Any, path: str) -> int:
    # bool is a subclass of int in Python, but accepting true/false for seconds
    # or seeds would hide mistakes in JSON files.
    if isinstance(value, bool) or not isinstance(value, int):
        raise ScenarioValidationError(f"{path} must be an integer")
    return value


def require_bool(value: Any, path: str) -> bool:
    # JSON booleans map cleanly to Python bool. We keep this strict because
    # strings like "true" would make profile files look valid while changing
    # behavior in surprising ways.
    if not isinstance(value, bool):
        raise ScenarioValidationError(f"{path} must be a boolean")
    return value


def require_number(value: Any, path: str) -> float:
    # Convert JSON ints/floats to one numeric type for simulator math.
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ScenarioValidationError(f"{path} must be a number")
    return float(value)


def require_non_negative_int(value: Any, path: str) -> int:
    number = require_int(value, path)
    if number < 0:
        raise ScenarioValidationError(f"{path} must be greater than or equal to 0")
    return number


def require_positive_int(value: Any, path: str) -> int:
    number = require_int(value, path)
    if number <= 0:
        raise ScenarioValidationError(f"{path} must be greater than 0")
    return number


def require_positive_number(value: Any, path: str) -> float:
    number = require_number(value, path)
    if number <= 0:
        raise ScenarioValidationError(f"{path} must be greater than 0")
    return number


def require_non_negative_number(value: Any, path: str) -> float:
    number = require_number(value, path)
    if number < 0:
        raise ScenarioValidationError(f"{path} must be greater than or equal to 0")
    return number


def require_latitude(value: Any, path: str) -> float:
    latitude = require_number(value, path)
    if latitude < -90 or latitude > 90:
        raise ScenarioValidationError(f"{path} must be between -90 and 90")
    return latitude


def require_longitude(value: Any, path: str) -> float:
    longitude = require_number(value, path)
    if longitude < -180 or longitude > 180:
        raise ScenarioValidationError(f"{path} must be between -180 and 180")
    return longitude


def require_percentage(value: Any, path: str) -> float:
    percentage = require_number(value, path)
    if percentage < 0 or percentage > 100:
        raise ScenarioValidationError(f"{path} must be between 0 and 100")
    return percentage
