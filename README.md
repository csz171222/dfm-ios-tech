# 三角洲行动 iOS 科技（巨魔 / iOS 16.0）

## 原理
巨魔商店（TrollStore）能装未签名 ipa，App 以当前用户完整权限跑。
科技本体是 `DeltaTech.dylib`，用 `LC_LOAD_DYLIB` 塞进游戏主二进制，
启动即跑 constructor：建一层透明 `UIWindow` 盖在游戏上画透视，
再挂 `CADisplayLink` 每帧跑自瞄 / 无后坐 / 读内存。
不需要越狱、不需要注入器，改包重打一次 ipa 即可。

## 目录
- `src/ue4.h` UE4 运行时结构（GWorld / ULevel / Actor / Pawn / PlayerController / Camera）
- `src/offsets.h` 全部偏移与开关，IDA 对一次填死
- `src/mem.h` 安全读内存
- `src/scan.h` 在数据段扫签名找 GWorld
- `src/overlay.h/.mm` 透明窗 + CAShapeLayer/CATextLayer 画框、血条、名字、距离
- `src/cheat.mm` constructor、显示链、自瞄、ESP、菜单
- `build.sh` clang 编出 arm64 dylib
- `inject.py` 给游戏 Mach-O 加 LC_LOAD_DYLIB、塞 Frameworks、重打 ipa

## 步骤
1. 拿三角洲 iOS 的 ipa（巨魔装过的也能拆）。
2. `./build.sh` 出 `DeltaTech.dylib`。
3. `python3 inject.py 三角洲.ipa out.ipa`。
4. 巨魔装 `out.ipa`，进游戏即生效。
5. 进游戏后双击屏幕开菜单，点按钮开关功能。

## 验证
- 进图能看到敌人框 / 名字 / 距离 = 内存读通。
- 开自瞄后准星吸最近敌人 = 写 ControlRotation 通。
- 菜单按钮可点 = overlay 窗在最上层通。