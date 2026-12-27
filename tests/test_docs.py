"""doc/: the Sphinx project builds, and conf.py names the project consistently."""
import runpy
import sys
from pathlib import Path

import pytest
from sphinx.cmd.build import build_main

DOC = Path(__file__).resolve().parent.parent / "doc"


@pytest.fixture
def isolated_sys_path(monkeypatch):
    # conf.py prepends ../source to sys.path, as Sphinx expects; keep that local to the test.
    monkeypatch.setattr(sys, "path", list(sys.path))


def test_conf_values(isolated_sys_path, monkeypatch):
    monkeypatch.chdir(DOC)
    conf = runpy.run_path(str(DOC / "conf.py"))
    assert conf["project"] == "Vishnefske Examples"
    assert conf["master_doc"] == "index"
    assert conf["extensions"] == ["sphinx.ext.autodoc"]
    assert conf["html_theme"] == "alabaster"
    assert sys.path[0] == str((DOC / ".." / "source").resolve())
    title = conf["DOC_TITLE"]
    assert conf["latex_documents"] == [("index", "WordCount.tex", title, "Harsha", "manual")]
    assert conf["man_pages"] == [("index", "wordcount", title, [conf["author"]], 1)]
    assert conf["texinfo_documents"][0][:3] == ("index", "WordCount", title)


def test_html_build(isolated_sys_path, tmp_path):
    out = tmp_path / "html"
    assert build_main(["-q", "-W", "-b", "html", str(DOC), str(out)]) == 0
    index = (out / "index.html").read_text(encoding="utf-8")
    assert "Vishnefske Examples" in index
    assert 'href="example.html"' in index
    assert (out / "example.html").is_file()
