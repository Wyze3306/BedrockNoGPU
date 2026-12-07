"""Extract the pinned Microsoft Education installer's MSI and cabinet."""

import mmap
from pathlib import Path
import struct
import sys


PACKAGE = "MinecraftEducation_x64_1.26.3400.0"
PAYLOAD = {PACKAGE + ".msi", PACKAGE + "1.cab"}
ARCHIVE_MARKER = b"ADVINSTSFX"
ENTRY = struct.Struct("<6I")
XOR_HEADER = bytes(reversed(range(256)))


def extract(installer, destination):
    # Advanced Installer keeps the table immediately before the archive footer.
    # The caller verifies the official installer's SHA-256 before extraction.
    with installer.open("rb") as source, mmap.mmap(
        source.fileno(), 0, access=mmap.ACCESS_READ
    ) as archive:
        marker = archive.rfind(ARCHIVE_MARKER, max(0, len(archive) - 16384))
        if marker < 64:
            raise ValueError("Advanced Installer archive signature not found.")
        version, end, position = struct.unpack_from("<3I", archive, marker - 52)
        if version != 100 or not 0 < position < end == marker - 64:
            raise ValueError("Unexpected Advanced Installer file table.")

        extracted = set()
        while position + ENTRY.size <= end:
            _, _, flags, size, offset, name_length = ENTRY.unpack_from(archive, position)
            name_start = position + ENTRY.size
            position = name_start + name_length * 2
            if position > end or offset + size > end:
                raise ValueError("Advanced Installer file entry is out of bounds.")
            name = archive[name_start:position].decode("utf-16le").rstrip("\0")
            if name not in PAYLOAD:
                continue
            if flags != 2 or size < 512 or name in extracted:
                raise ValueError(f"Unexpected Advanced Installer file entry for {name}.")
            with (destination / name).open("xb") as output:
                # This archive format inverts the first 512 bytes of the payload.
                output.write(archive[offset:offset + 512].translate(XOR_HEADER))
                source.seek(offset + 512)
                remaining = size - 512
                while remaining:
                    chunk = source.read(min(remaining, 8 << 20))
                    if not chunk:
                        raise ValueError(f"Unexpected end of file while extracting {name}.")
                    output.write(chunk)
                    remaining -= len(chunk)
            extracted.add(name)

        if position != end or extracted != PAYLOAD:
            raise ValueError("The installer is missing the MSI or cabinet.")


if __name__ == "__main__":
    extract(Path(sys.argv[1]), Path(sys.argv[2]))
