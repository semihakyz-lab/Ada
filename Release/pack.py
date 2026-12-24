"""Create the single-root ZIP format accepted by ArchiveGuard."""
import sys,zipfile,stat
from pathlib import Path
root=Path(sys.argv[1])
assert root.name in ('Ada.app','Ada Kurulumu.app') and not root.is_symlink()
with zipfile.ZipFile(sys.argv[2],'w',zipfile.ZIP_DEFLATED,allowZip64=False) as z:
    for p in sorted(root.rglob('*')):
        assert not p.is_symlink() and (p.is_dir() or p.is_file())
        name=p.relative_to(root.parent)
        assert str(name).isascii() and all(not x.startswith('.') for x in name.parts)
        z.write(p,str(name))
