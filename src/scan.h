#pragma once
#include <cstdint>
#include <cstring>
#include <dlfcn.h>

// 在本模块 __DATA 区间按字节签名扫描，返回首个匹配地址
inline void* scanData(const char* sigHex) {
    uint8_t pat[64];
    int pn = 0;
    const char* p = sigHex;
    while (*p && pn < 64) {
        if (*p == ' ') { ++p; continue; }
        char hi = *p++, lo = *p++;
        auto nib = [](char c) -> int { return c <= '9' ? c - '0' : c - 'a' + 10; };
        pat[pn++] = (uint8_t)((nib(hi) << 4) | nib(lo));
    }
    if (!pn) return nullptr;

    Dl_info info{};
    dladdr((const void*)scanData, &info);
    if (!info.dli_fbase) return nullptr;
    // 扫整个可写段近似范围：基址起 64MB，够用
    const uint8_t* base = (const uint8_t*)info.dli_fbase;
    const size_t span = 64 * 1024 * 1024;
    for (size_t i = 0; i + (size_t)pn <= span; ++i) {
        if (memcmp(base + i, pat, (size_t)pn) == 0)
            return (void*)(base + i);
    }
    return nullptr;
}
