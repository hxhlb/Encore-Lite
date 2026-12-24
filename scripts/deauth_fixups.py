#!/usr/bin/env python3
"""Convert a thin-arm64 Mach-O's chained fixups from ARM64E_USERLAND24 (format 12) to
DYLD_CHAINED_PTR_64_OFFSET (format 6), dropping pointer authentication.

iOS 16's kernel dyld pager only handles the arm64e pointer formats when the SoC has PAC
(A12+). On A11 and earlier it falls through to "unknown pointer_format" and the page faults
(SIGBUS). Format 6 is handled on every chip. Dropping the PAC signing is correct on the
non-PAC chips this is meant for: there is no PAC hardware, so the auth bits were never used.

Source of truth is `dyld_info -fixup_chain_details`, so we never walk the chains by hand.
Usage: deauth_fixups.py <in> <out>
"""
import re
import struct
import subprocess
import sys

BASE = 0x100000000
PAGE = 0x4000
LC_SEGMENT_64 = 0x19
LC_DYLD_CHAINED_FIXUPS = 0x80000034


def xcrun(*args):
    return subprocess.run(['xcrun', *args], capture_output=True, text=True, check=True).stdout


def fixups_from_details(path):
    """[(vmaddr, 'bind'|'rebase', ordinal_or_target)] in file order."""
    out = []
    line_re = re.compile(
        r'^\s*0x([0-9A-Fa-f]+):\s+raw:\s+0x[0-9A-Fa-f]+\s+(auth-)?(rebase|bind):\s+\((.*)\)')
    for line in xcrun('dyld_info', '-fixup_chain_details', path).splitlines():
        m = line_re.match(line)
        if not m:
            continue
        # -fixup_chain_details prints the location as a vm-offset from the image base.
        vmaddr = BASE + int(m.group(1), 16)
        kind = m.group(3)
        fields = m.group(4)
        if kind == 'bind':
            ordinal = int(re.search(r'bindOrdinal: 0x([0-9A-Fa-f]+)', fields).group(1), 16)
            out.append((vmaddr, 'bind', ordinal))
        else:
            target = int(re.search(r'target: 0x([0-9A-Fa-f]+)', fields).group(1), 16)
            out.append((vmaddr, 'rebase', target))
    return out


def segments_and_fixup_lc(data):
    n, = struct.unpack_from('<I', data, 16)
    o = 32
    segs = []  # (vmaddr, fileoff, vmsize, name)
    fixoff = None
    for _ in range(n):
        cmd, size = struct.unpack_from('<II', data, o)
        if cmd == LC_SEGMENT_64:
            name = data[o + 8:o + 24].rstrip(b'\0').decode()
            vmaddr, vmsize, fileoff, _fsize = struct.unpack_from('<4Q', data, o + 24)
            segs.append((vmaddr, fileoff, vmsize, name))
        elif cmd == LC_DYLD_CHAINED_FIXUPS:
            fixoff, = struct.unpack_from('<I', data, o + 8)
        o += size
    if fixoff is None:
        raise SystemExit('no LC_DYLD_CHAINED_FIXUPS')
    return segs, fixoff


def main():
    src, dst = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, 'rb').read())
    segs, fixoff = segments_and_fixup_lc(data)

    # dyld_chained_fixups_header: fixups_version, starts_offset, imports_offset, symbols_offset, ...
    starts_off, = struct.unpack_from('<I', data, fixoff + 4)
    S = fixoff + starts_off
    seg_count, = struct.unpack_from('<I', data, S)
    seg_info_off = list(struct.unpack_from('<%dI' % seg_count, data, S + 4))

    fixups = fixups_from_details(src)
    by_addr = {a: (k, v) for a, k, v in fixups}
    if len(by_addr) != len(fixups):
        raise SystemExit('duplicate fixup addresses')

    # Encode each fixup in place as a format-6 pointer, chaining within its page.
    written = 0
    for i, so_rel in enumerate(seg_info_off):
        if so_rel == 0:
            continue
        so = S + so_rel
        page_size, ptr_fmt = struct.unpack_from('<HH', data, so + 4)
        seg_voff, = struct.unpack_from('<Q', data, so + 8)
        page_count, = struct.unpack_from('<H', data, so + 20)
        if ptr_fmt not in (12, 6):
            raise SystemExit('seg %d unexpected pointer_format %d' % (i, ptr_fmt))
        seg_vmaddr = BASE + seg_voff
        seg = next(s for s in segs if s[0] == seg_vmaddr)
        seg_fileoff = seg[1]

        for pi in range(page_count):
            page_base = seg_vmaddr + pi * page_size
            addrs = sorted(a for a in by_addr if page_base <= a < page_base + page_size)
            start = 0xFFFF if not addrs else (addrs[0] - page_base)
            struct.pack_into('<H', data, so + 22 + 2 * pi, start)
            for j, a in enumerate(addrs):
                kind, val = by_addr[a]
                nxt = 0 if j == len(addrs) - 1 else (addrs[j + 1] - a) // 4
                if nxt > 0xFFF:
                    raise SystemExit('next %d too large at 0x%x' % (nxt, a))
                if kind == 'rebase':
                    word = (val & 0xFFFFFFFFF) | (nxt << 51)          # bind bit 0, high8 0
                else:
                    word = (val & 0xFFFFFF) | (nxt << 51) | (1 << 63)  # bind bit 1, addend 0
                struct.pack_into('<Q', data, seg_fileoff + (a - seg_vmaddr), word)
                written += 1
        struct.pack_into('<H', data, so + 6, 6)  # pointer_format -> DYLD_CHAINED_PTR_64_OFFSET

    open(dst, 'wb').write(data)
    print('rewrote %d fixups across %d segments' % (written, sum(1 for o in seg_info_off if o)))

    # Validate: targets/ordinals of the output must match the input, and dyld must accept it.
    want = [(a, k, v) for a, k, v in fixups]
    got = fixups_from_details(dst)
    if want != got:
        for (a1, k1, v1), (a2, k2, v2) in zip(want, got):
            if (a1, k1, v1) != (a2, k2, v2):
                raise SystemExit('mismatch: want 0x%x %s 0x%x, got 0x%x %s 0x%x'
                                 % (a1, k1, v1, a2, k2, v2))
        raise SystemExit('fixup count differs: %d vs %d' % (len(want), len(got)))
    print('validated: %d fixups identical after round-trip' % len(got))


if __name__ == '__main__':
    main()
