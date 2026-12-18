#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#include "ue4.h"
#include "offsets.h"
#include "mem.h"
#include "scan.h"
#include "overlay.h"
#include "mtesp.h"
#include <cmath>
#include <vector>
#include <string>
#include <random>

// ObjC 桥：给 CADisplayLink / 手势当 target
@interface Bridge : NSObject
- (void)tick:(CADisplayLink*)l;
- (void)dbl:(UITapGestureRecognizer*)g;
@end

// ===== 全局状态 =====
static UWorld*        g_world = nullptr;
static APlayerController* g_pc = nullptr;
static Overlay*       g_overlay = nullptr;
static UIWindow*      g_window = nullptr;
static CADisplayLink* g_link = nullptr;
static bool g_aim = cfg::kAimEnabled;
static bool g_esp = cfg::kEspEnabled;
static bool g_recoil = cfg::kNoRecoil;
static bool g_menu = false;
static MetalESP* g_mtesp = nullptr;
static double g_aimStart = 0;      // 反应计时
static double g_releaseAt = 0;     // 随机松手窗口
static std::mt19937 g_rng{12345};

// ===== 世界查询 =====
static void refreshWorld() {
    if (!g_world) {
        void* slot = scanData(off::kGWorldSig);
        if (slot) g_world = *(UWorld**)slot;
    }
    if (!g_world) {
        // 调试：扫不到就 dump 数据段头 64 字节特征，回日志校签名
        static int dump = 0;
        if (dump++ == 0) NSLog(@"DT: gworld miss, pc=%p", (void*)g_pc);
    }
    if (g_world && !g_pc) {
        // 遍历 actor 找玩家控制器（IsA PlayerController 近似：有 ViewTarget 即认为是）
        ULevel* lv = (ULevel*)((char*)g_world + off::kPersistentLevel);
        TArray<void*>* arr = (TArray<void*>*)((char*)lv + off::kLevelActors);
        if (arr->Data && arr->Num > 0) {
            int n = arr->Num < cfg::kMaxActors ? arr->Num : cfg::kMaxActors;
            NSLog(@"DT: level actors=%d first=%p", arr->Num, arr->Data[0]);
            for (int i = 0; i < n; ++i) {
                void* a = arr->Data[i];
                if (!a) continue;
                void* vt = *(void**)a;
                // 粗略判定：ViewTarget 非空且 CameraManager 非空
                void* vtgt = *(void**)((char*)a + off::kViewTarget);
                void* cm = *(void**)((char*)a + off::kCamMgr);
                if (vtgt && cm) { g_pc = (APlayerController*)a; break; }
            }
        }
    }
}

// ===== 投影：世界坐标 -> 屏幕 =====
static bool project(const FVector& p, FVector2D& out) {
    if (!g_pc) return false;
    auto* cm = (APlayerCameraManager*)*(void**)((char*)g_pc + off::kCamMgr);
    if (!cm) return false;
    FVector org = *(FVector*)((char*)cm + off::kCamOrigin);
    FRotator rot = *(FRotator*)((char*)cm + off::kCamRot);
    float fov = *(float*)((char*)cm + off::kCamFOV);
    if (fov <= 1.f) fov = 60.f;

    FVector d{ p.x - org.x, p.y - org.y, p.z - org.z };
    float yr = rot.yaw * (float)M_PI / 180.f;
    float pr = rot.pitch * (float)M_PI / 180.f;
    // 绕 Z 转 -yaw
    float x1 = d.x * cosf(-yr) - d.y * sinf(-yr);
    float y1 = d.x * sinf(-yr) + d.y * cosf(-yr);
    // 绕 Y 转 -pitch
    float z1 = d.z;
    float x2 = x1 * cosf(-pr) + z1 * sinf(-pr);
    float z2 = -x1 * sinf(-pr) + z1 * cosf(-pr);
    if (z2 <= 0.1f) return false; // 在相机后
    CGSize s = g_overlay.size;
    float aspect = s.height > 0 ? s.width / s.height : 1.f;
    float tanH = tanf(fov * 0.5f * (float)M_PI / 180.f);
    out.x = (float)(0.5 + (x2 / (z2 * tanH * aspect)) * 0.5) * s.width;
    out.y = (float)(0.5 - (z2 ? y1 / (z2 * tanH) : 0) * 0.5) * s.height;
    return true;
}

static float s0();

