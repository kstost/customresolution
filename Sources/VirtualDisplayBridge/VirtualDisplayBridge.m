#import "VirtualDisplayBridge.h"

// CoreGraphics 안에 있지만 공개 헤더에는 없는 클래스들.
// 클래스 이름을 직접 쓰면 링크 단계에서 심볼이 필요해지므로,
// 실행 중에 NSClassFromString으로 찾고 아래 프로토콜로 메서드 모양만 알려 준다.

@protocol CRPrivateVirtualDisplayDescriptor <NSObject>
@property (nonatomic, copy) NSString *name;
@property (nonatomic) unsigned int maxPixelsWide;
@property (nonatomic) unsigned int maxPixelsHigh;
@property (nonatomic) CGSize sizeInMillimeters;
@property (nonatomic) unsigned int vendorID;
@property (nonatomic) unsigned int productID;
@property (nonatomic) unsigned int serialNum;
@property (nonatomic, copy) void (^terminationHandler)(id, id);
@optional
@property (nonatomic, strong) dispatch_queue_t queue;
- (void)setDispatchQueue:(dispatch_queue_t)queue;
@end

@protocol CRPrivateVirtualDisplayMode <NSObject>
- (instancetype)initWithWidth:(NSUInteger)width
                       height:(NSUInteger)height
                  refreshRate:(CGFloat)refreshRate;
@end

@protocol CRPrivateVirtualDisplaySettings <NSObject>
@property (nonatomic, strong) NSArray *modes;
@property (nonatomic) unsigned int hiDPI;
@end

@protocol CRPrivateVirtualDisplay <NSObject>
@property (nonatomic, readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(id)descriptor;
- (BOOL)applySettings:(id)settings;
@end

@implementation CRVirtualDisplay {
    id<CRPrivateVirtualDisplay> _display;
}

+ (BOOL)isSupported {
    return NSClassFromString(@"CGVirtualDisplay") != Nil
        && NSClassFromString(@"CGVirtualDisplayDescriptor") != Nil
        && NSClassFromString(@"CGVirtualDisplaySettings") != Nil
        && NSClassFromString(@"CGVirtualDisplayMode") != Nil;
}

- (instancetype)initWithName:(NSString *)name
                serialNumber:(NSInteger)serialNumber
               maxPixelsWide:(NSInteger)maxPixelsWide
               maxPixelsHigh:(NSInteger)maxPixelsHigh
           sizeInMillimeters:(CGSize)sizeInMillimeters {
    if (!CRVirtualDisplay.isSupported || maxPixelsWide <= 0 || maxPixelsHigh <= 0) {
        return nil;
    }
    self = [super init];
    if (self == nil) {
        return nil;
    }

    id<CRPrivateVirtualDisplayDescriptor> descriptor =
        [[NSClassFromString(@"CGVirtualDisplayDescriptor") alloc] init];
    if (descriptor == nil) {
        return nil;
    }

    // macOS 버전에 따라 큐를 넘기는 메서드 이름이 다를 수 있어 둘 다 확인한다.
    dispatch_queue_t queue = dispatch_get_main_queue();
    if ([descriptor respondsToSelector:@selector(setDispatchQueue:)]) {
        [descriptor setDispatchQueue:queue];
    } else if ([descriptor respondsToSelector:@selector(setQueue:)]) {
        descriptor.queue = queue;
    }

    descriptor.name = name;
    descriptor.maxPixelsWide = (unsigned int)maxPixelsWide;
    descriptor.maxPixelsHigh = (unsigned int)maxPixelsHigh;
    descriptor.sizeInMillimeters = sizeInMillimeters;
    // 값을 고정해 두면 macOS가 이 가상 화면을 같은 화면으로 기억한다.
    // 일련번호가 다르면 다른 화면으로 취급되어 두 개를 동시에 만들 수 있다.
    descriptor.vendorID = 0xC0DE;
    descriptor.productID = 0x1609;
    descriptor.serialNum = (unsigned int)serialNumber;

    __weak CRVirtualDisplay *weakSelf = self;
    descriptor.terminationHandler = ^(id sender, id display) {
        CRVirtualDisplay *strongSelf = weakSelf;
        void (^handler)(void) = strongSelf.onTerminate;
        if (handler != nil) {
            handler();
        }
    };

    id<CRPrivateVirtualDisplay> display =
        [(id<CRPrivateVirtualDisplay>)[NSClassFromString(@"CGVirtualDisplay") alloc]
            initWithDescriptor:descriptor];
    if (display == nil || display.displayID == kCGNullDirectDisplay) {
        return nil;
    }

    _display = display;
    _displayID = display.displayID;
    _maxPixelsWide = maxPixelsWide;
    _maxPixelsHigh = maxPixelsHigh;
    return self;
}

- (BOOL)applyModes:(const CGSize *)pixelSizes
             count:(NSInteger)count
       refreshRate:(double)refreshRate
             hiDPI:(BOOL)hiDPI {
    Class modeClass = NSClassFromString(@"CGVirtualDisplayMode");
    id<CRPrivateVirtualDisplaySettings> settings =
        [[NSClassFromString(@"CGVirtualDisplaySettings") alloc] init];
    if (modeClass == Nil || settings == nil || pixelSizes == NULL || count <= 0) {
        return NO;
    }

    NSMutableArray *modes = [NSMutableArray arrayWithCapacity:(NSUInteger)count];
    for (NSInteger i = 0; i < count; i++) {
        id mode = [(id<CRPrivateVirtualDisplayMode>)[modeClass alloc]
            initWithWidth:(NSUInteger)pixelSizes[i].width
                   height:(NSUInteger)pixelSizes[i].height
              refreshRate:refreshRate];
        if (mode != nil) {
            [modes addObject:mode];
        }
    }
    if (modes.count == 0) {
        return NO;
    }

    settings.hiDPI = hiDPI ? 1 : 0;
    settings.modes = modes;
    return [_display applySettings:settings];
}

@end
