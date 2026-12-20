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


def compare(expected, *args):
    result = subprocess.run([sys.executable, str(checker), "HEAD^", *args], cwd=repo,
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
    write("DESCRIPTION", "Package: example\nVersion: 0.99.1\n")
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
    commit("review only")
    output = compare(0)
    for reason in ("D unclassified", "D regression", "M verified", "A library", "A other",
                   "generated files"):
        assert reason in output, output
    assert "testthat'" not in output

    write(".claude/rules/example.md")
    write("tests/testthat/test-unknown.R")
    write("tests/testthat/_snaps/regression-new/table.new.json")
    commit("policy violations")
    output = compare(1)
    assert output.count("FAIL") == 3, output
    write("renv.lock", json.dumps({"Packages": dict.fromkeys(
        ["testthat", "vdiffr", "jaspTools", "jaspSyntax"], {})}))
    commit("test-only packages")
    output = compare(1)
    assert output.count("FAIL") == 3 and "testthat'" not in output
    write("renv.lock", '{"Packages": {}}')
    commit("remove testing tools")
    compare(0)
    write("renv.lock", '{"Packages": {"testthat": {}}}')
    commit("testthat reintroduced")
    assert "FAIL  new test dependency  'testthat'" in compare(1)

    write("inst/qml/Form.qml")
    commit("form change")
    assert "NEWS" in compare(0) and "patch" not in compare(0)
    assert "patch" in compare(0, "--bug-fix")
    write("R/fit.R")
    write("NEWS.md", "# example (development version)\n- Fixed fit\n")
    write("DESCRIPTION", "Version: 0.99.1.1")
    commit("correct fix")
    assert "REVIEW" not in compare(0, "--bug-fix")
    write("src/fit.cpp")
    write("DESCRIPTION", "Version: 0.99.1.3")
    git("rm", "-q", "NEWS.md")
    commit("double bump and deleted NEWS")
    output = compare(0, "--bug-fix")
    assert "patch" in output and "NEWS" in output
    for version in ("0.99.2.0", "0.100.0.0"):
        write("DESCRIPTION", "Version: " + version)
        commit("release")
        assert "beta or release" in compare(0)
    write("po/en.po")
    write("R/aWrapper.R")
    write("README.md")
    commit("maintenance")
    output = compare(0, "--bug-fix")
    assert "NEWS" not in output and "patch" not in output
    workflow = ".github/workflows/tests.yml"
    write(workflow, "runs-on: ubuntu-latest")
    write(".github/actions/setup/action.yml")
    for path in (".github/CODEOWNERS", "CODEOWNERS", "docs/CODEOWNERS"):
        write(path)
    commit("new automation and owners")
    assert compare(1).count("FAIL") == 5
    assert compare(0, "--ci-change").count("REVIEW") == 5
    write(workflow, "runs-on: self-hosted")
    git("rm", "-q", ".github/actions/setup/action.yml")
    commit("runner change and action removal")
    assert compare(1).count("FAIL") == 2
    git("mv", workflow, "moved.yml")
    write("tests/testthat/test-unclassified.R")
    commit("move out of workflows and unrelated policy failure")
    assert compare(1).count("FAIL") == 2
    output = compare(1, "--ci-change")
    assert output.count("FAIL") == 1 and workflow in output
    print("PR checks passed")
