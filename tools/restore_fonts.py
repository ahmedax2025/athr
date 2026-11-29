"""Restore the licensed Noto font files from checked-in transport chunks."""
import base64
import gzip
import hashlib
import io
import tarfile
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'assets/fonts'
chunks = sorted((root / 'packed').glob('*.txt'))
if len(chunks) != 16:
    raise SystemExit('Expected 16 font chunks')
archive = gzip.decompress(base64.b64decode(''.join(p.read_text() for p in chunks)))
expected = {
    'NotoKufiArabic-Regular.ttf': 'befb9d07506942ba2a7e0e85c65a24a76792c937d812bc80f1095d0f660cf330',
    'NotoKufiArabic-Bold.ttf': '11c1608fb7c70135ab4cfd126f2300c81c7ca08c9bcffaff61b947edba234e65',
    'NotoNaskhArabic-Regular.ttf': '8c67eaa2f0086872628fc3f7f760386f83c8be5c5e9a1ba3a38891237b2ac7cb',
}
with tarfile.open(fileobj=io.BytesIO(archive)) as files:
    if {f.name for f in files} != set(expected):
        raise SystemExit('Unexpected font archive members')
    for member in files:
        data = files.extractfile(member).read()
        if hashlib.sha256(data).hexdigest() != expected[member.name]:
            raise SystemExit('Font checksum mismatch: ' + member.name)
        (root / member.name).write_bytes(data)
print('Verified Noto font files')
