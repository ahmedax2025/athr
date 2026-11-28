import argparse
from pathlib import Path
from zipfile import ZipFile

parser = argparse.ArgumentParser()
parser.add_argument('apk', type=Path)
parser.add_argument('--output', type=Path, default=Path('recovered_assets'))
args = parser.parse_args()
prefix = 'assets/flutter_assets/assets/'
failed = []
with ZipFile(args.apk) as apk:
    for item in apk.infolist():
        if not item.filename.startswith(prefix) or item.is_dir():
            continue
        rel = Path(item.filename[len(prefix):])
        if rel.is_absolute() or '..' in rel.parts or rel.parts[0] == 'images':
            continue
        try:
            data = apk.read(item)
            target = args.output / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            print('OK:', rel)
        except Exception as exc:
            failed.append(str(rel))
            print('FAILED:', rel, exc)
if failed:
    raise SystemExit('Incomplete recovery: ' + ', '.join(failed))
