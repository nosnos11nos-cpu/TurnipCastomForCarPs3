#!/usr/bin/env python3
"""Static package gates, adapted from Stage 1 BuildKit. No runtime claims."""
import hashlib, json, re, struct, subprocess, sys, zipfile
from pathlib import Path
so, out, commit, patched_tree = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]
assert re.fullmatch("[a-f0-9]{40}", patched_tree)
assert b"CAR-FrameGuard\x00" in so.read_bytes(), "FrameGuard diagnostic missing"
data = so.read_bytes()
assert b"kgsl_%s elapsed_ns=" in data, "KGSL timing missing"
for feature in (b"CAR_CACHEFUSION", b"CAR_TILESENSE", b"CAR_STATEZERO", b"CAR_MEMORYFLOW", b"CAR_SHADERDNA", b"CAR_THERMALBALANCE"):
    assert feature + b"\x00" in data, "Missing feature marker: " + repr(feature)
digest = hashlib.sha256(data).hexdigest()
assert digest != '3806560e0eb7f78f40265d6d0eb2ec26c6db62bfc7d22e43003ced250bd2f5ba', 'Original R8 forbidden'
assert re.fullmatch('[a-f0-9]{40}', commit)
assert data[:6] == b'\x7fELF\x02\x01'
h = struct.unpack_from('<16sHHIQQQIHHHHHH', data)
assert h[1:3] == (3,183), 'Not AArch64 ET_DYN'
phoff, entsize, count = h[5], h[9], h[10]
assert entsize >= 56 and phoff+entsize*count <= len(data)
segments=[]
for i in range(count):
    typ, flags, off, va, pa, fs, ms, align = struct.unpack_from('<IIQQQQQQ', data, phoff+i*entsize)
    if typ == 1:
        assert off+fs <= len(data) and fs <= ms
        assert align >= 16384 and (va-off)%16384 == 0, '16 KiB alignment'
        segments.append({'offset':hex(off),'vaddr':hex(va),'alignment':hex(align)})
assert segments
def elf(*args):
    return subprocess.check_output(['readelf',*args,str(so)],text=True)
symbols=elf('--wide','--dyn-syms')
dyn=elf('-dW')
assert any(re.search(r'\bOBJECT\s+GLOBAL\s+DEFAULT\s+\d+\s+HMI\s*$',line) for line in symbols.splitlines()), 'Missing HMI'
deps=set(re.findall(r'\(NEEDED\).*?\[([^]]+)\]',dyn))
allowed=set('libcutils.so libhardware.so liblog.so libnativewindow.so libsync.so libm.so libz.so libdl.so libc.so libandroid.so libatomic.so'.split())
assert deps and not deps-allowed, 'Unexpected dependencies: '+str(deps-allowed)
assert not re.search(r'\((?:RPATH|RUNPATH)\)',dyn)
assert b'FD735\x00' in data, 'Missing FD735 marker'
meta={'schemaVersion':1,'name':'CAR Turnip 0.4 Stability','description':'Mesa '+commit[:12]+'; queue fixes and bounded FrameGuard diagnostics; device-test candidate, not KIMCHI R8 reproduction','author':'Mesa contributors / CAR project','packageVersion':'4','vendor':'Mesa','driverVersion':'26.0.0-devel','minApi':34,'libraryName':'libvulkan_freedreno.so'}
out.mkdir(parents=True,exist_ok=True)
dst=out/'CAR_Turnip_0.4_Stability.zip'
tmp=out/(dst.name+'.tmp')
with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('meta.json',json.dumps(meta,indent=2))
    z.writestr(meta['libraryName'],data)
with zipfile.ZipFile(tmp) as z:
    assert z.testzip() is None and set(z.namelist()) == {'meta.json',meta['libraryName']}
tmp.replace(dst)
zip_sha=hashlib.sha256(dst.read_bytes()).hexdigest()
(out/(dst.name+'.sha256')).write_text(zip_sha+'  '+dst.name+'\n')
(out/'baseline-elf.txt').write_text(elf('-hW','-lW')+dyn+symbols)
(out/'baseline-audit.json').write_text(json.dumps({'source_commit':commit,'patched_tree':patched_tree,'frameguard':'default on, CAR_FRAMEGUARD=0 disables, not device-tested','library_sha256':digest,'zip_sha256':zip_sha,'machine':'AArch64','HMI':True,'FD735_marker':True,'load_segments':segments,'dependencies':sorted(deps),'device_test':'NOT RUN','metadata':meta},indent=2))
print(dst,zip_sha)
