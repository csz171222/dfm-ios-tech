#!/usr/bin/env python3
# 给游戏 Mach-O 加 LC_LOAD_DYLIB，塞 Frameworks，重打 ipa
import struct, sys, zipfile, shutil, os

src, dst = sys.argv[1], sys.argv[2]
DYLIB = "@executable_path/Frameworks/DeltaTech.dylib"

data = open(src, "rb").read()

# 找 Mach-O 主二进制（Payload/*.app/Info.plist 同级可执行名从 plist 拿太麻烦，
# 直接扫 Payload 下第一个 fat/thin mach-o）
zin = zipfile.ZipFile(src)
bin_name = None
for n in zin.namelist():
    if n.startswith("Payload/") and n.count("/") == 2 and not n.endswith("/"):
        b = zin.read(n)
        if b[:4] in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"):
            bin_name = n
            break
assert bin_name, "no mach-o in ipa"
bin_data = zin.read(bin_name)

# 64 位头：magic cffaedfe
assert bin_data[:4] == b"\xcf\xfa\xed\xfe", "need arm64 thin"
ncmds, sizeofcmds = struct.unpack_from("<II", bin_data, 16)

# 新 LC_LOAD_DYLIB
name = DYLIB.encode() + b"\0"
name_len = len(name)
pad = (8 - (name_len % 8)) % 8
cmdsize = 24 + name_len + pad
lc = struct.pack("<IIsiiiII", 0xC, cmdsize, 24 + 24, 0, 0x00010000, 0x00010000) + name + b"\0" * pad

new = bytearray(bin_data)
new += lc
struct.pack_into("<II", new, 16, ncmds + 1, sizeofcmds + cmdsize)

# 重打 ipa
zout = zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED)
for n in zin.namelist():
    if n == bin_name:
        zout.writestr(n, bytes(new))
    else:
        zout.writestr(n, zin.read(n))
# 塞 dylib
zout.writestr("Payload/" + bin_name.split("/")[-1] + ".app/Frameworks/" + "DeltaTech.dylib",
              open("DeltaTech.dylib", "rb").read())
zout.close()
print("ok:", dst)
