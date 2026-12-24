// Microphone to text through macOS: AVAudioEngine captures, SFSpeechRecognizer transcribes.
// Speech stays on this Mac when the language's model is installed; otherwise Apple's servers
// transcribe it, which `island_voice_local` reports. The island polls; all state is main-thread,
// except the level, which the audio thread writes.
#import <AVFoundation/AVFoundation.h>
#import <Speech/Speech.h>
#include <math.h>
#include <stdatomic.h>
#include <stdint.h>

enum { OFF = 0, ASKING = 1, LISTENING = 2, FINISHING = 3, READY = 4, FAILED = 5 };

static int state = OFF;
static uint64_t run; // bumped by every start and cancel; callbacks of older runs do nothing
static NSString *heard = @"";
static NSString *settled = @""; // earlier utterances, which the recognizer may stop repeating
static _Atomic float level;
static AVAudioEngine *engine;
static SFSpeechAudioBufferRecognitionRequest *request;
static SFSpeechRecognitionTask *task;

static void release_mic(void) {
    if (engine) {
        [engine.inputNode removeTapOnBus:0];
        [engine stop];
    }
    engine = nil;
    atomic_store(&level, 0);
}

static void fail(NSString *why) {
    release_mic();
    [task cancel];
    task = nil;
    request = nil;
    heard = why;
    state = FAILED;
}

static void on_result(SFSpeechRecognitionResult *r, NSError *err) {
    if (r) {
        NSString *now = r.bestTranscription.formattedString;
        BOOL repeats = settled.length == 0 || [now hasPrefix:settled];
        heard = repeats ? now : [NSString stringWithFormat:@"%@ %@", settled, now];
        if (r.speechRecognitionMetadata) settled = heard;
    }
    if (err || r.isFinal) {
        if (heard.length == 0 && err && state == LISTENING) {
            fail(err.localizedDescription);
            return;
        }
        release_mic();
        task = nil;
        request = nil;
        state = READY;
    }
}

static void begin_listening(NSString *lang, uint64_t mine) {
    SFSpeechRecognizer *rec = [[SFSpeechRecognizer alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:lang]];
    if (!rec || !rec.available) return fail([NSString stringWithFormat:@"no speech recognition for %@", lang]);
    request = [SFSpeechAudioBufferRecognitionRequest new];
    request.shouldReportPartialResults = YES;
    request.requiresOnDeviceRecognition = rec.supportsOnDeviceRecognition;
    if (@available(macOS 13.0, *)) request.addsPunctuation = YES;

    engine = [AVAudioEngine new];
    AVAudioFormat *fmt = [engine.inputNode outputFormatForBus:0];
    if (fmt.sampleRate <= 0 || fmt.channelCount == 0) return fail(@"no microphone");
    SFSpeechAudioBufferRecognitionRequest *into = request;
    [engine.inputNode installTapOnBus:0 bufferSize:1024 format:fmt block:^(AVAudioPCMBuffer *buf, AVAudioTime *when) {
        (void)when;
        [into appendAudioPCMBuffer:buf];
        const float *s = buf.floatChannelData ? buf.floatChannelData[0] : NULL;
        if (!s || buf.frameLength == 0) return;
        float sum = 0;
        for (AVAudioFrameCount i = 0; i < buf.frameLength; i++) sum += s[i] * s[i];
        atomic_store(&level, sqrtf(sum / (float)buf.frameLength));
    }];
    NSError *err = nil;
    [engine prepare];
    if (![engine startAndReturnError:&err]) return fail(err.localizedDescription ?: @"the microphone did not start");
    state = LISTENING;
    task = [rec recognitionTaskWithRequest:request resultHandler:^(SFSpeechRecognitionResult *r, NSError *e) {
        if (mine == run) on_result(r, e);
    }];
}

