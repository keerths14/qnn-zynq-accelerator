#!/usr/bin/env python3
"""
Master Vitis 2025.2 Build Script for QNN Zynq-7000 SoC Accelerator
Creates/updates platform, imports sources, compiles application, and exports QNN_DEMO_FINAL.elf.

Usage: vitis -s D:/QNN_PROJECT_FINAL/08_VITIS/build_vitis_final.py
"""

import os
import shutil
from pathlib import Path
import vitis

print("======================================================================")
print("  STARTING VITIS 2025.2 STANDALONE PLATFORM & APPLICATION BUILD")
print("======================================================================")

base_dir = Path("D:/QNN_PROJECT_FINAL").resolve()
vitis_dir = base_dir / "08_VITIS"
workspace_dir = vitis_dir / "workspace"
source_dir = vitis_dir / "src"
deliverables_dir = base_dir / "13_FINAL_DELIVERABLES"

xsa_path = deliverables_dir / "XSA" / "QNN_PLATFORM_FINAL.xsa"
if not xsa_path.is_file():
    alt_xsa = base_dir / "06_VIVADO" / "OUTPUT" / "QNN_platform.xsa"
    if alt_xsa.is_file():
        xsa_path = alt_xsa
    else:
        raise FileNotFoundError(f"Hardware platform XSA not found at: {xsa_path}")

print(f"Base Directory       : {base_dir}")
print(f"Vitis Workspace Dir  : {workspace_dir}")
print(f"Source Directory     : {source_dir}")
print(f"Target Hardware XSA  : {xsa_path}")

req_sources = ["main.c", "platform.c", "platform.h", "qnn_axi.h", "qnn_test_vectors.h"]
for src in req_sources:
    src_file = source_dir / src
    if not src_file.is_file():
        raise FileNotFoundError(f"Required source file missing: {src_file}")
    print(f"  Source file: {src:<20} ({src_file.stat().st_size} bytes)")

client = vitis.create_client()
try:
    print(f"\n--- [Step 1] Setting Vitis Workspace: {workspace_dir} ---")
    client.set_workspace(path=str(workspace_dir))

    # Check if platform already exists
    try:
        platform = client.get_component(name="qnn_platform")
        print("Existing platform component found.")
    except Exception:
        print("Creating new platform component...")
        platform = client.create_platform_component(
            name="qnn_platform",
            hw_design=str(xsa_path),
            os="standalone",
            cpu="ps7_cortexa9_0"
        )
        platform.build()

    platform_xpfm = client.find_platform_in_repos("qnn_platform")
    if not platform_xpfm:
        raise RuntimeError("Platform XPFM not found in repository")
    print(f"Using Platform XPFM: {platform_xpfm}")

    # Check if application already exists
    try:
        app = client.get_component(name="qnn_demo")
        print("Existing application component found.")
    except Exception:
        print("Creating application component...")
        app = client.create_app_component(
            name="qnn_demo",
            platform=platform_xpfm,
            domain="standalone_ps7_cortexa9_0",
            template="empty_application",
        )

    print("\n--- [Step 2] Synchronizing Source Files to Component ---")
    dest_src = workspace_dir / "qnn_demo" / "src"
    dest_src.mkdir(parents=True, exist_ok=True)
    for f in req_sources:
        shutil.copy2(source_dir / f, dest_src / f)
    # Remove any stale objects or CMake cache in build dir
    build_dir = workspace_dir / "qnn_demo" / "build"
    if build_dir.exists():
        shutil.rmtree(build_dir, ignore_errors=True)

    print("\n--- [Step 3] Building Application: qnn_demo ---")
    app.build()
    print("Application build completed successfully.")

    print("\n--- [Step 4] Locating and Exporting ELF Artifact ---")
    elf_candidates = list(workspace_dir.glob("**/qnn_demo.elf"))
    if not elf_candidates:
        raise FileNotFoundError("qnn_demo.elf could not be found in workspace")

    built_elf = elf_candidates[0]
    out_elf = deliverables_dir / "ELF" / "QNN_DEMO_FINAL.elf"
    out_elf.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(built_elf, out_elf)
    shutil.copy2(built_elf, vitis_dir / "qnn_demo.elf")

    print(f"Built ELF size: {built_elf.stat().st_size} bytes")
    print(f"Exported final ELF to: {out_elf}")

    # Copy sources to deliverables
    vitis_deliv = deliverables_dir / "VITIS"
    vitis_deliv.mkdir(parents=True, exist_ok=True)
    for src in req_sources:
        shutil.copy2(source_dir / src, vitis_deliv / src)

    print("\n======================================================================")
    print("  VITIS SOFTWARE BUILD COMPLETED SUCCESSFULLY!")
    print(f"  Target ELF Deliverable: {out_elf}")
    print("======================================================================")

finally:
    vitis.dispose()
