// Synthetic 720p to 1440p test. No game files or window required.
#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#include <cstdio>
int main() {
  @autoreleasepool {
    id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
    if (!gpu) { puts("No Metal device visible in this session."); return 2; }
    printf("Device: %s\n", gpu.name.UTF8String);
    if (![MTLFXSpatialScalerDescriptor supportsDevice:gpu]) return 3;
    auto d = [MTLFXSpatialScalerDescriptor new];
    d.inputWidth=1280; d.inputHeight=720;
    d.outputWidth=2560; d.outputHeight=1440;
    d.colorTextureFormat=d.outputTextureFormat=MTLPixelFormatBGRA8Unorm;
    auto scaler=[d newSpatialScalerWithDevice:gpu];
    if (!scaler) { puts("Scaler creation failed"); return 4; }
    auto texture = [&](NSUInteger w, NSUInteger h, MTLTextureUsage usage) {
      auto t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:d.colorTextureFormat
              width:w height:h mipmapped:NO];
      t.storageMode=MTLStorageModePrivate; t.usage=usage;
      return [gpu newTextureWithDescriptor:t];
    };
    auto src=texture(1280,720,scaler.colorTextureUsage | MTLTextureUsageRenderTarget);
    auto dst=texture(2560,1440,scaler.outputTextureUsage);
    auto pixel=[gpu newBufferWithLength:256 options:MTLResourceStorageModeShared];
    auto queue=[gpu newCommandQueue];
    if (!src || !dst || !pixel || !queue) return 5;
    scaler.colorTexture=src; scaler.outputTexture=dst;
    for (int red=0;red<2;red++) {
      auto cmd=[queue commandBuffer];
      auto pass=[MTLRenderPassDescriptor renderPassDescriptor];
      auto color=pass.colorAttachments[0];
      color.texture=src; color.loadAction=MTLLoadActionClear; color.storeAction=MTLStoreActionStore;
      color.clearColor=MTLClearColorMake(red,0,1-red,1);
      [[cmd renderCommandEncoderWithDescriptor:pass] endEncoding];
      [scaler encodeToCommandBuffer:cmd];
      auto blit=[cmd blitCommandEncoder];
      [blit copyFromTexture:dst sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(1280,720,0)
          sourceSize:MTLSizeMake(1,1,1) toBuffer:pixel destinationOffset:0
          destinationBytesPerRow:256 destinationBytesPerImage:256];
      [blit endEncoding]; [cmd commit]; [cmd waitUntilCompleted];
      if (cmd.status!=MTLCommandBufferStatusCompleted) { NSLog(@"%@",cmd.error); return 6; }
      auto p=(unsigned char*)pixel.contents;
      printf("BGRA: %u %u %u %u\n",p[0],p[1],p[2],p[3]);
      if (p[2*red]<230 || p[2-2*red]>25 || p[1]>25) return 7;
    }
    puts("PASS: MetalFX Spatial 1280x720 -> 2560x1440");
  }
}
