#import "mtesp.h"
#import <Metal/Metal.h>

static const char* SRC =
"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct U { float2 size; };\n"
"struct V { float4 p [[position]]; };\n"
"vertex V vout(float2 pos [[attribute(0)]], constant U& u [[buffer(1)]]) {\n"
"  V o; o.p = float4(pos.x / u.size.x * 2.0 - 1.0, 1.0 - pos.y / u.size.y * 2.0, 0, 1); return o;\n"
"}\n"
"fragment float4 fout(V i [[stage_in]]) { return float4(0.2, 1.0, 0.3, 1.0); }\n";

@protocol VE <NSObject>
- (void)setVertexBuffer:(id)b offset:(NSUInteger)o index:(NSUInteger)i;
- (void)setVertexBytes:(const void*)b length:(NSUInteger)l index:(NSUInteger)i;
@end

@implementation MetalESP {
    id<MTLDevice> _dev;
    id<MTLCommandQueue> _q;
    id<MTLRenderPipelineState> _ps;
}

- (void)attachTo:(UIView*)host {
    _dev = MTLCreateSystemDefaultDevice();
    _q = [_dev newCommandQueue];
    self.layer = [CAMetalLayer layer];
    self.layer.device = _dev;
    self.layer.frame = host.bounds;
    [host.layer insertSublayer:self.layer atIndex:0];

    MTLVertexDescriptor* vd = [MTLVertexDescriptor vertexDescriptor];
    vd.attributes[0].offset = 0;
    vd.attributes[0].format = MTLVertexFormatFloat2;
    vd.attributes[0].bufferIndex = 0;
    vd.layouts[0].stride = 8;

    NSError* err = nil;
    id<MTLLibrary> lib = [_dev newLibraryWithSource:@(SRC) options:nil error:&err];
    MTLRenderPipelineDescriptor* pd = [MTLRenderPipelineDescriptor new];
    pd.vertexFunction = [lib newFunctionWithName:@"vout"];
    pd.fragmentFunction = [lib newFunctionWithName:@"fout"];
    pd.vertexDescriptor = vd;
    pd.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    _ps = [_dev newRenderPipelineStateWithDescriptor:pd error:&err];
    if (err) NSLog(@"DT mtesp: %@", err);
}

- (void)drawLines:(const float*)v count:(int)n color:(float[4])c {
    if (!_ps || n <= 0) return;
    id<CAMetalDrawable> dr = [self.layer nextDrawable];
    if (!dr) return;
    id<MTLCommandBuffer> cb = [_q commandBuffer];
    MTLRenderPassDescriptor* rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = dr.texture;
    rp.colorAttachments[0].loadAction = MTLLoadActionClear;
    rp.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
    [enc setRenderPipelineState:_ps];
    id<MTLBuffer> vb = [_dev newBufferWithBytes:v length:(NSUInteger)n * 8 options:MTLResourceStorageModeShared];
    [(id<VE>)enc setVertexBuffer:vb offset:0 index:0];
    struct { float x, y; } u; u.x = (float)self.layer.bounds.size.width; u.y = (float)self.layer.bounds.size.height;
    [(id<VE>)enc setVertexBytes:&u length:sizeof(u) index:1];
    [enc drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:n];
    [enc endEncoding];
    [cb presentDrawable:dr];
    [cb commit];
}
@end
