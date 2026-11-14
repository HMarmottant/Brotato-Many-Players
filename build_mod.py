import os
import shutil
import zipfile

WORKSPACE_DIR = r"e:\Documents\Code\Brotato 8p"
SRC_DIR = os.path.join(WORKSPACE_DIR, "mods-unpacked")
OUT_ZIP = os.path.join(WORKSPACE_DIR, "Brotato8P-MorePlayers.zip")
WORKSHOP_TEST_DIR = r"E:\SteamLibrary\steamapps\workshop\content\1942280\3598984651"
GAME_MODS_DIR = r"E:\SteamLibrary\steamapps\common\Brotato\mods"


def build_zip():
    with zipfile.ZipFile(OUT_ZIP, "w", zipfile.ZIP_DEFLATED) as zf:
        for root, dirs, files in os.walk(SRC_DIR):
            for file in sorted(files):
                full_path = os.path.join(root, file)
                rel_path = os.path.relpath(full_path, WORKSPACE_DIR).replace("\\", "/")
                zf.write(full_path, rel_path)
    print(f"Built {OUT_ZIP}")

    if os.path.isdir(WORKSHOP_TEST_DIR):
        dest_ws = os.path.join(WORKSHOP_TEST_DIR, "Brotato8P-MorePlayers.zip")
        shutil.copy2(OUT_ZIP, dest_ws)
        print(f"Copied to {dest_ws}")

    os.makedirs(GAME_MODS_DIR, exist_ok=True)
    dest_mods = os.path.join(GAME_MODS_DIR, "Brotato8P-MorePlayers.zip")
    shutil.copy2(OUT_ZIP, dest_mods)
    print(f"Copied to {dest_mods}")


if __name__ == "__main__":
    build_zip()