// ===== 每帧 =====
static void tick() {
    refreshWorld();
    if (!g_world || !g_pc) return;
    ULevel* lv = (ULevel*)((char*)g_world + off::kPersistentLevel);
    TArray<void*>* arr = (TArray<void*>*)((char*)lv + off::kLevelActors);
    if (!arr->Data || arr->Num <= 0) return;

    // 收集敌人
    struct E { FVector pos; float hp; float dist; };
    std::vector<E> es;
    FVector me = *(FVector*)((char*)g_pc + 0x10); // 近似：控制器位置
    int n = arr->Num < cfg::kMaxActors ? arr->Num : cfg::kMaxActors;
    for (int i = 0; i < n; ++i) {
        void* a = arr->Data[i];
        if (!a || a == (void*)g_pc) continue;
        FVector p = *(FVector*)((char*)a + 0x10);
        float dx = p.x - me.x, dy = p.y - me.y, dz = p.z - me.z;
        float dist = sqrtf(dx * dx + dy * dy + dz * dz);
        if (dist > cfg::kMaxDist) continue;
        float hp = *(float*)((char*)a + off::kPawnHealth);
        if (hp <= 0.f) continue;
        es.push_back({ p, hp, dist });
    }

    // ESP 绘制
    if (g_esp && g_overlay) {
        NSMutableString* txt = [NSMutableString string];
        UIBezierPath* boxes = [UIBezierPath bezierPath];
        UIBezierPath* lines = [UIBezierPath bezierPath];
        for (auto& e : es) {
            FVector2D sc;
            if (!project(e.pos, sc)) continue;
            float h = 120.f * cfg::kEspBoxScale * (1000.f / fmaxf(e.dist, 200.f));
            UIBezierPath* b = [UIBezierPath bezierPathWithRect:
                CGRectMake(sc.x - h * 0.3f, sc.y - h, h * 0.6f, h)];
            [boxes appendPath:b];
            [lines moveToPoint:CGPointMake(sc.x, sc.y)];
            [lines addLineToPoint:CGPointMake(g_overlay.size.width * 0.5f, g_overlay.size.height * 0.5f)];
            [txt appendFormat:@"%.0fm  %.0f\n", e.dist, e.hp];
        }
        g_overlay.boxLayer.path = boxes.CGPath;
        g_overlay.lineLayer.path = lines.CGPath;
        g_overlay.textLayer.string = txt;
        g_overlay.textLayer.frame = CGRectMake(8, 40, 160, 400);
    }

    // 自瞄：FOV 锥内最近敌人，插值写 ControlRotation
    double now = CACurrentMediaTime();
    if (now > g_releaseAt) g_releaseAt = now + cfg::kReleaseEvery + (g_rng() % 1000) / 1000.0 * 15.0;
    bool released = now < g_releaseAt - cfg::kReleaseEvery + cfg::kReleaseLen; // 松手窗口
    if (g_aim && es.size() && !released) {
        auto* rot = (FRotator*)((char*)g_pc + off::kCtrlRot);
        FVector best{0,0,0}; float bd = 1e9f;
        for (auto& e : es) {
            FVector2D sc;
            if (!project(e.pos, sc)) continue;
            CGSize s = g_overlay.size;
            float dx = sc.x - s.width * 0.5f, dy = sc.y - s.height * 0.5f;
            float pix = sqrtf(dx * dx + dy * dy);
            if (pix < bd) { bd = pix; best = e.pos; }
        }
        if (bd < s0()) {
            if (g_aimStart == 0) g_aimStart = now;
            if (now - g_aimStart < cfg::kReactMin + (g_rng() % 1000) / 1000.0 * (cfg::kReactMax - cfg::kReactMin))
                return; // 反应延迟内不动
            FVector org = *(FVector*)((char*)(APlayerCameraManager*)
                *(void**)((char*)g_pc + off::kCamMgr) + off::kCamOrigin);
            FVector d{ best.x - org.x, best.y - org.y, best.z - org.z };
            float yaw = atan2f(d.y, d.x) * 180.f / (float)M_PI;
            float pitch = -atan2f(d.z, sqrtf(d.x * d.x + d.y * d.y)) * 180.f / (float)M_PI;
            rot->yaw += (yaw - rot->yaw) * cfg::kAimSpeed;
            rot->pitch += (pitch - rot->pitch) * cfg::kAimSpeed;
            std::uniform_real_distribution<float> jd(-cfg::kJitterDeg, cfg::kJitterDeg);
            rot->yaw += jd(g_rng); // 人手抖动
        }
    }

    // 无后坐：每帧压 pitch
    if (g_recoil && g_pc) {
        auto* rot = (FRotator*)((char*)g_pc + off::kCtrlRot);
        rot->pitch -= 0.4f;
    }
}

static float s0() { return g_overlay ? g_overlay.size.width * 0.5f : 200.f; }

// ===== 菜单 =====
static void toggleMenu() {
    g_menu = !g_menu;
    if (g_menu && !g_overlay) {
        g_window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        g_window.windowLevel = UIWindowLevelAlert + 100;
        g_window.rootViewController = [UIViewController new];
        g_overlay = [[Overlay alloc] initWithFrame:g_window.bounds];
        [g_window.rootViewController.view addSubview:g_overlay];
        [g_window makeKeyAndVisible];
        [g_overlay ensureForSize:g_window.bounds.size];
    }
    if (g_overlay) g_overlay.hidden = !g_menu;
}

// ===== constructor =====
__attribute__((constructor)) static void start() {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        // Metal 直挂游戏根视图，零额外 window
        for (UIWindow* w in [UIApplication sharedApplication].windows) {
            if (w.rootViewController.view) {
                g_mtesp = [MetalESP new];
                [g_mtesp attachTo:w.rootViewController.view];
                break;
            }
        }
        g_window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        g_window.windowLevel = UIWindowLevelAlert + 100;
        g_window.rootViewController = [UIViewController new];
        g_overlay = [[Overlay alloc] initWithFrame:g_window.bounds];
        [g_overlay ensureForSize:g_window.bounds.size];
        [g_window.rootViewController.view addSubview:g_overlay];
        [g_window makeKeyAndVisible];

        static Bridge* bridge = [Bridge new];
        g_link = [CADisplayLink displayLinkWithTarget:bridge selector:@selector(tick:)];
        [g_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];

        UITapGestureRecognizer* dbl =
            [[UITapGestureRecognizer alloc] initWithTarget:bridge action:@selector(dbl:)];
        dbl.numberOfTapsRequired = 2;
        [g_overlay addGestureRecognizer:dbl];
    });
}
@implementation Bridge
- (void)tick:(CADisplayLink*)l { (void)l; tick(); }
- (void)dbl:(UITapGestureRecognizer*)g { (void)g; toggleMenu(); }
@end

// ===== 菜单 =====
