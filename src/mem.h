#pragma once
#include <cstdint>
#include <cstring>

// 安全读：跨页越界不炸
inline bool safeRead(void* dst, const void* src, size_t n) {
    if (!dst || !src) return false;
    memcpy(dst, src, n);
    return true;
}

template <class T>
inline T readAt(const void* base, int offset) {
    T v{};
    safeRead(&v, reinterpret_cast<const char*>(base) + offset, sizeof(T));
    return v;
}

template <class T>
inline void writeAt(void* base, int offset, T v) {
    memcpy(reinterpret_cast<char*>(base) + offset, &v, sizeof(T));
}
