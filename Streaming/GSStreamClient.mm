#import "GSStreamClient.h"

#include <chiaki/session.h>
#include <chiaki/regist.h>
#include <chiaki/log.h>
#include <chiaki/opusdecoder.h>
#include <chiaki/controller.h>

#include <memory>
#include <string>
#include <vector>

namespace {

void chiakiLogCb(ChiakiLogLevel level, const char *msg, void *user) {
    GSStreamClient *client = (__bridge GSStreamClient *)user;
    if (!client) return;
    NSString *text = [NSString stringWithUTF8String:msg ? msg : ""];
    dispatch_async(dispatch_get_main_queue(), ^{
        id<GSStreamDelegate> d = client.delegate;
        if ([d respondsToSelector:@selector(streamLog:)]) {
            [d streamLog:text];
        }
    });
}

}  // namespace

namespace {

/// 把用户输入的 PSN Account-ID 解析成 8 字节：
/// 十进制（按大端）或 Base64（解码后必须正好 8 字节）
BOOL GSPSNAccountIdFromString(NSString *text, uint8_t out[CHIAKI_PSN_ACCOUNT_ID_SIZE]) {
    NSString *trim = [(text ?: @"") stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trim.length == 0) return NO;

    NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
    if ([trim rangeOfCharacterFromSet:nonDigits].location == NSNotFound && trim.length <= 20) {
        unsigned long long value = strtoull(trim.UTF8String, NULL, 10);
        for (int i = CHIAKI_PSN_ACCOUNT_ID_SIZE - 1; i >= 0; i--) {
            out[i] = (uint8_t)(value & 0xFF);
            value >>= 8;
        }
        return YES;
    }

    NSData *decoded = [[NSData alloc] initWithBase64EncodedString:trim options:0];
    if (decoded.length == CHIAKI_PSN_ACCOUNT_ID_SIZE) {
        memcpy(out, decoded.bytes, CHIAKI_PSN_ACCOUNT_ID_SIZE);
        return YES;
    }
    return NO;
}

}  // namespace

@implementation GSStreamClient {
    ChiakiLog _log;
    ChiakiSession _session;
    ChiakiRegist _regist;
    ChiakiOpusDecoder _opus;
    BOOL _sessionInited;
    BOOL _opusInited;
    BOOL _registered;
    BOOL _streaming;
    int _audioChannels;
    int _audioRate;
    std::vector<float> _pcmScratch;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _audioChannels = 2;
        _audioRate = 48000;
        chiaki_log_init(&_log, CHIAKI_LOG_INFO | CHIAKI_LOG_WARNING | CHIAKI_LOG_ERROR | CHIAKI_LOG_VERBOSE,
                        chiakiLogCb, (__bridge void *)self);
    }
    return self;
}

- (BOOL)registered {
    return _registered;
}

- (BOOL)streaming {
    return _streaming;
}

- (void)emitState:(NSString *)state {
    dispatch_async(dispatch_get_main_queue(), ^{
        id<GSStreamDelegate> d = self.delegate;
        if ([d respondsToSelector:@selector(streamStateChanged:)]) {
            [d streamStateChanged:state];
        }
    });
}

#pragma mark - regist

