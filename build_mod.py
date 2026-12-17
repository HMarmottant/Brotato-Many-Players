import os
import shutil
import sys
import zipfile

WORKSPACE_DIR = r"e:\Documents\Code\Brotato 8p"
SRC_DIR = os.path.join(WORKSPACE_DIR, "mods-unpacked")
OUT_ZIP = os.path.join(WORKSPACE_DIR, "Brotato8P-MorePlayers.zip")
WORKSHOP_UPLOAD_DIR = os.path.join(WORKSPACE_DIR, "workshop_upload")
WORKSHOP_TEST_DIR = r"E:\SteamLibrary\steamapps\workshop\content\1942280\3844137052"
GAME_MODS_DIR = r"E:\SteamLibrary\steamapps\common\Brotato\mods"

# Dev-only test harnesses excluded from release zips (pass --dev to include them)
DEV_ONLY_FILES = {
    "parity_runner.gd",
    "crash_runner.gd",
}


def build_zip(include_dev: bool = False):
    with zipfile.ZipFile(OUT_ZIP, "w", zipfile.ZIP_DEFLATED) as zf:
        for root, dirs, files in os.walk(SRC_DIR):
            for file in sorted(files):
                if not include_dev and file in DEV_ONLY_FILES:
                    continue
                full_path = os.path.join(root, file)
                rel_path = os.path.relpath(full_path, WORKSPACE_DIR).replace("\\", "/")
                zf.write(full_path, rel_path)
    mode_label = "DEV" if include_dev else "RELEASE"
    print(f"Built {OUT_ZIP} ({mode_label})")

    os.makedirs(WORKSHOP_UPLOAD_DIR, exist_ok=True)
    dest_upload = os.path.join(WORKSHOP_UPLOAD_DIR, "Brotato8P-MorePlayers.zip")
    shutil.copy2(OUT_ZIP, dest_upload)
    print(f"Copied to {dest_upload}")

    if include_dev:
        if os.path.isdir(WORKSHOP_TEST_DIR):
            dest_ws = os.path.join(WORKSHOP_TEST_DIR, "Brotato8P-MorePlayers.zip")
            shutil.copy2(OUT_ZIP, dest_ws)
            print(f"Copied to {dest_ws}")
        else:
            os.makedirs(GAME_MODS_DIR, exist_ok=True)
            dest_mods = os.path.join(GAME_MODS_DIR, "Brotato8P-MorePlayers.zip")
            shutil.copy2(OUT_ZIP, dest_mods)
            print(f"Copied to {dest_mods}")


if __name__ == "__main__":
    build_zip(include_dev=("--dev" in sys.argv))
