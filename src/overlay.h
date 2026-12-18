#pragma once
#import <UIKit/UIKit.h>

// 透明覆盖窗：所有 ESP 图形与菜单按钮都画在这层
@interface Overlay : UIView
@property(nonatomic, strong) CAShapeLayer* boxLayer;
@property(nonatomic, strong) CAShapeLayer* lineLayer;
@property(nonatomic, strong) CATextLayer*  textLayer;
@property(nonatomic, assign) CGSize size;
- (void)ensureForSize:(CGSize)s;
@end
