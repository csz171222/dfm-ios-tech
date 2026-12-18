#pragma once
#import <UIKit/UIKit.h>

// Metal 直绘：CAMetalLayer 挂游戏根视图，无额外 window
@interface MetalESP : NSObject
@property(nonatomic, strong) CAMetalLayer* layer;
- (void)attachTo:(UIView*)host;
- (void)drawLines:(const float*)v count:(int)n color:(float[4])c; // 屏幕坐标 line verts
@end
