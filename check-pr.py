"""Run from a module checkout: python path/to/check-pr.py BASE [HEAD].

Compare two Git trees. Exit 1 for policy violations, 0 for review-only findings.
"""
import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

# module-files/gitignore uses literal root paths and directory prefixes.
rules = (Path(__file__).parent / "module-files/gitignore").read_text().splitlines()
agent_paths = [line[1:] for line in rules if line.startswith("/")]
tools = {"jaspTools", "jaspSyntax", "testthat", "vdiffr"}
groups = ("library", "verified", "other", "regression")


def git(*args):
    return subprocess.check_output(["git", *args]).decode("utf-8", "surrogateescape")


def test_group(path):
    if path.startswith("inst/examples/") and path.lower().endswith(".jasp"):
        return "library"
    if not path.startswith("tests/testthat/"):
        return None
    name = path[len("tests/testthat/"):]
    if name.startswith("jaspfiles/"):
        group = name.split("/")[1]
        return group if group in groups else "unclassified"
    if name.startswith("_snaps/"):
        stem = name.split("/")[1]
    elif re.fullmatch(r"test[^/]*\.[Rr]", name):
        stem = name[5:-2] if name.startswith("test-") else ""
    else:
        return None
    group, _, suffix = stem.partition("-")
    return group if group in groups and suffix.strip() else "unclassified"


def locked_tools(rev):
    if not git("ls-tree", rev, "--", "renv.lock"):
        return set()
    return tools.intersection(json.loads(git("show", rev + ":renv.lock"))["Packages"])


def check(base, head):
    # A move out of a protected group must still report the original deletion.
    fields = git("diff", "--no-renames", "--name-status", "-z", base, head, "--").split("\0")
    counts = Counter()
    failures = 0

    def report(kind, reason, path):
        nonlocal failures
        failures += kind == "FAIL"
        print(f"{kind}  {reason}  {ascii(path)}")

    for change, path in zip(fields[::2], fields[1::2]):
        deleted = change == "D"
        if not deleted and any(path == p.rstrip("/") or (p.endswith("/") and path.startswith(p))
                               for p in agent_paths):
            report("FAIL", "shared or personal agent file", path)
        if path.startswith("tests/testthat/") and ".new." in path.split("/")[-1] and not deleted:
            report("FAIL", "snapshot candidate", path)
            continue

        group = test_group(path)
        if group:
            counts[group] += 1
            if group == "unclassified" and change == "A" and re.fullmatch(r"tests/testthat/test[^/]*\.[Rr]", path):
                report("FAIL", "new test needs a group", path)
            elif group != "regression" or deleted:
                report("REVIEW", f"{change} {group}", path)

        if path == "renv.lock":
            for package in sorted(locked_tools(head) - locked_tools(base)):
                report("REVIEW", "new test dependency", package)
        if (path.startswith(("man/", "po/", "inst/po/", "inst/qml/translations/"))
                or re.fullmatch(r"R/.*Wrapper\.R", path) or path == "NAMESPACE"):
            report("REVIEW", "check generated files and exports", path)

    print("Changed test and reference files (moves count twice)")
    print("  ".join(f"{group}={counts[group]}" for group in (*groups, "unclassified")))
    return int(bool(failures))


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3):
        sys.exit("Usage: check-pr.py BASE [HEAD]")
    base, head = [git("rev-parse", "--verify", "--end-of-options", rev + "^{commit}").strip()
                  for rev in (sys.argv[1], sys.argv[2] if len(sys.argv) == 3 else "HEAD")]
    sys.exit(check(base, head))
