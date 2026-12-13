#import "Frames.h"
#import <MobileVLCKit/MobileVLCKit.h>
#import <objc/runtime.h>
#import <MobileVLCKit/vlc/vlc.h>

// The category is shipped with VLCKit 3.7.5 (VLCLibVLCBridging.h).
@interface VLCMediaPlayer (LibVLCBridging)
@property (readonly) void *libVLCMediaPlayer;
@end
@interface YoruSurface : NSObject {
@public
    void *pixels;
    unsigned width,height,stride;
    BOOL queued;
}
@property(nonatomic,weak) UIImageView *canvas;
@end
@implementation YoruSurface
- (void)dealloc {free(pixels);}
@end

// VLC's vmem output composites subtitles into the output frame. Keep one
// aligned plane and at most one pending frame on the main queue.
static unsigned setup(void **ptr,char *fmt,unsigned *w,unsigned *h,unsigned *pitch,unsigned *lines) {
    YoruSurface *s=(__bridge YoruSurface *)*ptr;
    if(!*w || !*h || *w>8192 || *h>8192) return 0;
    double scale=MIN(1.0,MIN(1280.0/(*w),720.0/(*h)));
    *w=MAX(2,((unsigned)(*w*scale))&~1u);
    *h=MAX(2,((unsigned)(*h*scale))&~1u);
    memcpy(fmt,"RV32",4);
    s->width=*w; s->height=*h;
    *pitch=s->stride=(*w*4+31)&~31u;
    *lines=(*h+31)&~31u;
    free(s->pixels); s->pixels=NULL;
    return posix_memalign(&s->pixels,32,(size_t)*pitch * *lines) ? 0:1;
}
static void *lockFrame(void *ptr,void **planes) {
    YoruSurface *s=(__bridge YoruSurface *)ptr;
    *planes=s->pixels;
    return NULL;
}
static void present(void *ptr,void *picture) {
    @autoreleasepool {
        YoruSurface *s=(__bridge YoruSurface *)ptr;
        @synchronized(s){ if(s->queued)return; s->queued=YES; }
        CFDataRef copy=CFDataCreate(NULL,s->pixels,s->stride*s->height);
        CGDataProviderRef data=CGDataProviderCreateWithCFData(copy);
        CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();
        CGImageRef frame=CGImageCreate(s->width,s->height,8,32,s->stride,rgb,kCGBitmapByteOrder32Little|(CGBitmapInfo)kCGImageAlphaNoneSkipFirst,data,NULL,false,kCGRenderingIntentDefault);
        CGColorSpaceRelease(rgb); CGDataProviderRelease(data);CFRelease(copy);
        dispatch_async(dispatch_get_main_queue(),^{
            if(frame){s.canvas.image=[UIImage imageWithCGImage:frame]; CGImageRelease(frame);}
            @synchronized(s){s->queued=NO;}
        });
    }
}
void YoruInstallFrames(id player,UIImageView *canvas){
    VLCMediaPlayer *p=player;
    YoruSurface *s=[YoruSurface new]; s.canvas=canvas;
    static char key;
    objc_setAssociatedObject(p,&key,s,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    libvlc_video_set_callbacks(p.libVLCMediaPlayer,lockFrame,NULL,present,(__bridge void *)s);
    libvlc_video_set_format_callbacks(p.libVLCMediaPlayer,setup,NULL);
}
