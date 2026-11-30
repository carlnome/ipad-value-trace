import os
from pathlib import Path
import subprocess
import tempfile
import unittest


class FirstCheckTests(unittest.TestCase):
    def test_engine_on_observations_only(self):
        root = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as scratch:
            case = Path(scratch) / "cases"
            subprocess.run(
                [os.environ.get("CC", "cc"), "-std=c11", "-Wall", "-Wextra", "-Werror",
                 "-I", str(root / "Examples/iPad"),
                 str(root / "Tests/CI/first_check_cases.c"), "-o", str(case)], check=True,
            )
            subprocess.run([str(case)], check=True)
