#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "Virtual.h"
@protocol TemporaryDescriptor <NSObject>
@property(copy) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, vendorID, productID, serialNum, serialNumber;
@property CGSize sizeInMillimeters;
@property CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
- (void)setDispatchQueue:(dispatch_queue_t)queue;
@end
@protocol TemporaryMode <NSObject>
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end
@protocol TemporarySettings <NSObject>
@property unsigned int hiDPI, rotation;
@property(strong) NSArray *modes;
@end
@protocol TemporaryDisplay <NSObject>
- (instancetype)initWithDescriptor:(id)desc;
- (BOOL)applySettings:(id)settings;
- (unsigned int)displayID;
@end
static id<TemporaryDisplay> active;
uint32_t startPortrait(void) {
 @autoreleasepool {
  if (active) return 0;
  @try {
    id<TemporaryDescriptor> d=[NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    id<TemporarySettings> s=[NSClassFromString(@"CGVirtualDisplaySettings") new];
    id<TemporaryMode> m=[(id<TemporaryMode>)[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:810 height:1440 refreshRate:60.0];
    if (!d || !s || !m) return 0;
    [d setDispatchQueue:dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0)];
    d.name=@"CFORCE 810 HiDPI";
    d.vendorID=0x5A53; d.productID=0x0810;
    uint32_t n=0x43468101u;
    d.serialNum=n; d.serialNumber=n;
    d.maxPixelsWide=1620; d.maxPixelsHigh=2880;
    d.sizeInMillimeters=CGSizeMake(194.4,345.6);
    d.whitePoint=CGPointMake(0.3127,0.3290);
    d.redPrimary=CGPointMake(0.64,0.33);
    d.greenPrimary=CGPointMake(0.30,0.60);
    d.bluePrimary=CGPointMake(0.15,0.06);
    s.hiDPI=1; s.rotation=0; s.modes=@[m];
    active=[(id<TemporaryDisplay>)[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
    if (![active applySettings:s]) {active=nil;return 0;}
    return [active displayID];
  } @catch (NSException *e) {
    fprintf(stderr,"Virtual display: %s\n",e.name.UTF8String);
    active=nil; return 0;
  }
 }
}
void stopPortrait(void) {active=nil;}