- (void)registerHost:(NSString *)host
               psnId:(NSString *)psnId
                 pin:(NSString *)pin
                 ps5:(BOOL)ps5 {
    [self stop];

    ChiakiRegistInfo info = {};
    info.target = ps5 ? CHIAKI_TARGET_PS5_1 : CHIAKI_TARGET_PS4_10;
    info.host = host.UTF8String;
    info.broadcast = false;

    // PSN ID 可能是：十进制 account id / Base64 account id / 在线昵称
    NSString *trim = [psnId stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    uint8_t accountId[CHIAKI_PSN_ACCOUNT_ID_SIZE] = {0};
    const BOOL haveAccountId = GSPSNAccountIdFromString(trim, accountId);

    if (haveAccountId) {
        memcpy(info.psn_account_id, accountId, CHIAKI_PSN_ACCOUNT_ID_SIZE);
        info.psn_online_id = nullptr;
    } else {
        info.psn_online_id = trim.length > 0 ? trim.UTF8String : nullptr;
    }

    info.pin = pin.intValue;
    info.console_pin = 0;
    info.holepunch_info = nullptr;

    NSString *pinText = pin;
    [self emitState:@"注册中…"];

    ChiakiErrorCode err = chiaki_regist_start(&_regist, &_log, &info, [](ChiakiRegistEvent *event, void *user) {
        GSStreamClient *client = (__bridge GSStreamClient *)user;
        if (!client) return;
        if (event->type == CHIAKI_REGIST_EVENT_TYPE_FINISHED_SUCCESS) {
            client->_registered = YES;
            ChiakiRegisteredHost *h = event->registered_host;
            NSData *key = [NSData dataWithBytes:h->rp_regist_key length:CHIAKI_SESSION_AUTH_SIZE];
            NSMutableString *hex = [NSMutableString string];
            const uint8_t *bytes = (const uint8_t *)h->rp_regist_key;
            for (int i = 0; i < CHIAKI_SESSION_AUTH_SIZE; i++) {
                [hex appendFormat:@"%02x", bytes[i]];
            }
            NSString *nick = [NSString stringWithUTF8String:h->server_nickname];
            NSData *keyData = [NSData dataWithBytes:h->rp_regist_key length:CHIAKI_SESSION_AUTH_SIZE];
            NSData *morningData = [NSData dataWithBytes:h->rp_key length:0x10];
            dispatch_async(dispatch_get_main_queue(), ^{
                [client emitState:[NSString stringWithFormat:@"注册成功：%@", nick ?: @""]];
                id<GSStreamDelegate> d = client.delegate;
                if ([d respondsToSelector:@selector(streamRegistered:morning:nickname:)]) {
                    [d streamRegistered:keyData morning:morningData nickname:nick ?: @""];
                }
                if ([d respondsToSelector:@selector(streamLog:)]) {
                    [d streamLog:[NSString stringWithFormat:@"REGIST_KEY=%@", hex]];
                }
            });
            (void)key;
        } else if (event->type == CHIAKI_REGIST_EVENT_TYPE_FINISHED_FAILED) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [client emitState:@"注册失败（PIN 或 PSN ID 不正确）"];
            });
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                [client emitState:@"注册已取消"];
            });
        }
    }, (__bridge void *)self);

    if (err != CHIAKI_ERR_SUCCESS) {
        (void)pinText;
        [self emitState:[NSString stringWithFormat:@"注册启动失败：%s", chiaki_error_string(err)]];
    }
}

#pragma mark - session

