#!/usr/bin/env python3
"""Rebuild the Godot 4 PCK from the original archive and reviewed source overrides."""
from pathlib import Path
import hashlib
import re
import struct
import zipfile

ROOT = Path(__file__).resolve().parents[1]

def unpack(data):
    if data[:4] != b'GDPC' or struct.unpack_from('<I', data, 4)[0] != 4:
        raise ValueError('Expected Godot PCK v4')
    base, directory = struct.unpack_from('<QQ', data, 24)
    count, = struct.unpack_from('<I', data, directory)
    pos = directory + 4
    entries = {}
    for _ in range(count):
        length, = struct.unpack_from('<I', data, pos); pos += 4
        name = data[pos:pos + length].rstrip(b'\0').decode(); pos += length
        offset, size = struct.unpack_from('<QQ', data, pos); pos += 16
        digest = data[pos:pos + 16]; pos += 16
        flags, = struct.unpack_from('<I', data, pos); pos += 4
        if flags:
            raise ValueError('Encrypted/removed entry: ' + name)
        body = data[base + offset:base + offset + size]
        if hashlib.md5(body).digest() != digest:
            raise ValueError('Resource checksum mismatch: ' + name)
        entries[name] = body
    return data[:base], entries

def pack(header, entries):
    result = bytearray(header)
    base = len(header)
    directory = []
    for name, body in sorted(entries.items()):
        result.extend(bytes((-len(result)) % 16))
        offset = len(result) - base
        result.extend(body)
        encoded = name.encode()
        encoded += bytes((-len(encoded)) % 4)
        directory.append(struct.pack('<I', len(encoded)) + encoded + struct.pack('<QQ', offset, len(body)) + hashlib.md5(body).digest() + struct.pack('<I', 0))
    result.extend(bytes((-len(result)) % 16))
    struct.pack_into('<Q', result, 32, len(result))
    result.extend(struct.pack('<I', len(directory)))
    result.extend(b''.join(directory))
    return result

def main():
    with zipfile.ZipFile(ROOT / 'Turnir_GTO.zip') as z:
        archive_name = next(n for n in z.namelist() if n.endswith('/game/index.pck'))
        header, entries = unpack(z.read(archive_name))
    for path in sorted((ROOT / 'game-source').rglob('*')):
        if not path.is_file() or path.suffix not in {'.gd', '.png', '.json'}:
            continue
        name = path.relative_to(ROOT / 'game-source').as_posix()
        if path.suffix == '.gd':
            entries.pop(name + '.remap', None)
            entries.pop(name[:-3] + '.gdc', None)
        entries[name] = path.read_bytes()
    result = pack(header, entries)
    # Verify all checksums again before replacing the playable package.
    unpack(result)
    (ROOT / 'index.pck').write_bytes(result)
    page = ROOT / 'index.html'
    page.write_text(re.sub(r'"index.pck":\d+', '"index.pck":' + str(len(result)), page.read_text()))
    print('Rebuilt index.pck:', len(result), 'bytes')

if __name__ == '__main__':
    main()
