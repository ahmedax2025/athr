"""Restore the verbatim Tanzil source from checked-in transport chunks."""
import base64
import gzip
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
chunks = sorted((ROOT / 'assets/quran/packed').glob('*.txt'))
if len(chunks) != 8:
    raise SystemExit('Expected eight Quran corpus chunks')
content = gzip.decompress(base64.b64decode(''.join(p.read_text() for p in chunks)))
expected = 'f64fe7657dbe2e185e9995e14f7a67ee6cf1a30773f39184883d7a763d70fb19'
if hashlib.sha256(content).hexdigest() != expected:
    raise SystemExit('Quran corpus hash mismatch')
verses = [line for line in content.decode('utf-8').splitlines() if line and line[0].isdigit()]
if len(verses) != 6236:
    raise SystemExit('Unexpected verse count')
(ROOT / 'assets/quran/quran-uthmani.txt').write_bytes(content)
print('Verified original Tanzil Uthmani 1.1 corpus:', len(verses), 'verses')