- (void)connectHost:(NSString *)host
          registKey:(NSData *)registKey
            morning:(NSData *)morning
              psnId:(NSString *)psnId
                ps5:(BOOL)ps5
            bitrate:(int)bitrateMbps
              codec:(int)codec {
    [self tearDownSession];

    ChiakiConnectInfo info = {};
    info.ps5 = ps5;
    info.host = host.UTF8String;
    memset(info.regist_key, 0, sizeof(info.regist_key));
    if (registKey.length >= CHIAKI_SESSION_AUTH_SIZE) {
        memcpy(info.regist_key, registKey.bytes, CHIAKI_SESSION_AUTH_SIZE);
    } else {
        [self emitState:@"regist key 长度不对"];
        return;
    }

    // 关键：morning 必须来自注册响应的 RP-Key，否则控制会话加密对不上（403）
    memset(info.morning, 0, sizeof(info.morning));
    if (morning.length == sizeof(info.morning)) {
        memcpy(info.morning, morning.bytes, sizeof(info.morning));
    } else {
        [self emitState:@"缺少 morning(RP-Key)，请重新注册"];
        return;
    }
    chiaki_connect_video_profile_preset(&info.video_profile,
                                       CHIAKI_VIDEO_RESOLUTION_PRESET_360p,
                                       CHIAKI_VIDEO_FPS_PRESET_30);
    if (bitrateMbps > 0) {
        info.video_profile.bitrate = (unsigned int)bitrateMbps * 1000;
    }
    if (codec == 1) {
        info.video_profile.codec = CHIAKI_CODEC_H265;
    }
    info.video_profile_auto_downgrade = true;
    info.enable_dualsense = false;
    info.auto_regist = false;

    // 关键：建立会话时的 ctrl 登录也要带同一个 PSN Account-ID，否则 PS5 返回 403
    uint8_t accountId[CHIAKI_PSN_ACCOUNT_ID_SIZE] = {0};
    if (GSPSNAccountIdFromString(psnId, accountId)) {
        memcpy(info.psn_account_id, accountId, CHIAKI_PSN_ACCOUNT_ID_SIZE);
    }

    ChiakiErrorCode err = chiaki_session_init(&_session, &info, &_log);
    if (err != CHIAKI_ERR_SUCCESS) {
        [self emitState:[NSString stringWithFormat:@"会话初始化失败：%s", chiaki_error_string(err)]];
        return;
    }
    _sessionInited = YES;

    ChiakiSession *session = &_session;

    chiaki_opus_decoder_init(&_opus, &_log);
    _opusInited = YES;
    chiaki_opus_decoder_set_cb(&_opus, [](uint32_t ch, uint32_t rate, void *user) {
        GSStreamClient *client = (__bridge GSStreamClient *)user;
        if (!client) return;
        client->_audioChannels = (int)(ch ? ch : 2);
        client->_audioRate = (int)rate;
        NSLog(@"[gs] audio stream info: %u ch @ %u Hz", ch, rate);
    }, [](int16_t *buf, size_t samples_per_channel, void *user) {
        GSStreamClient *client = (__bridge GSStreamClient *)user;
        if (!client || !buf || samples_per_channel == 0) return;
        const int channels = client->_audioChannels > 0 ? client->_audioChannels : 2;
        const size_t total = samples_per_channel * (size_t)channels;
        float *copy = (float *)malloc(total * sizeof(float));
        if (!copy) return;
        for (size_t i = 0; i < total; i++) {
            copy[i] = (float)buf[i] / 32768.0f;
        }
        const int frames = (int)samples_per_channel;
        dispatch_async(dispatch_get_main_queue(), ^{
            id<GSStreamDelegate> d = client.delegate;
            if ([d respondsToSelector:@selector(streamAudioScaled:frames:channels:)]) {
                [d streamAudioScaled:copy frames:frames channels:channels];
            }
            free(copy);
        });
    }, (__bridge void *)self);

    ChiakiAudioSink sink;
    chiaki_opus_decoder_get_sink(&_opus, &sink);
    chiaki_session_set_audio_sink(session, &sink);

    chiaki_session_set_video_sample_cb(session, [](uint8_t *buf, size_t buf_size, int32_t frames_lost,
                                                   bool frame_recovered, void *user) -> bool {
        GSStreamClient *client = (__bridge GSStreamClient *)user;
        if (!client) return false;
        dispatch_async(dispatch_get_main_queue(), ^{
            id<GSStreamDelegate> d = client.delegate;
            if ([d respondsToSelector:@selector(streamVideoNAL:size:)]) {
                [d streamVideoNAL:buf size:buf_size];
            }
        });
        return true;
    }, (__bridge void *)self);

    chiaki_session_set_event_cb(session, [](ChiakiEvent *event, void *user) {
        GSStreamClient *client = (__bridge GSStreamClient *)user;
        if (!client || !event) return;
        const ChiakiEventType type = event->type;
        if (type == CHIAKI_EVENT_CONNECTED) {
            client->_streaming = YES;
            [client emitState:@"已连接，串流音频接收中…"];
        } else if (type == CHIAKI_EVENT_LOGIN_PIN_REQUEST) {
            [client emitState:@"主机要求输入配对码"];
        } else if (type == CHIAKI_EVENT_QUIT) {
            client->_streaming = NO;
            NSString *reason = event->quit.reason_str
                ? [NSString stringWithUTF8String:event->quit.reason_str]
                : @"";
            [client emitState:[NSString stringWithFormat:@"串流结束 %@", reason]];
        }
    }, (__bridge void *)self);

    err = chiaki_session_start(session);
    if (err != CHIAKI_ERR_SUCCESS) {
        [self emitState:[NSString stringWithFormat:@"会话启动失败：%s", chiaki_error_string(err)]];
        return;
    }
    [self emitState:@"连接中…"];
}

- (void)setControllerState:(uint32_t)buttons
                     leftX:(int16_t)leftX
                     leftY:(int16_t)leftY
                    rightX:(int16_t)rightX
                    rightY:(int16_t)rightY
                      l2:(uint8_t)l2
                      r2:(uint8_t)r2 {
    if (!_sessionInited) return;
    ChiakiControllerState state = {};
    state.buttons = buttons;
    state.left_x = leftX;
    state.left_y = leftY;
    state.right_x = rightX;
    state.right_y = rightY;
    state.l2_state = l2;
    state.r2_state = r2;
    chiaki_session_set_controller_state(&_session, &state);
}

#pragma mark - teardown

- (void)tearDownSession {
    if (_sessionInited) {
        chiaki_session_stop(&_session);
        chiaki_session_join(&_session);
        chiaki_session_fini(&_session);
        _sessionInited = NO;
    }
    if (_opusInited) {
        chiaki_opus_decoder_fini(&_opus);
        _opusInited = NO;
    }
    _streaming = NO;
}

- (void)stop {
    chiaki_regist_stop(&_regist);
    chiaki_regist_fini(&_regist);
    [self tearDownSession];
    _registered = NO;
}

- (void)dealloc {
    [self stop];
}

@end
