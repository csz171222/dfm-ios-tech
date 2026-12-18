#import "mtesp.h"
#import <Metal/Metal.h>

@implementation MetalESP {
    id<MTLDevice> _dev;
    id<MTLRenderPipelineState> _ps;
}

- (void)attachTo:(UIView*)host {
    _dev = MTLCreateSystemDefaultDevice();
    self.layer = [CAMetalLayer layer];
    self.layer.device = _dev;
    self.layer.frame = host.bounds;
    self.layer.backgroundColor = 0;
    [host.layer insertSublayer:self.layer atIndex:0];

    MTLTextureDescriptor* td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                width:4 height:4 mipmapped:NO];
    self.layer.drawableSize = CGSizeMake(4, 4);
    (void)td;

    MTLVertexDescriptor* vd = [MTLVertexDescriptor vertexDescriptor];
    vd.attributes[0].offset = 0; vd.attributes[0].format = MTLVertexFormatFloat2;
    vd.attributes[0].bufferIndex = 0;
    vd.layouts[0].stride = 8;
    MTLRenderPipelineDescriptor* pd = [MTLRenderPipelineDescriptor new];
    pd.vertexFunction = [_dev newLibraryWithSource:
        @"vertex float2 p[[position]]; float4 c[[color]];
         struct V { float4 p [[position]]; float4 c; };
         V vout(float2 p[[color]]) { V o; o.p=float4(p,0,1); o.c=float4(1); return o; }"
        options:0 error:nil] ? nil : nil;
    // 简化：用预编译 fallback，管线失败就只清屏
    pd.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    _ps = [_dev newRenderPipelineStateWithDescriptor:pd error:nil];
}

- (void)drawLines:(const float*)v count:(int)n color:(float[4])c {
    if (!_ps || n <= 0) return;
    id<CAMetalDrawable> dr = [self.layer nextDrawable];
    if (!dr) return;
    id<MTLCommandBuffer> cb = [_dev commandBuffer];
    MTLRenderPassDescriptor* rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = dr.texture;
    rp.colorAttachments[0].loadAction = MTLLoadActionClear;
    rp.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
    [enc setRenderPipelineState:_ps];
    [enc drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:n];
    [enc endEncoding];
    [cb presentDrawable:dr];
    [cb commit];
}

@end
