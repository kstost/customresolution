#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

/// macOS 비공개 API인 CGVirtualDisplay(가상 디스플레이)를 Swift에서 쓰기 쉽게 감싼 클래스.
/// 이 객체가 살아 있는 동안만 가상 디스플레이가 존재하고, 해제되면 화면도 사라진다.
@interface CRVirtualDisplay : NSObject

/// 이 macOS에 CGVirtualDisplay 관련 클래스가 있는지
@property (class, nonatomic, readonly) BOOL isSupported;

@property (nonatomic, readonly) CGDirectDisplayID displayID;
// Swift에서 Int로 쓰도록 NSInteger를 쓴다 (NSUInteger는 UInt가 된다).
@property (nonatomic, readonly) NSInteger maxPixelsWide;
@property (nonatomic, readonly) NSInteger maxPixelsHigh;

/// 시스템이 가상 디스플레이를 종료했을 때 메인 스레드에서 호출된다.
@property (nonatomic, copy, nullable) void (^onTerminate)(void);

/// 가상 디스플레이를 만든다. 만들 수 없으면 nil.
/// 동시에 두 개를 만들 때는 serialNumber를 서로 다르게 줘야 한다.
- (nullable instancetype)initWithName:(NSString *)name
                         serialNumber:(NSInteger)serialNumber
                        maxPixelsWide:(NSInteger)maxPixelsWide
                        maxPixelsHigh:(NSInteger)maxPixelsHigh
                    sizeInMillimeters:(CGSize)sizeInMillimeters
    NS_SWIFT_NAME(init(name:serialNumber:maxPixelsWide:maxPixelsHigh:sizeInMillimeters:));

/// 디스플레이 모드 목록(픽셀 단위)을 적용한다.
/// hiDPI가 YES면 macOS가 각 모드의 절반 크기를 선명한(Retina) 모드로도 제공한다.
- (BOOL)applyModes:(const CGSize *)pixelSizes
             count:(NSInteger)count
       refreshRate:(double)refreshRate
             hiDPI:(BOOL)hiDPI
    NS_SWIFT_NAME(applyModes(_:count:refreshRate:hiDPI:));

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
