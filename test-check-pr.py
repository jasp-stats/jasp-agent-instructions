"""Exercise the PR policy on a disposable Git history with no installed hooks."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path


def git(*args):
    subprocess.run(["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                    "-c", "commit.gpgsign=false", "-c", "core.hooksPath=.no-hooks", *args],
                   cwd=repo, check=True)


def commit(message):
    git("add", "-f", ".")
    git("commit", "-qm", message)


def write(name, text=""):
    path = repo / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def compare(expected):
    result = subprocess.run([sys.executable, str(checker), "HEAD^"], cwd=repo,
                            stdout=subprocess.PIPE, text=True)
    assert result.returncode == expected, result.stdout
    return result.stdout


checker = Path(__file__).resolve().with_name("check-pr.py")
with tempfile.TemporaryDirectory() as folder:
    repo = Path(folder)
    git("init", "--template=", "-q")
    write("tests/testthat/test-old.R")
    write("tests/testthat/test-regression-old.R")
    write("tests/testthat/_snaps/verified-case/reference_plotobject/plot.rds")
    write("renv.lock", json.dumps({"Packages": {"testthat": {}}}))
    commit("baseline")

    write("AGENTS.md")
    write("tests/testthat/test-regression-new.R")
    write("tests/testthat/helper-data.R")
    commit("ordinary regression test")
    assert "REVIEW" not in compare(0)

    git("mv", "tests/testthat/test-old.R", "tests/testthat/test-regression-moved.R")
    git("rm", "-q", "tests/testthat/test-regression-old.R")
    write("tests/testthat/_snaps/verified-case/reference_plotobject/plot.rds", "changed")
    write("inst/examples/File with spaces.jasp")
    write("tests/testthat/jaspfiles/other/example.jasp")
    write("R/analysisWrapper.R")
    write("renv.lock", json.dumps({"Packages": {"testthat": {}, "vdiffr": {}}}))
    commit("review only")
    output = compare(0)
    for reason in ("D unclassified", "D regression", "M verified", "A library", "A other",
                   "generated files", "vdiffr"):
        assert reason in output, output
    assert "testthat'" not in output

    write(".claude/rules/example.md")
    write("tests/testthat/test-unknown.R")
    write("tests/testthat/_snaps/regression-new/table.new.json")
    commit("policy violations")
    output = compare(1)
    assert output.count("FAIL") == 3, output
    print("PR checks passed")
