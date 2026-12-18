"""Validate revision 0.0.1.5 and stage only the player's base game files."""
import hashlib
import os
from pathlib import Path
import shutil
import sys
import tempfile

def inventory(root):
    files = []
    for base, dirs, names in os.walk(root, onerror=raise_error):
        for name in dirs + names:
            p = Path(base) / name
            if p.is_symlink():
                raise ValueError("Choose a folder without symbolic links.")
        for name in names:
            if name == ".DS_Store" or name.startswith("._"):
                continue
            p = Path(base) / name
            if not p.is_file():
                raise ValueError("Unexpected file type in game folder.")
            files.append(p.relative_to(root))
    return sorted(files, key=lambda p: p.as_posix())

def raise_error(error):
    raise error

def digest(root, files):
    total = hashlib.sha256()
    for rel in files:
        total.update(rel.as_posix().encode() + b'\0')
        with (root / rel).open('rb') as src:
            h = hashlib.sha256()
            for chunk in iter(lambda: src.read(1048576), b''):
                h.update(chunk)
        total.update(h.digest())
    return total.hexdigest()

EXPECTED = "6c62db2445b908e66f12811bda3a429dc37e6e1cde5c11082fe1e295625d6ef6"

def validate(root):
    if not (root / "default.xex").is_file():
        raise ValueError("Choose the folder containing default.xex or the original XBLA package.")
    files = inventory(root)
    if len(files) != 3396 or digest(root, files) != EXPECTED:
        raise ValueError("Expected a complete, unmodified OutRun Online Arcade 0.0.1.5 base game.")
    return files

def install(source, dest):
    if dest.exists() or dest.is_symlink():
        raise ValueError("Existing import preserved.")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as scratch:
        stage = Path(scratch) / 'assets'
        if source.is_dir():
            root = next((source / sub for sub in ['.', 'assets', 'Contents/MacOS/assets']
                         if (source / sub / 'default.xex').is_file()), source)
            for rel in validate(root):
                target = stage / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(root / rel, target)
        else:
            sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
            from extract_stfs import Package
            Package(source).extract(str(stage))
        validate(stage)
        stage.rename(dest)

if __name__ == '__main__':
    try:
        install(Path(sys.argv[1]), Path(sys.argv[2]))
    except Exception as error:
        sys.exit("Import failed: " + str(error))
    print("Verified 3,396 game files.")
