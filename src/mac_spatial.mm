#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#include "mac_spatial.h"
#include <cstring>

namespace outrun::macfx {
namespace {
struct Spatial {
  id<MTLCommandQueue> queue = nil;
  id<MTLFXSpatialScaler> scaler = nil;
  id<MTLBuffer> result = nil;
  unsigned w = 0, h = 0;
  bool failed = false;
  bool setup(unsigned width, unsigned height) {
    auto gpu = MTLCreateSystemDefaultDevice();
    if (!gpu || ![MTLFXSpatialScalerDescriptor supportsDevice:gpu]) return false;
    auto d = [MTLFXSpatialScalerDescriptor new];
    d.inputWidth = width; d.inputHeight = height;
    d.outputWidth = width*2; d.outputHeight = height*2;
    d.colorTextureFormat = d.outputTextureFormat = MTLPixelFormatBGRA8Unorm;
    scaler = [d newSpatialScalerWithDevice:gpu];
    queue = [gpu newCommandQueue];
    if (!scaler || !queue) return false;
    auto make = [&](NSUInteger x, NSUInteger y, MTLTextureUsage usage, MTLStorageMode mode) {
      auto td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:d.colorTextureFormat
                   width:x height:y mipmapped:NO];
      td.storageMode = mode;
      td.usage = usage;
      return [gpu newTextureWithDescriptor:td];
    };
    scaler.colorTexture = make(width,height,scaler.colorTextureUsage,MTLStorageModeShared);
    scaler.outputTexture = make(width*2,height*2,scaler.outputTextureUsage,MTLStorageModePrivate);
    result = [gpu newBufferWithLength:size_t(width)*height*16 options:MTLResourceStorageModeShared];
    if (!scaler.colorTexture || !scaler.outputTexture || !result) return false;
    w = width; h = height;
    return true;
  }
  bool run(uint8_t* pixels, unsigned width, unsigned height) {
    if ((w != width || h != height) && !setup(width,height)) return false;
    [scaler.colorTexture replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0
          withBytes:pixels bytesPerRow:w*4];
    auto cmd = [queue commandBuffer];
    if (!cmd) return false;
    [scaler encodeToCommandBuffer:cmd];
    auto blit = [cmd blitCommandEncoder];
    if (!blit) return false;
    [blit copyFromTexture:scaler.outputTexture sourceSlice:0 sourceLevel:0
       sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(w*2,h*2,1)
       toBuffer:result destinationOffset:0 destinationBytesPerRow:w*8
       destinationBytesPerImage:result.length];
    [blit endEncoding];
    [cmd commit];
    [cmd waitUntilCompleted];
    if (cmd.status != MTLCommandBufferStatusCompleted) return false;
    std::memcpy(pixels,result.contents,result.length);
    return true;
  }
};
}
bool upscale(uint8_t* pixels, unsigned width, unsigned height) {
  static Spatial fx;
  if (fx.failed || !pixels || width != 1280 || height != 720) return false;
  @autoreleasepool {
    @try { if (fx.run(pixels,width,height)) return true; }
    @catch (NSException* e) { NSLog(@"MetalFX: %@",e); }
    fx.failed = true;
    return false;
  }
}
}