// Asks for permission when needed, then listens for `lang` (such as "en-US").
void island_voice_start(const uint8_t *lang_s, size_t lang_n) {
    @autoreleasepool {
        if (state == ASKING || state == LISTENING || state == FINISHING) return;
        uint64_t mine = ++run;
        heard = settled = @"";
        // macOS ends a process that asks without these keys, as an unbundled `make run` would.
        NSDictionary *info = NSBundle.mainBundle.infoDictionary;
        if (!info[@"NSMicrophoneUsageDescription"] || !info[@"NSSpeechRecognitionUsageDescription"]) {
            return fail(@"voice needs the installed app: make install");
        }
        NSString *lang = [[NSString alloc] initWithBytes:lang_s length:lang_n encoding:NSUTF8StringEncoding];
        state = ASKING;
        [SFSpeechRecognizer requestAuthorization:^(SFSpeechRecognizerAuthorizationStatus st) {
            [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL mic) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (mine != run) return;
                    if (st != SFSpeechRecognizerAuthorizationStatusAuthorized || !mic) {
                        fail(@"allow Microphone and Speech Recognition in System Settings > Privacy");
                    } else {
                        begin_listening(lang, mine);
                    }
                });
            }];
        }];
    }
}

// Stops the microphone and lets the recognizer finish what it heard.
void island_voice_finish(void) {
    if (state != LISTENING) return;
    state = FINISHING;
    uint64_t mine = run;
    release_mic();
    [request endAudio];
    // A recognizer that never says "final" must not hold the prompt back.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (mine != run || state != FINISHING) return;
        run++;
        [task cancel];
        task = nil;
        request = nil;
        state = READY;
    });
}

// Drops the recording, or acknowledges a READY or FAILED one.
void island_voice_reset(void) {
    run++;
    release_mic();
    [task cancel];
    task = nil;
    request = nil;
    state = OFF;
}

int32_t island_voice_state(void) { return state; }

double island_voice_level(void) { return atomic_load(&level); }

// 1 when `lang` is transcribed on this Mac, 0 when Apple's servers do it.
int32_t island_voice_local(const uint8_t *lang_s, size_t lang_n) {
    @autoreleasepool {
        NSString *lang = [[NSString alloc] initWithBytes:lang_s length:lang_n encoding:NSUTF8StringEncoding];
        return [[SFSpeechRecognizer alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:lang]].supportsOnDeviceRecognition;
    }
}

static int32_t copy_text(NSString *s, uint8_t *out, size_t n) {
    NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
    if (d.length > n) return -1;
    memcpy(out, d.bytes, d.length);
    return (int32_t)d.length;
}

// What was heard so far, or why it failed.
int32_t island_voice_text(uint8_t *out, size_t n) {
    @autoreleasepool { return copy_text(heard, out, n); }
}

// The user's languages that can be dictated, one locale per line, preferred first.
int32_t island_voice_langs(uint8_t *out, size_t n) {
    @autoreleasepool {
        NSSet<NSLocale *> *all = [SFSpeechRecognizer supportedLocales];
        NSMutableArray<NSString *> *ids = [NSMutableArray new];
        for (NSLocale *l in all) [ids addObject:[l.localeIdentifier stringByReplacingOccurrencesOfString:@"_" withString:@"-"]];
        [ids sortUsingSelector:@selector(compare:)];
        NSDictionary *usual = @{@"en": @"en-US", @"fr": @"fr-FR", @"ar": @"ar-SA", @"es": @"es-ES", @"pt": @"pt-BR", @"de": @"de-DE", @"zh": @"zh-CN"};
        NSMutableOrderedSet<NSString *> *found = [NSMutableOrderedSet new];
        for (NSString *want in NSLocale.preferredLanguages) {
            NSString *code = [want componentsSeparatedByString:@"-"][0];
            NSString *pick = [ids containsObject:want] ? want : usual[code];
            if (!pick) {
                for (NSString *i in ids) if ([i hasPrefix:[code stringByAppendingString:@"-"]]) { pick = i; break; }
            }
            if (pick) [found addObject:pick];
        }
        if (found.count == 0) [found addObject:@"en-US"];
        return copy_text([found.array componentsJoinedByString:@"\n"], out, n);
    }
}
