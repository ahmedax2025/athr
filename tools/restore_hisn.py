"""Restore and verify OpenDua v0.0.4 data from compact checked-in chunks."""
import base64
import gzip
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
chunks = sorted((root / 'assets/hisn/packed').glob('*.txt'))
if len(chunks) != 8:
    raise SystemExit('Expected eight Hisn corpus chunks')
content = gzip.decompress(base64.b64decode(''.join(p.read_text() for p in chunks)))
if hashlib.sha256(content).hexdigest() != '231dfca7b1d0b5bea8ead8125c8d556121a115c40c9e348e08f4b3ede5194958':
    raise SystemExit('Hisn corpus hash mismatch')
data = json.loads(content)
if len(data['chapters']) != 132 or len(data['entries']) != 267:
    raise SystemExit('Unexpected Hisn corpus counts')
(root / 'assets/hisn/catalogue.json').write_bytes(content)
print('Verified OpenDua v0.0.4 Hisn corpus')
