#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

static UIViewController *tooncraft_top_view_controller(void) {
    UIWindow *keyWindow = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            for (UIWindow *win in windowScene.windows) {
                if (win.isKeyWindow) {
                    keyWindow = win;
                    break;
                }
            }
            if (!keyWindow) {
                keyWindow = windowScene.windows.firstObject;
            }
            if (keyWindow) {
                break;
            }
        }
    }
    UIViewController *vc = keyWindow.rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static NSString *tooncraft_stage_url(NSURL *url, BOOL isFolder) {
    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSString *result = nil;
    @try {
        if (isFolder) {
            result = url.path;
        } else {
            NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
            NSString *importsDir = [[docs stringByAppendingPathComponent:@"ToonCraft"] stringByAppendingPathComponent:@"Imports"];
            [[NSFileManager defaultManager] createDirectoryAtPath:importsDir withIntermediateDirectories:YES attributes:nil error:nil];
            NSString *fileName = url.lastPathComponent ?: @"imported_file";
            NSString *dest = [importsDir stringByAppendingPathComponent:fileName];
            NSFileManager *fm = [NSFileManager defaultManager];
            if ([fm fileExistsAtPath:dest]) {
                [fm removeItemAtPath:dest error:nil];
            }
            NSError *err = nil;
            if ([fm copyItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:&err]) {
                result = dest;
            } else {
                result = url.path;
            }
        }
    } @finally {
        if (scoped) {
            [url stopAccessingSecurityScopedResource];
        }
    }
    return result;
}

@interface ToonCraftPickerDelegate : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, assign) BOOL finished;
@property (nonatomic, assign) BOOL pickingFolder;
@property (nonatomic, strong) NSMutableArray<NSString *> *pickedPaths;
@end

@implementation ToonCraftPickerDelegate
- (instancetype)init {
    self = [super init];
    if (self) {
        _pickedPaths = [NSMutableArray array];
    }
    return self;
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    for (NSURL *url in urls) {
        NSString *path = tooncraft_stage_url(url, self.pickingFolder);
        if (path.length > 0) {
            [self.pickedPaths addObject:path];
        }
    }
    self.finished = YES;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    self.finished = YES;
}
@end

static NSArray<UTType *> *tooncraft_types_from_csv(const char *csv) {
    if (!csv || csv[0] == '\0') {
        return @[ UTTypeItem ];
    }
    NSString *str = [NSString stringWithUTF8String:csv];
    NSMutableArray<UTType *> *types = [NSMutableArray array];
    for (NSString *part in [str componentsSeparatedByString:@","]) {
        NSString *ext = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (ext.length == 0) continue;
        UTType *t = [UTType typeWithFilenameExtension:ext];
        if (t && ![types containsObject:t]) {
            [types addObject:t];
        }
    }
    // Always include UTTypeData as fallback for custom extensions like .tsproj / .tsbrush / .craft-plugin
    if (![types containsObject:UTTypeData]) {
        [types addObject:UTTypeData];
    }
    return types;
}

void tooncraft_ios_init_audio_session(void) {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setCategory:AVAudioSessionCategoryPlayAndRecord
             withOptions:(AVAudioSessionCategoryOptionDefaultToSpeaker | AVAudioSessionCategoryOptionMixWithOthers)
                   error:&err];
    [session setActive:YES error:&err];
}

char *tooncraft_ios_pick_files(const char *extensions_csv, bool allow_multiple) {
    __block char *result = NULL;
    void (^present)(void) = ^{
        UIViewController *vc = tooncraft_top_view_controller();
        if (!vc) return;
        NSArray<UTType *> *types = tooncraft_types_from_csv(extensions_csv);
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
        picker.allowsMultipleSelection = allow_multiple ? YES : NO;
        ToonCraftPickerDelegate *delegate = [[ToonCraftPickerDelegate alloc] init];
        delegate.pickingFolder = NO;
        picker.delegate = delegate;
        [vc presentViewController:picker animated:YES completion:nil];
        while (!delegate.finished) {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                     beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        }
        if (delegate.pickedPaths.count > 0) {
            NSString *joined = [delegate.pickedPaths componentsJoinedByString:@"\n"];
            const char *utf8 = joined.UTF8String;
            if (utf8) {
                result = strdup(utf8);
            }
        }
    };
    if ([NSThread isMainThread]) {
        present();
    } else {
        dispatch_sync(dispatch_get_main_queue(), present);
    }
    return result;
}

