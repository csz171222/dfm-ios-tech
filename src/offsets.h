#pragma once
#include <cstdint>

// ===== 全部偏移集中处，IDA 对一次填死 =====
namespace off {
// UWorld::PersistentLevel
inline constexpr int kPersistentLevel = 0x18;
// ULevel::Actors
inline constexpr int kLevelActors = 0x40;
// APawn::Health (float)
inline constexpr int kPawnHealth = 0x28;
// APlayerController::ControlRotation
inline constexpr int kCtrlRot = 0x18;
// APlayerController::ViewTarget
inline constexpr int kViewTarget = 0x30;
// APlayerController::PlayerCameraManager
inline constexpr int kCamMgr = 0x38;
// APlayerCameraManager::CameraCache.Origin / ControlRotation / FOV
inline constexpr int kCamOrigin = 0x18;
inline constexpr int kCamRot   = 0x24;
inline constexpr int kCamFOV   = 0x30;

// GWorld 在 __DATA 里的签名（小端字节，按 IDA 校正）
inline constexpr char kGWorldSig[] = "41 00 00 00 00 00 00 00"; // 占位
}

// ===== 功能开关与手感 =====
namespace cfg {
inline constexpr bool kAimEnabled   = true;
inline constexpr bool kEspEnabled   = true;
inline constexpr bool kNoRecoil     = true;
inline constexpr float kAimFovDeg   = 25.f;   // 吸瞄锥角
inline constexpr float kAimSpeed    = 0.35f;  // 每帧插值系数
inline constexpr float kEspBoxScale = 1.1f;   // 框随距离缩放
inline constexpr float kMaxDist     = 30000.f; // 透视最远距离
inline constexpr int   kMaxActors   = 4096;   // 每帧最多扫的 actor
// humanize 四件套
inline constexpr float kReactMin = 0.08f;     // 反应延迟下限 s
inline constexpr float kReactMax = 0.16f;     // 上限
inline constexpr float kJitterDeg = 0.3f;     // 瞄准抖动 ±度
inline constexpr float kReleaseEvery = 45.f;  // 随机松手周期 s
inline constexpr float kReleaseLen = 0.5f;    // 松手时长 s
}
