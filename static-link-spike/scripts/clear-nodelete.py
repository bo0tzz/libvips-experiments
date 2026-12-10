# Copies an ELF shared object with DF_1_NODELETE cleared in DT_FLAGS_1 (to test unloading).
import struct, sys
data = bytearray(open(sys.argv[1], 'rb').read())
shoff, = struct.unpack_from('<Q', data, 0x28)
shentsize, shnum = struct.unpack_from('<HH', data, 0x3A)
for i in range(shnum):
    base = shoff + i * shentsize
    sh_type, = struct.unpack_from('<I', data, base + 4)
    if sh_type != 6:  # SHT_DYNAMIC
        continue
    off, size = struct.unpack_from('<QQ', data, base + 0x18)
    for e in range(off, off + size, 16):
        tag, val = struct.unpack_from('<qQ', data, e)
        if tag == 0x6FFFFFFB:
            struct.pack_into('<Q', data, e + 8, val & ~0x8)
            print(f'DT_FLAGS_1 {val:#x} -> {val & ~0x8:#x}')
open(sys.argv[2], 'wb').write(data)