char *tooncraft_ios_pick_folder(void) {
    __block char *result = NULL;
    void (^present)(void) = ^{
        UIViewController *vc = tooncraft_top_view_controller();
        if (!vc) return;
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeFolder ]];
        picker.allowsMultipleSelection = NO;
        ToonCraftPickerDelegate *delegate = [[ToonCraftPickerDelegate alloc] init];
        delegate.pickingFolder = YES;
        picker.delegate = delegate;
        [vc presentViewController:picker animated:YES completion:nil];
        while (!delegate.finished) {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                     beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        }
        if (delegate.pickedPaths.count > 0) {
            const char *utf8 = delegate.pickedPaths.firstObject.UTF8String;
            if (utf8) {
                result = strdup(utf8);
            }
        }
    };
    if ([NSThread isMainThread]) {
        present();
    } else {
        dispatch_sync(dispatch_get_main_queue(), present);
    }
    return result;
}

bool tooncraft_ios_alert_yes_no(const char *title, const char *message) {
    __block bool answeredYes = false;
    void (^present)(void) = ^{
        UIViewController *vc = tooncraft_top_view_controller();
        if (!vc) return;
        NSString *t = title ? [NSString stringWithUTF8String:title] : @"ToonCraft";
        NSString *m = message ? [NSString stringWithUTF8String:message] : @"";
        UIAlertController *alert =
            [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
        __block BOOL done = NO;
        [alert addAction:[UIAlertAction actionWithTitle:@"No" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            answeredYes = false;
            done = YES;
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"Yes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            answeredYes = true;
            done = YES;
        }]];
        [vc presentViewController:alert animated:YES completion:nil];
        while (!done) {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                     beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        }
    };
    if ([NSThread isMainThread]) {
        present();
    } else {
        dispatch_sync(dispatch_get_main_queue(), present);
    }
    return answeredYes;
}

uint8_t *tooncraft_ios_clipboard_image(uint32_t *out_w, uint32_t *out_h, size_t *out_len) {
    __block uint8_t *buf = NULL;
    __block uint32_t w = 0;
    __block uint32_t h = 0;
    __block size_t len = 0;

    void (^readPasteboard)(void) = ^{
        UIImage *image = [UIPasteboard generalPasteboard].image;
        if (!image) return;
        CGImageRef cg = image.CGImage;
        if (!cg) return;
        size_t width = CGImageGetWidth(cg);
        size_t height = CGImageGetHeight(cg);
        if (width == 0 || height == 0 || width > 16384 || height > 16384) return;
        size_t bytesLen = width * height * 4;
        uint8_t *rgba = (uint8_t *)calloc(1, bytesLen);
        if (!rgba) return;
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(
            rgba,
            width,
            height,
            8,
            width * 4,
            cs,
            kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big
        );
        CGColorSpaceRelease(cs);
        if (!ctx) {
            free(rgba);
            return;
        }
        CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), cg);
        CGContextRelease(ctx);
        // Unpremultiply alpha to straight RGBA expected by tooncraft-core
        for (size_t i = 0; i < bytesLen; i += 4) {
            uint8_t a = rgba[i + 3];
            if (a > 0 && a < 255) {
                rgba[i]     = (uint8_t)(((uint32_t)rgba[i]     * 255u) / (uint32_t)a);
                rgba[i + 1] = (uint8_t)(((uint32_t)rgba[i + 1] * 255u) / (uint32_t)a);
                rgba[i + 2] = (uint8_t)(((uint32_t)rgba[i + 2] * 255u) / (uint32_t)a);
            }
        }
        buf = rgba;
        w = (uint32_t)width;
        h = (uint32_t)height;
        len = bytesLen;
    };

    if ([NSThread isMainThread]) {
        readPasteboard();
    } else {
        dispatch_sync(dispatch_get_main_queue(), readPasteboard);
    }
    if (out_w) *out_w = w;
    if (out_h) *out_h = h;
    if (out_len) *out_len = len;
    return buf;
}

void tooncraft_ios_free(uint8_t *ptr) {
    if (ptr) free(ptr);
}

void tooncraft_ios_free_str(char *ptr) {
    if (ptr) free(ptr);
}
