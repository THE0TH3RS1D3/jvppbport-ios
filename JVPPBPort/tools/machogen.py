#!/usr/bin/env python3
# JVPPBPort, iOS build: turns the generated data layouts in JVPPBPort/gen/
# (written for the ELF assembler: Linux, Android) into what Apple's assembler
# takes (Mach-O). Same content, other spelling:
#   - sections: ".section .data" and ".data.rel.ro" become ".data"; the
#     ".note.GNU-stack" line goes
#   - every symbol gets the leading underscore the C compiler gives it on Apple
#     systems
#   - comment lines go (a leading '#' is not a comment for Apple's assembler)
#
#   machogen.py data IN.s OUT.s
#       the data tables (rom_1.s, rom_2.s, rom_fixups.s, sound_data*.s)
#   machogen.py ram IN.s DEFINED.txt OUT.s
#       ram_syms.s: the RAM variables. ELF has them weak, so a variable the C
#       code defines itself wins; Mach-O can't have weak zero-filled data, so,
#       as for Windows (winsyms.py), the ones the C code defines (names listed
#       in DEFINED.txt, from nm) are left out. They are zero-filled blocks.
#   machogen.py aliases IN.c OUT.c
#       ram_aliases.c: ELF aliases of members of gMain are made with .set into
#       gMain, which must be in the same file and, in Mach-O, in the same
#       assembly object so the linker keeps gMain in one piece. This writes a
#       small C program that, run on the Mac, prints that assembly (gMain and
#       its aliases) using the real struct layout.
import re
import sys

SYM = re.compile(r'(?<![\w.$])([A-Za-z_]\w*)')


def prefix(text):
    return SYM.sub(lambda m: '_' + m.group(1), text)


def convert_line(line):
    """One line of ELF assembly (a label, or a directive and its operands)."""
    m = re.match(r'^([A-Za-z_]\w*):\s*(.*)$', line)
    if m:  # a label, maybe with a directive after it on the same line
        rest = convert_line(m.group(2)) if m.group(2) else ''
        return ('_' + m.group(1) + ': ' + rest.strip()).rstrip()
    m = re.match(r'^(\s*)(\.\w+)(\s+(.*))?$', line)
    if not m:
        return line
    indent, directive, _, operands = m.groups()
    if directive in ('.globl', '.global', '.set', '.quad', '.long', '.word', '.byte', '.weak'):
        # (.long/.quad operands may be numbers only: prefix() skips those)
        return f'{indent}{directive} {prefix(operands or "")}'.rstrip()
    return line


def data(src, dst):
    out = []
    for line in open(src).read().split('\n'):
        if line.lstrip().startswith('#') or not line.strip():
            continue
        if 'GNU-stack' in line:
            continue
        if re.match(r'^\s*\.section\s+\.data(\.\w+)*\s*$', line):
            out.append('\t.data')
            continue
        assert not re.match(r'^\s*\.section', line), line
        out.append(convert_line(line))
    open(dst, 'w').write('\n'.join(out) + '\n')


def ram(src, defined_path, dst):
    defined = set(open(defined_path).read().split())
    defined.add('gMain')  # made with its aliases (aliases mode)
    lines = open(src).read().split('\n')
    out = []
    i = 0
    kept = skipped = 0
    while i < len(lines):
        line = lines[i]
        m = re.match(r'^\t\.weak (\w+)$', line)
        if m:
            name = m.group(1)
            # .weak NAME / .balign 16 / NAME: / .zero SIZE
            assert re.match(r'^\t\.balign 16$', lines[i + 1]) and lines[i + 2] == name + ':', lines[i:i + 4]
            size = re.match(r'^\t\.zero (\S+)$', lines[i + 3])
            assert size, lines[i:i + 4]
            if name in defined:
                skipped += 1
            else:
                out.append(f'\t.globl _{name}')
                out.append(f'\t.zerofill __DATA,__bss,_{name},{size.group(1)},4')
                kept += 1
            i += 4
            continue
        if (line.lstrip().startswith('#') or not line.strip() or 'GNU-stack' in line
                or re.match(r'^\s*\.(bss|balign)\b', line)):
            i += 1
            continue
        out.append(convert_line(line))
        i += 1
    open(dst, 'w').write('\n'.join(out) + '\n')
    print(f'machogen: {kept} RAM variables defined, {skipped} left to the C code', file=sys.stderr)


def aliases(src, dst):
    text = open(src).read()
    found = re.findall(
        r'__asm__\("\.globl (\w+)\\n\.set \1, gMain\+%c0" :: "i"\((.*?)\)\);', text)
    assert found, 'no aliases found in ' + src
    out = ['// Made by JVPPBPort/tools/machogen.py. Do not edit.',
           '#include <stddef.h>', '#include <stdio.h>', '#include "global.h"', '#include "main.h"', '',
           'int main(void)', '{',
           '    printf("\\t.zerofill __DATA,__bss,_gMain,%zu,4\\n", sizeof(struct Main));']
    for name, expr in found:
        out.append(f'    printf("\\t.globl _{name}\\n\\t.set _{name}, _gMain+%zu\\n", (size_t)({expr}));')
    out += ['    return 0;', '}']
    open(dst, 'w').write('\n'.join(out) + '\n')
    print(f'machogen: {len(found)} aliases of gMain', file=sys.stderr)


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'data':
        data(*sys.argv[2:4])
    elif mode == 'ram':
        ram(*sys.argv[2:5])
    elif mode == 'aliases':
        aliases(*sys.argv[2:4])
    else:
        sys.exit(__doc__)
