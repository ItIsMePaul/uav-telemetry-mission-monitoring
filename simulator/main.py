from pathlib import Path
import sys


def _add_src_to_path() -> None:
    """Put `simulator/src` at the front of Python's import path.

    The simulator is run from source, so this avoids a packaging/install step.
    """
    src_path = Path(__file__).resolve().parent / "src"
    sys.path.insert(0, str(src_path))


def main() -> int:
    """Run the simulator CLI and return its process exit code."""
    _add_src_to_path()
    from cli import main as cli_main

    return cli_main()


if __name__ == "__main__":
    raise SystemExit(main())
