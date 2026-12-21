#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include <stdlib.h>

static id (*original)(id, SEL, id, NSError **);
static void (*originalSet)(id, SEL, id);
static char fallbackKey;


static id compat(id self, SEL cmd, id f, NSError **error) {
    NSError *e = nil;
    NSString *n = [f name];

    NSArray *bad = @[
        @"FfxSSSR_ResolveTemporal_FfxSSSR_ResolveTemporal",
        @"FfxSSSR_ResolveSpatial_FfxSSSR_ResolveSpatial",
        @"FfxSSSR_Intersect_FfxSSSR_Intersect",
        @"FfxSSSR_ClassifyTiles_FfxSSSR_ClassifyTiles",
        @"FfxSSSR_BlurReflections_FfxSSSR_BlurReflections",
        @"ScreenSpaceShadows_CS_ScreenSpaceShadows_32",
        @"ScreenSpaceShadows_CS_ScreenSpaceShadows_64",
        @"ScreenSpaceShadows_CS_ScreenSpaceShadows_32_MS",
        @"ScreenSpaceShadows_CS_ScreenSpaceShadows_64_MS",
        @"ScreenSpaceShadowsArray_CS_ScreenSpaceShadows_32_Array",
        @"ScreenSpaceShadowsArray_CS_ScreenSpaceShadows_64_Array",
        @"ScreenSpaceShadowsArray_CS_ScreenSpaceShadows_32_MS_Array",
        @"ScreenSpaceShadowsArray_CS_ScreenSpaceShadows_64_MS_Array"
    ];

    id p = nil;

    if ([bad containsObject:
        [[n componentsSeparatedByString:@"::"] lastObject]]) {

        NSLog(@"MetalCompat bypass: %@", n);

        id lib = [self newLibraryWithSource:
            @"kernel void hao_noop() {}"
            options:nil error:&e];

        id fn = [lib newFunctionWithName:@"hao_noop"];
        if (fn) p = original(self, cmd, fn, &e);
        [fn release];
        [lib release];

        if (p) {
            objc_setAssociatedObject(p, &fallbackKey,
                @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSLog(@"MetalCompat fallback: %@", n);
        }
    } else {
        NSLog(@"MetalCompat compiling: %@", n);
        p = original(self, cmd, f, &e);
        NSLog(@"MetalCompat %@: %@", p ? @"PASS" : @"FAIL", n);
    }

    if (error) *error = p ? nil : e;
    return p;
}

static void guardSet(id self, SEL cmd, id p) {
    if (objc_getAssociatedObject(p, &fallbackKey)) {
        NSLog(@"MetalCompat: fallback pipeline was bound!");
        abort();
    }
    originalSet(self, cmd, p);
}


static id (*originalRender)(id, SEL,
    MTLRenderPipelineDescriptor *, MTLPipelineOption,
    MTLRenderPipelineReflection **, NSError **);

static void (*originalRenderSet)(id, SEL, id);

static id compatRender(id self, SEL cmd,
    MTLRenderPipelineDescriptor *desc, MTLPipelineOption opts,
    MTLRenderPipelineReflection **reflection, NSError **error) {

    NSError *e = nil;
    id p = nil;

    NSString *vs = desc.vertexFunction.name;
    NSString *ps = desc.fragmentFunction.name;

    
    BOOL skip =
        [vs containsString:@"GameEditor_GameEditor_Grid_VS"] &&
        [ps containsString:@"GameEditor_GameEditor_Grid_PS"];

    if (!skip)
        p = originalRender(self, cmd, desc, opts, reflection, &e);

    if (skip) {
        id lib = [self newLibraryWithSource:
            @"vertex void hao_noop_vertex() {}"
            options:nil error:&e];

        MTLRenderPipelineDescriptor *d =
            [MTLRenderPipelineDescriptor new];

        id fn = [lib newFunctionWithName:@"hao_noop_vertex"];
        d.vertexFunction = fn;
        d.colorAttachments[0].pixelFormat =
            MTLPixelFormatBGRA8Unorm;
        d.rasterizationEnabled = NO;

        if (fn)
            p = originalRender(self, cmd, d, opts, reflection, &e);

        [fn release];
        [d release];
        [lib release];

        if (p) {
            objc_setAssociatedObject(p, &fallbackKey,
                @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSLog(@"MetalCompat render fallback: %@", vs);
        }
    }

    if (error) *error = p ? nil : e;
    return p;
}

static void guardRenderSet(id self, SEL cmd, id p) {
    if (objc_getAssociatedObject(p, &fallbackKey)) {
        NSLog(@"MetalCompat: fallback render pipeline was bound!");
        abort();
    }
    originalRenderSet(self, cmd, p);
}

static void installRender(id d, id q) {
    MTLTextureDescriptor *td = [MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
        width:16 height:16 mipmapped:NO];

    td.usage = MTLTextureUsageRenderTarget;
    id tex = [d newTextureWithDescriptor:td];
    if (!tex) return;

    MTLRenderPassDescriptor *rp =
        [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = tex;
    rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;

    id enc = [[q commandBuffer] renderCommandEncoderWithDescriptor:rp];

    SEL gs = @selector(setRenderPipelineState:);
    Class ec = object_getClass(enc);
    Method gm = class_getInstanceMethod(ec, gs);

    if (gm) {
        originalRenderSet = (void *)method_getImplementation(gm);
        class_replaceMethod(ec, gs, (IMP)guardRenderSet,
            method_getTypeEncoding(gm));
    }

    [enc endEncoding];
    [tex release];
    if (!gm) return;

    SEL rs = @selector(newRenderPipelineStateWithDescriptor:options:reflection:error:);
    Class dc = object_getClass(d);
    Method rm = class_getInstanceMethod(dc, rs);
    if (!rm) return;

    originalRender = (void *)method_getImplementation(rm);
    class_replaceMethod(dc, rs, (IMP)compatRender,
        method_getTypeEncoding(rm));

    NSLog(@"MetalCompat render hook installed");
}



static id (*originalTexture)(id, SEL, MTLTextureDescriptor *);

static id traceTexture(id self, SEL cmd, MTLTextureDescriptor *d) {
    MTLTextureSwizzleChannels c = d.swizzle;

    if (c.red != MTLTextureSwizzleRed ||
        c.green != MTLTextureSwizzleGreen ||
        c.blue != MTLTextureSwizzleBlue ||
        c.alpha != MTLTextureSwizzleAlpha) {

        NSLog(@"MetalCompat SWIZZLE: format=%lu size=%lux%lu "
               "usage=%lu channels=%u,%u,%u,%u",
            (unsigned long)d.pixelFormat,
            (unsigned long)d.width, (unsigned long)d.height,
            (unsigned long)d.usage,
            (unsigned)c.red, (unsigned)c.green,
            (unsigned)c.blue, (unsigned)c.alpha);
    }

    
    if ((d.pixelFormat == MTLPixelFormatBC3_RGBA_sRGB &&
        c.red == MTLTextureSwizzleGreen &&
        c.green == MTLTextureSwizzleGreen &&
        c.blue == MTLTextureSwizzleGreen &&
        c.alpha == MTLTextureSwizzleAlpha) ||
        ((d.pixelFormat == MTLPixelFormatBC1_RGBA || d.pixelFormat == MTLPixelFormatBC7_RGBAUnorm) &&
         c.red == MTLTextureSwizzleRed &&
         c.green == MTLTextureSwizzleGreen &&
         c.blue == MTLTextureSwizzleBlue &&
         c.alpha == MTLTextureSwizzleOne)) {

        MTLTextureDescriptor *copy = [d copy];
        copy.swizzle = MTLTextureSwizzleChannelsDefault;
        id tex = originalTexture(self, cmd, copy);
        [copy release];

        NSLog(@"MetalCompat diagnostic unswizzle: %p", tex);
        return tex;
    }

    return originalTexture(self, cmd, d);

}

static void installTextureTrace(id d) {
    SEL sel = @selector(newTextureWithDescriptor:);
    Class cls = object_getClass(d);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    originalTexture = (void *)method_getImplementation(m);
    class_replaceMethod(cls, sel, (IMP)traceTexture,
        method_getTypeEncoding(m));
}

__attribute__((constructor))
static void install(void) {
    @autoreleasepool {
        id d = MTLCreateSystemDefaultDevice();
        id q = [d newCommandQueue];
        id enc = [[q commandBuffer] computeCommandEncoder];

        SEL s = @selector(setComputePipelineState:);
        Class ec = object_getClass(enc);
        Method gm = class_getInstanceMethod(ec, s);

        if (!gm) {
            NSLog(@"MetalCompat: encoder guard unavailable");
            return;
        }

        originalSet = (void *)method_getImplementation(gm);
        class_replaceMethod(ec, s, (IMP)guardSet,
                           method_getTypeEncoding(gm));
        [enc endEncoding];
        
        
        
        installRender(d, q); [q release];

        SEL c = @selector(newComputePipelineStateWithFunction:error:);
        Class dc = object_getClass(d);
        Method m = class_getInstanceMethod(dc, c);
        if (!m) return;

        original = (void *)method_getImplementation(m);
        class_replaceMethod(dc, c, (IMP)compat,
                           method_getTypeEncoding(m));

        installTextureTrace(d);
NSLog(@"MetalCompat installed");
    }
}
