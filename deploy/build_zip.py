"""Build the mobile-only cPanel bundle from an explicit file list."""
import argparse
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ENGINE = "libisi_kaybi_engine.so"


def build(engine, dest):
    with engine.open("rb") as stream:
        header = stream.read(20)
    if header[:6] != b"\x7fELF\x02\x01" or header[16:20] != b"\x03\x00\x3e\x00":
        raise ValueError("Expected x86_64 Linux shared object")
    files = {
        name: HERE / name
        for name in ("passenger_wsgi.py", "init_empty.py", "requirements.txt", "KURULUM.md")
    }
    for name in ("__init__", "app", "security", "mailer", "db", "rust_bridge"):
        key = f"backend/{name}.py"
        files[key] = ROOT / key
    for name in ("db/schema_v2.sql", "frontend/guide_content.json"):
        files[name] = ROOT / name
    files[ENGINE] = engine
    dest.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(dest, "x", compression=ZIP_DEFLATED) as archive:
        for name, path in files.items():
            archive.write(path, name)
    with ZipFile(dest) as archive:
        if archive.testzip() or set(archive.namelist()) != set(files):
            raise RuntimeError("ZIP verification failed")
    print(f"{dest.name}: {len(files)} files, {dest.stat().st_size} bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("engine", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.engine, args.output)
