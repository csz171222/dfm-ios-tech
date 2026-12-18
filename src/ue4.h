#pragma once
#include <cstdint>

struct FVector { float x, y, z; };
struct FVector2D { float x, y; };
struct FRotator { float pitch, yaw, roll; };

template <class T>
struct TArray {
    T* Data;
    int32_t Num;
    int32_t Max;
};

// UWorld -> ULevel 链：UWorld::PersistentLevel 偏移见 offsets.h
struct ULevel {
    void* vtable;          // 0x00
    void* unk08;           // 0x08
    void* unk10;           // 0x10
    void* unk18;           // 0x18
    void* unk20;           // 0x20
    void* unk28;           // 0x28
    void* unk30;           // 0x30
    void* unk38;           // 0x38
    TArray<void*> Actors;  // 0x40  AActor* 数组
};

struct UWorld {
    void* vtable;          // 0x00
    char pad08[0x10];
    ULevel* PersistentLevel; // 0x18
};

// AActor 公共头：位置在 RootComponent 里，这里直接缓存世界坐标
struct AActor {
    void* vtable;
    char pad08[0x08];
    FVector Location;      // 0x10 近似，按 IDA 校正
};

// APawn：Health 浮点
struct APawn {
    void* vtable;
    char pad08[0x20];
    float Health;          // 0x28 近似
};

// APlayerController：ControlRotation 自瞄直接写它
struct APlayerController {
    void* vtable;
    char pad08[0x10];
    FRotator ControlRotation; // 0x18 近似
    void* ViewTarget;          // 0x30 近似
    void* PlayerCameraManager; // 0x38 近似
};

// FPSCameraCache：Origin + ControlRotation，投影用
struct FCameraCache {
    FVector Origin;       // 0x00
    FRotator ControlRotation; // 0x0C
    float FOV;            // 0x18 近似
};

struct APlayerCameraManager {
    void* vtable;
    char pad08[0x10];
    FCameraCache CameraCache; // 0x18 近似
};
