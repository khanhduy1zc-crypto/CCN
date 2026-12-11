"""Checks references + indentation & common typos; NOT a Godot GDScript parser."""
from pathlib import Path
import re,sys
ROOT=Path(__file__).resolve().parents[1]
issues=[]
for f in ROOT.rglob('*.gd'):
    lines=f.read_text(encoding='utf8').splitlines()
    for i,line in enumerate(lines,1):
        if '\r' in line:issues.append((f,i,'CR char'))
        if line.startswith(' '):issues.append((f,i,'leading spaces (project standard tabs)'))
        if line.count('"')%2 and not line.strip().startswith('#'):
            issues.append((f,i,'odd number of double-quotes; check string literal'))
        if '\t' in line and line.strip().startswith('func ') and not line.startswith('func '):
            issues.append((f,i,'unexpected indented func'))
    if 'extends ' not in lines[0]:issues.append((f,1,'missing extends'))
print('GDScript sources',len(list(ROOT.rglob('*.gd'))))
if issues:
    for f,n,x in issues[:40]:print(f.relative_to(ROOT),n,x)
    sys.exit(1)
print('PASS: limited whitespace/quote scan, not runtime validation')
