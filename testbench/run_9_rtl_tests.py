import subprocess
import shutil
import re
from pathlib import Path
import numpy as np

# ============================================================
# QNN — AUTOMATED 9-VECTOR RTL TEST
# ============================================================

BASE = Path(__file__).resolve().parent

GOLD_FILE = BASE / "QNN_RTL_GOLDEN_VECTORS.npz"
VECTOR_DIR = BASE / "QNN_TEST_VECTORS"

# ------------------------------------------------------------
# CHANGE THIS ONLY IF YOUR .XPR HAS A DIFFERENT NAME/PATH
# ------------------------------------------------------------

XPR = BASE / "QNN_accelerator.xpr"

NUM_TESTS = 9

print("==============================================")
print("       QNN 9-VECTOR RTL VERIFICATION")
print("==============================================")

# ------------------------------------------------------------
# Check files
# ------------------------------------------------------------

if not GOLD_FILE.exists():
    raise FileNotFoundError(
        f"Golden file not found:\n{GOLD_FILE}"
    )

if not VECTOR_DIR.exists():
    raise FileNotFoundError(
        f"Test-vector folder not found:\n{VECTOR_DIR}\n"
        "Run generate_test_input.py first."
    )

if not XPR.exists():
    raise FileNotFoundError(
        f"Vivado project not found:\n{XPR}"
    )

# ------------------------------------------------------------
# Load expected results
# ------------------------------------------------------------

gold = np.load(GOLD_FILE)

labels = gold["labels"]
expected = gold["int8_predictions"]

print("\nExpected INT8 results:")
print("----------------------------------------------")

for i in range(NUM_TESTS):
    print(
        f"TEST {i+1}: "
        f"TRUE={int(labels[i])} "
        f"EXPECTED={int(expected[i])}"
    )

# ------------------------------------------------------------
# Find original input.mem
# ------------------------------------------------------------

possible_inputs = [
    BASE / "input.mem",
    BASE / "QNN_accelerator.srcs" / "sources_1" / "new" / "input.mem",
]

input_mem = None

for p in possible_inputs:
    if p.exists():
        input_mem = p
        break

if input_mem is None:
    raise FileNotFoundError(
        "Could not find input.mem.\n"
        "Expected it near the Vivado project."
    )

print("\nUsing input file:")
print(input_mem)

# ------------------------------------------------------------
# Backup original input.mem
# ------------------------------------------------------------

backup = input_mem.with_suffix(".mem.backup")

shutil.copy2(input_mem, backup)

print("\nOriginal input.mem backed up.")

# ------------------------------------------------------------
# Results
# ------------------------------------------------------------

results = []

try:

    for test in range(NUM_TESTS):

        vector_file = VECTOR_DIR / f"input_test_{test+1}.mem"

        if not vector_file.exists():
            raise FileNotFoundError(vector_file)

        print("\n==============================================")
        print(f"                 TEST {test+1}")
        print("==============================================")

        # Replace input.mem with current test vector
        shutil.copy2(vector_file, input_mem)

        print(
            f"Input vector : input_test_{test+1}.mem"
        )

        print(
            f"TRUE         : {int(labels[test])}"
        )

        print(
            f"EXPECTED RTL : {int(expected[test])}"
        )

        # ----------------------------------------------------
        # Run Vivado simulation
        # ----------------------------------------------------

        vivado = (
            r"C:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat"
        )

        tcl_script = BASE / "run_single_test.tcl"

        tcl_script.write_text(
            f'''
open_project {{{XPR}}}

set_property top tb_qnn_top [get_filesets sim_1]

launch_simulation

run all

close_sim

close_project
''',
            encoding="utf-8"
        )

        print("\nRunning Vivado simulation...")

        process = subprocess.run(
            [
                vivado,
                "-mode",
                "batch",
                "-source",
                str(tcl_script),
            ],
            cwd=str(BASE),
            capture_output=True,
            text=True
        )

        output = process.stdout + process.stderr

        # ----------------------------------------------------
        # Extract prediction
        #
        # The existing testbench is expected to print
        # the final prediction.
        # ----------------------------------------------------

        prediction = None

        patterns = [
            r"Final prediction\s*=\s*(\d+)",
            r"final prediction\s*=\s*(\d+)",
            r"Prediction\s*=\s*(\d+)",
            r"PREDICTION\s*=\s*(\d+)",
            r"prediction\s*=\s*(\d+)",
        ]

        for pattern in patterns:
            match = re.search(pattern, output)

            if match:
                prediction = int(match.group(1))
                break

        # ----------------------------------------------------
        # If prediction wasn't found, print useful output
        # ----------------------------------------------------

        if prediction is None:

            print("\nCould not automatically find prediction.")

            print("\nLast simulation output:")
            print("----------------------------------------------")

            lines = output.splitlines()

            for line in lines[-40:]:
                print(line)

            results.append(
                {
                    "test": test + 1,
                    "true": int(labels[test]),
                    "expected": int(expected[test]),
                    "rtl": None,
                    "result": "UNKNOWN",
                }
            )

            continue

        # ----------------------------------------------------
        # Compare
        # ----------------------------------------------------

        expected_prediction = int(expected[test])

        if prediction == expected_prediction:
            result = "PASS"
        else:
            result = "FAIL"

        print(
            f"\nRTL prediction : {prediction}"
        )

        print(
            f"Expected       : {expected_prediction}"
        )

        print(
            f"RESULT         : {result}"
        )

        results.append(
            {
                "test": test + 1,
                "true": int(labels[test]),
                "expected": expected_prediction,
                "rtl": prediction,
                "result": result,
            }
        )

finally:

    # --------------------------------------------------------
    # ALWAYS restore original input.mem
    # --------------------------------------------------------

    if backup.exists():
        shutil.copy2(backup, input_mem)
        backup.unlink()

    print("\nOriginal input.mem restored.")

# ------------------------------------------------------------
# Final summary
# ------------------------------------------------------------

print("\n")
print("==============================================")
print("             FINAL RTL RESULTS")
print("==============================================")

print(
    f"{'TEST':<8}"
    f"{'TRUE':<8}"
    f"{'EXPECTED':<12}"
    f"{'RTL':<8}"
    f"{'RESULT':<10}"
)

print("----------------------------------------------")

passed = 0

for r in results:

    rtl = (
        str(r["rtl"])
        if r["rtl"] is not None
        else "-"
    )

    print(
        f"{r['test']:<8}"
        f"{r['true']:<8}"
        f"{r['expected']:<12}"
        f"{rtl:<8}"
        f"{r['result']:<10}"
    )

    if r["result"] == "PASS":
        passed += 1

print("----------------------------------------------")

print(
    f"\nRTL TESTS PASSED: {passed}/{NUM_TESTS}"
)

if passed == NUM_TESTS:
    print("\n==============================================")
    print("        ALL 9 RTL TESTS PASSED")
    print("==============================================")
else:
    print("\n==============================================")
    print("        SOME RTL TESTS NEED CHECKING")
    print("==============================================")

print("\nOriginal input.mem has been restored.")