"""Regression tests for Phase 02 (DEF-003): Dependency pinning & Python runtime consistency."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
BACKEND = ROOT / "backend"


def _active_lines(path: Path) -> list[str]:
    return [
        line.strip()
        for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.strip().startswith("#")
    ]


def test_def_003_production_requirements_all_exact_pinned():
    lines = _active_lines(BACKEND / "requirements.txt")
    assert lines, "requirements.txt must not be empty"
    for line in lines:
        assert "==" in line, f"Unpinned dependency in requirements.txt: {line}"
        assert "pytest" not in line.lower(), f"Test dependency leaked into production requirements: {line}"


def test_def_003_dev_requirements_include_prod_and_pin_tests():
    lines = _active_lines(BACKEND / "requirements-dev.txt")
    assert "-r requirements.txt" in lines
    test_lines = [line for line in lines if not line.startswith("-r ")]
    assert any(line.startswith("pytest==") for line in test_lines)
    assert any(line.startswith("pytest-asyncio==") for line in test_lines)
    for line in test_lines:
        assert "==" in line, f"Unpinned dependency in requirements-dev.txt: {line}"


def test_def_003_constraints_pinned_and_windows_marker_present():
    lines = _active_lines(BACKEND / "constraints.txt")
    assert len(lines) >= 50
    for line in lines:
        assert "==" in line, f"Unpinned entry in constraints.txt: {line}"
    colorama_lines = [line for line in lines if line.lower().startswith("colorama==")]
    assert colorama_lines and 'sys_platform == "win32"' in colorama_lines[0]


def test_def_003_python_runtime_consistent_across_dockerfile_and_local():
    dockerfile = (BACKEND / "Dockerfile").read_text(encoding="utf-8")
    py_version = (BACKEND / ".python-version").read_text(encoding="utf-8").strip()
    match = re.search(r"^FROM\s+python:(\d+\.\d+)-slim", dockerfile, re.MULTILINE)
    assert match, "Dockerfile must specify python:<major>.<minor>-slim"
    docker_minor = match.group(1)
    assert py_version.startswith(docker_minor + "."), (
        f"Dockerfile Python {docker_minor} mismatches .python-version {py_version}"
    )
    assert "-c constraints.txt" in dockerfile
    # Render uses Docker runtime; ensure no conflicting runtime.txt exists.
    assert not (BACKEND / "runtime.txt").exists()
    assert not (ROOT / "runtime.txt").exists()
