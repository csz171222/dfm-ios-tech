#import "overlay.h"

@implementation Overlay

- (void)ensureForSize:(CGSize)s {
    self.size = s;
    self.frame = CGRectMake(0, 0, s.width, s.height);
    if (!self.boxLayer) {
        self.boxLayer = [CAShapeLayer layer];
        self.boxLayer.strokeColor = [[UIColor greenColor] CGColor];
        self.boxLayer.fillColor = nil;
        self.boxLayer.lineWidth = 1.5;
        [self.layer addSublayer:self.boxLayer];

        self.lineLayer = [CAShapeLayer layer];
        self.lineLayer.strokeColor = [[UIColor yellowColor] CGColor];
        self.lineLayer.fillColor = nil;
        self.lineLayer.lineWidth = 1.0;
        [self.layer addSublayer:self.lineLayer];

        self.textLayer = [CATextLayer layer];
        self.textLayer.fontSize = 11;
        self.textLayer.foregroundColor = [[UIColor whiteColor] CGColor];
        self.textLayer.alignmentMode = kCTLeftTextAlignment;
        [self.layer addSublayer:self.textLayer];
    }
}

@end
