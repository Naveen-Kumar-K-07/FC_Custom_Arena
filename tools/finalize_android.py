#!/usr/bin/env python3
"""Repair the observed Godot 4.8 non-Gradle duplicate provider authority.
The InitializationProvider authority is corrected, and the themed icon XML
referenced by the template resource table is restored if its path is missing.
Re-align and re-sign
using the supplied local key with the official Android build tools.
No key or password is stored in the project.
"""
import argparse
import copy
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile

def require(test, msg):
    if not test:
        raise ValueError(msg)

def repair_manifest(blob):
    require(struct.unpack_from("<H", blob)[0] == 3, "Expected binary Android XML")
    pos = 8
    strings = []
    pool = None
    providers = []
    while pos < len(blob):
        kind, header, size = struct.unpack_from("<HHI", blob, pos)
        require(size >= header >= 8 and pos + size <= len(blob), "Malformed Android XML chunk")
        if kind == 1:
            cnt, styles, flags, start, style_start = struct.unpack_from("<5I", blob, pos+8)
            require(header == 28 and not styles and not style_start and not flags, "Unsupported Android string pool encoding; use matching Godot template")
            offsets = struct.unpack_from(f"<{cnt}I", blob, pos+header)
            for offset in offsets:
                index = pos+start+offset
                length = struct.unpack_from("<H", blob, index)[0]
                require(length < 32768, "Unsupported long string")
                strings.append(blob[index+2:index+2+length*2].decode("utf-16le"))
            pool = (pos, size, header)
        elif kind == 0x102:
            ns, tag, attr_start, attr_size, num, *_ = struct.unpack_from("<II6H", blob, pos+header)
            if strings[tag] == "provider":
                values = {}
                for i in range(num):
                    off = pos+header+attr_start+i*attr_size
                    _, name, raw, _, _, typ, value = struct.unpack_from("<IIIHBBI", blob, off)
                    if typ == 3:
                        values[strings[name]] = (raw,value,strings[value])
                providers.append(values)
        pos += size
    require(pool is not None, "No manifest string pool")
    by_class = {x["name"][2]:x for x in providers if "name" in x}
    f = by_class.get("androidx.core.content.FileProvider")
    s = by_class.get("androidx.startup.InitializationProvider")
    if not f or not s:
        return blob, False
    a, b = f["authorities"], s["authorities"]
    if a[2] != b[2]:
        return blob, False
    require(a[2].endswith(".fileprovider") and b[0]==b[1] and a[1]!=b[1], "Unexpected authority layout; refusing to alter manifest")
    strings[b[1]]=a[2].removesuffix(".fileprovider")+".androidx-startup"
    pieces=[]
    offsets=[]
    current=0
    for value in strings:
        raw=value.encode("utf-16le")
        part=struct.pack("<H",len(raw)//2)+raw+b"\x00\x00"
        offsets.append(current)
        pieces.append(part)
        current+=len(part)
    payload=b"".join(pieces)
    payload+=b"\x00"*((-len(payload))%4)
    start=28+4*len(strings)
    replacement=struct.pack("<HHI5I",1,28,start+len(payload),len(strings),0,0,start,0)+struct.pack(f"<{len(offsets)}I",*offsets)+payload
    p,old,header=pool
    result=bytearray(blob[:p]+replacement+blob[p+old:])
    struct.pack_into("<I",result,4,len(result))
    # Ensure this narrow edit now produces distinct authorities.
    require(repair_manifest(bytes(result))[1] is False,"Manifest repair did not resolve duplicate")
    return bytes(result),True

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk",type=Path)
    parser.add_argument("--build-tools",required=True,type=Path)
    parser.add_argument("--keystore",required=True,type=Path)
    parser.add_argument("--alias",required=True)
    args=parser.parse_args()
    require("FCA_APK_KEY_PASSWORD" in os.environ,"Set FCA_APK_KEY_PASSWORD before signing")
    exe=".exe" if os.name=="nt" else ""
    align=args.build_tools/("zipalign"+exe)
    signer=args.build_tools/("apksigner.bat" if os.name=="nt" else "apksigner")
    with tempfile.TemporaryDirectory(dir=args.apk.parent) as temp:
        unsigned=Path(temp)/"unsigned.apk"
        aligned=Path(temp)/"aligned.apk"
        with zipfile.ZipFile(args.apk) as src:
            manifest,changed=repair_manifest(src.read("AndroidManifest.xml"))
            icon_name="res/mipmap-anydpi-v26/icon.xml"
            themed_name="res/mipmap-anydpi-v26/themed_icon.xml"
            needs_icon=themed_name not in src.namelist() and icon_name in src.namelist()
            if not changed and not needs_icon:
                print("Manifest and adaptive icon already correct; no repair needed.")
                return
            icon_data=src.read(icon_name) if needs_icon else None
            with zipfile.ZipFile(unsigned,"w",allowZip64=True) as dst:
                for info in src.infolist():
                    name=info.filename
                    if name.upper().startswith("META-INF/") and name.upper().endswith((".SF",".RSA",".DSA",".EC","MANIFEST.MF")):
                        continue
                    dst.writestr(copy.copy(info),manifest if name=="AndroidManifest.xml" else src.read(info))
                if needs_icon:
                    dst.writestr(themed_name,icon_data,compress_type=zipfile.ZIP_DEFLATED)
        subprocess.run([str(align),"-f","-P","16","4",str(unsigned),str(aligned)],check=True)
        subprocess.run([str(signer),"sign","--ks",str(args.keystore),"--ks-key-alias",args.alias,"--ks-pass","env:FCA_APK_KEY_PASSWORD",str(aligned)],check=True)
        subprocess.run([str(signer),"verify","--verbose",str(aligned)],check=True)
        subprocess.run([str(align),"-c","-P","16","4",str(aligned)],check=True)
        os.replace(aligned,args.apk)
        stale=Path(str(args.apk)+".idsig")
        if stale.exists():
            stale.unlink()
        print("Manifest/icon packaging checked and repaired; alignment and APK signature verified.")

if __name__=="__main__":
    main()
