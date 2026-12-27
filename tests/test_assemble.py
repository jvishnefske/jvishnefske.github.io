"""scripts/assemble.sh for the static sites, run with --no-fetch against local checkouts."""
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "assemble.sh"


def assemble(*args):
    return subprocess.run(
        ["bash", str(SCRIPT), *args], capture_output=True, text=True, timeout=60, check=False
    )


@pytest.fixture
def sources(tmp_path):
    src = tmp_path / "src"
    (src / "cam" / ".git").mkdir(parents=True)
    (src / "cam" / ".git" / "HEAD").write_text("ref: refs/heads/gh-pages\n")
    (src / "cam" / "index.html").write_text("<h1>cam</h1>")
    for site in ("guitar", "starhold"):
        (src / site / "docs").mkdir(parents=True)
        (src / site / "docs" / "index.html").write_text(f"<h1>{site}</h1>")
        (src / site / "README.md").write_text("not published")
    return src


def test_help_lists_every_site():
    result = assemble("--help")
    assert result.returncode == 0
    assert result.stdout.startswith("Usage: assemble.sh [options]")
    assert "Valid: hub SoftwareDefinedRadio aludaModelBasedDevelopment webCAM mobileLlm middleware cam guitar starhold" in result.stdout


def test_unknown_option_is_a_usage_error():
    result = assemble("--bogus")
    assert result.returncode == 2
    assert "Unknown option: --bogus" in result.stderr


def test_static_sites_are_assembled_from_local_checkouts(sources, tmp_path):
    out = tmp_path / "out"
    result = assemble("--no-fetch", "--static-only", "--src-dir", str(sources), "--out-dir", str(out))
    assert result.returncode == 0, result.stderr
    assert (out / "index.html").read_bytes() == (ROOT / "index.html").read_bytes()
    assert (out / ".nojekyll").is_file()
    assert (out / "cam" / "index.html").read_text() == "<h1>cam</h1>"
    assert not (out / "cam" / ".git").exists()
    assert (out / "guitar" / "index.html").read_text() == "<h1>guitar</h1>"
    assert not (out / "guitar" / "README.md").exists()
    assert (out / "starhold" / "index.html").read_text() == "<h1>starhold</h1>"
    assert "Succeeded (4): hub cam guitar starhold" in result.stdout


def test_missing_checkout_stops_the_build(tmp_path):
    result = assemble("--no-fetch", "--sites", "cam", "--src-dir", str(tmp_path / "none"), "--out-dir", str(tmp_path / "out"))
    assert result.returncode != 0
    assert "source directory missing (and --no-fetch set)" in result.stderr


def test_best_effort_keeps_going_and_reports_failures(sources, tmp_path):
    (sources / "guitar" / "docs" / "index.html").unlink()
    (sources / "guitar" / "docs").rmdir()
    out = tmp_path / "out"
    result = assemble("--no-fetch", "--best-effort", "--sites", "guitar,cam,nosuch",
                      "--src-dir", str(sources), "--out-dir", str(out))
    assert result.returncode == 1
    assert "guitar/docs directory missing" in result.stderr
    assert "Unknown site: nosuch" in result.stderr
    assert "Succeeded (1): cam" in result.stdout
    assert "Failed    (2): guitar nosuch" in result.stdout
    assert (out / "cam" / "index.html").is_file()
