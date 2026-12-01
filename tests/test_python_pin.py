# /// script
# requires-python = ">=3.12"
# dependencies = ["pytest"]
# ///
"""Tests that the project's Python is pinned to one the lockfile has wheels for.

fillParams runs read_params.py through `uv run --project <repo> python`. With
only `requires-python = ">=3.14"` and no `.python-version`, uv builds the
project venv with the newest CPython it has, so a rig that picked up 3.15
tried to compile pydantic-core (and h5py, tensorstore, ...) from source. That
needs Rust and a compiler, which rigs don't have, so the GUI failed at startup
with 'Could not read parameters'.

These tests pin down that `.python-version` exists, satisfies requires-python,
and that every compiled package in uv.lock ships a Windows wheel for it.

Run with:

    uv run --no-cache --script tests/test_python_pin.py
"""

from __future__ import annotations

import re
import sys
import tomllib
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
PIN_FILE = ROOT / ".python-version"


def read_pin() -> tuple[int, int]:
    text = PIN_FILE.read_text().strip()
    m = re.fullmatch(r"(?:cpython-)?(\d+)\.(\d+)(?:\.\d+)?", text)
    assert m, f".python-version should name a CPython version, got {text!r}"
    return int(m[1]), int(m[2])


def wheel_tags(filename: str) -> tuple[str, str, str]:
    # name-version(-build)?-python-abi-platform.whl
    python, abi, platform = filename.removesuffix(".whl").split("-")[-3:]
    return python, abi, platform


def wheel_fits(filename: str, version: tuple[int, int], platform: str) -> bool:
    """Whether a wheel installs on CPython `version` (GIL build) on `platform`."""
    pythons, abis, platforms = wheel_tags(filename)
    if platform not in platforms.split(".") and platforms != "any":
        return False
    want = f"cp{version[0]}{version[1]}"
    for py in pythons.split("."):
        for abi in abis.split("."):
            if py == want and abi == want:
                return True
            if abi == "abi3" and py.startswith("cp3") and int(py[3:]) <= version[1]:
                return True
            if abi == "none" and py in ("py3", f"py{version[0]}{version[1]}", want):
                return True
    return False


def missing_wheels(lock: dict, version: tuple[int, int], platform: str) -> list[str]:
    """Locked packages with a `platform` binary wheel, but none for `version`."""
    missing = []
    for pkg in lock["package"]:
        files = [w["url"].rsplit("/", 1)[-1] for w in pkg.get("wheels", [])]
        binary = [f for f in files if platform in wheel_tags(f)[2].split(".")]
        if binary and not any(wheel_fits(f, version, platform) for f in files):
            missing.append(f"{pkg['name']}=={pkg['version']}")
    return missing


@pytest.fixture(scope="module")
def lock() -> dict:
    return tomllib.loads((ROOT / "uv.lock").read_text(encoding="utf-8"))


def test_python_version_file_exists():
    assert PIN_FILE.is_file(), (
        ".python-version is missing, so `uv run --project` builds the venv with "
        "the newest CPython installed, which may have no wheels for the lockfile"
    )


def test_pin_satisfies_requires_python():
    pyproject = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))
    spec = pyproject["project"]["requires-python"]
    m = re.fullmatch(r">=\s*(\d+)\.(\d+)", spec)
    assert m, f"update this test for requires-python = {spec!r}"
    assert read_pin() >= (int(m[1]), int(m[2]))


LAUNCHERS = [
    "open_phy.py",
    "open_suite2p.py",
    "open_ibl_atlas.py",
    "prepare_ephys_ibl_data.py",
]


def script_requires_python(path: Path) -> str:
    """requires-python from a PEP 723 `# /// script` header."""
    m = re.search(
        r"(?m)^# /// script\s*$\n(?P<body>(?:^#(?: .*)?$\n)+?)^# ///\s*$",
        path.read_text(encoding="utf-8"),
    )
    assert m, f"{path.name} has no PEP 723 script header"
    body = "\n".join(line[2:] for line in m["body"].splitlines())
    return tomllib.loads(body)["requires-python"]


@pytest.mark.parametrize("name", LAUNCHERS)
def test_launcher_caps_python(name):
    # The launchers resolve fresh, outside uv.lock, on the newest CPython that
    # fits requires-python. On 3.15 that meant compiling h5py (phy), fill-voids
    # (suite2p) and pandas / scikit-image (atlas), so each caps the version.
    spec = script_requires_python(ROOT / "PythonScripts" / name)
    caps = re.findall(r"<\s*(\d+)\.(\d+)", spec)
    assert caps, f"{name}: requires-python = {spec!r} has no upper bound"
    assert read_pin() < (int(caps[0][0]), int(caps[0][1])), (
        f"{name}: requires-python = {spec!r} excludes the pinned {PIN_FILE.read_text().strip()}"
    )


def test_script_requires_python_parses_header(tmp_path):
    p = tmp_path / "s.py"
    p.write_text(
        '# /// script\n# requires-python = ">=3.12,<3.15"\n# dependencies = []\n#\n# ///\nprint()\n'
    )
    assert script_requires_python(p) == ">=3.12,<3.15"


@pytest.mark.parametrize("platform", ["win_amd64"])
def test_lock_has_wheels_for_pin(lock, platform):
    missing = missing_wheels(lock, read_pin(), platform)
    assert not missing, (
        f"uv would build these from source on CPython {'.'.join(map(str, read_pin()))} "
        f"({platform}): {missing}"
    )


@pytest.mark.parametrize(
    ("filename", "expected"),
    [
        ("pydantic_core-2.46.4-cp314-cp314-win_amd64.whl", True),
        ("pydantic_core-2.46.4-cp314-cp314t-win_amd64.whl", False),  # free-threaded
        ("pydantic_core-2.46.4-cp313-cp313-win_amd64.whl", False),
        ("pydantic_core-2.46.4-cp314-cp314-manylinux_2_17_x86_64.whl", False),
        ("cryptography-46.0.0-cp311-abi3-win_amd64.whl", True),
        ("cryptography-46.0.0-cp315-abi3-win_amd64.whl", False),  # abi3 floor too new
        ("pandas-3.0.0-py3-none-any.whl", True),
        ("numpy-2.3.0-cp314-cp314-win_amd64.whl", True),
        ("pywin32-311-cp314-cp314-win32.whl", False),
    ],
)
def test_wheel_fits(filename, expected):
    assert wheel_fits(filename, (3, 14), "win_amd64") is expected


def test_missing_wheels_flags_compiled_package_without_matching_wheel():
    lock = {
        "package": [
            {
                "name": "pydantic-core",
                "version": "2.46.4",
                "wheels": [
                    {"url": "https://x/pydantic_core-2.46.4-cp314-cp314-win_amd64.whl"}
                ],
            },
            {
                "name": "pure",
                "version": "1",
                "wheels": [{"url": "https://x/pure-1-py3-none-any.whl"}],
            },
            {"name": "sdist-only", "version": "1"},
            {
                "name": "linux-only",
                "version": "1",
                "wheels": [
                    {"url": "https://x/l-1-cp315-cp315-manylinux_2_17_x86_64.whl"}
                ],
            },
        ]
    }
    assert missing_wheels(lock, (3, 15), "win_amd64") == ["pydantic-core==2.46.4"]
    assert missing_wheels(lock, (3, 14), "win_amd64") == []


if __name__ == "__main__":
    sys.exit(pytest.main([__file__, "-v"]))
