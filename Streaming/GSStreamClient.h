#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol GSStreamDelegate <NSObject>
- (void)streamLog:(NSString *)message;
- (void)streamStateChanged:(NSString *)state;
- (void)streamRegistered:(NSData *)registKey
                 morning:(NSData *)morning
                nickname:(NSString *)nickname;
- (void)streamAudioScaled:(const float *)samples frames:(int)frames channels:(int)channels;
- (void)streamVideoNAL:(const uint8_t *)data size:(size_t)size;
@end

@interface GSStreamClient : NSObject

@property (nonatomic, weak, nullable) id<GSStreamDelegate> delegate;
@property (nonatomic, readonly) BOOL registered;
@property (nonatomic, readonly) BOOL streaming;

/// 用 PS5 的 8 位配对码注册，成功后通过 delegate 返回。
- (void)registerHost:(NSString *)host
               psnId:(NSString *)psnId
                 pin:(NSString *)pin
                 ps5:(BOOL)ps5;

/// 用注册得到的 regist key + morning(RP-Key) 直接建流。
- (void)connectHost:(NSString *)host
          registKey:(NSData *)registKey
            morning:(NSData *)morning
              psnId:(NSString *)psnId
                ps5:(BOOL)ps5
            bitrate:(int)bitrateMbps
              codec:(int)codec;

- (void)setControllerState:(uint32_t)buttons
                     leftX:(int16_t)leftX
                     leftY:(int16_t)leftY
                    rightX:(int16_t)rightX
                    rightY:(int16_t)rightY
                    l2:(uint8_t)l2
                    r2:(uint8_t)r2;

- (void)stop;

@end

NS_ASSUME_NONNULL_END
