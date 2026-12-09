// main.mm
//
// Entry point for DuckIOSLoader.dylib.
//
// What this build does:
//   - Validates that the host process is the exact "laser" build the
//     offsets in GameConfig.h were taken from (UUID + __TEXT vmsize).
//   - Shows a UIKit overlay menu with ESP / Aimbot / Auto Dodge toggles.
//   - Logs everything to both the system log and a file in Documents, so
//     you can pull a log off the device even without Console.app.
//
// What this build deliberately does NOT do yet:
//   - No memory reads/writes into the game, no hooks, no world-to-screen.
//   - All of that depends on offsets marked UNKNOWN in GameConfig.h. Until
//     those are found, the switches above only flip local booleans; nothing
//     touches the game process.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include "MenuOverlay.h"
#include "GameConfig.h"
#include "ModuleUtils.h"

static void DuckLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);

    NSLog(@"[Duck] %@", msg);

    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *logPath = [paths.firstObject stringByAppendingPathComponent:@"duck_loader.log"];
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", NSDate.date, msg];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:logPath];
    if (!fh) {
        [[NSFileManager defaultManager] createFileAtPath:logPath contents:nil attributes:nil];
        fh = [NSFileHandle fileHandleForWritingAtPath:logPath];
    }
    if (fh) {
        [fh seekToEndOfFile];
        [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
    }
}

static void DuckInit() {
    DuckLog(@"DuckIOSLoader starting up");

    ModuleInfo mod = FindMainExecutableModule();
    if (!mod.valid) {
        DuckLog(@"ERROR: could not locate/parse main executable image. "
                 "Menu will still load, but nothing else will run.");
    } else {
        DuckLog(@"main image base=0x%llx uuid=%s textVMSize=0x%llx",
                (unsigned long long)mod.base, mod.uuid.c_str(),
                (unsigned long long)mod.textVMSize);
    }

    bool matched = LaserBuildMatchesKnownIdentity();
    GetCheatState().buildIdentityMatched.store(matched);
    DuckLog(@"build identity match: %s (expected uuid=%s size=%llu)",
            matched ? "YES" : "NO",
            LaserBuildIdentity::kKnownUUID,
            (unsigned long long)LaserBuildIdentity::kKnownFileSize);

    if (!matched) {
        DuckLog(@"Known string xrefs for aim-related table fields exist for the "
                 "build this was analyzed on, but no live-state offsets "
                 "(entity list, camera, input) have been found yet, so "
                 "aimbot/auto-dodge/ESP stay inert even on a matching build. "
                 "This log line always prints -- it's not a per-build check.");
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        ShowMenuOverlay();
        DuckLog(@"overlay shown");
    });
}

__attribute__((constructor))
static void DuckEntryPoint() {
    // Give UIApplication a moment to finish constructing its window scene
    // before we try to attach to it; a fixed delay is crude, but it is
    // honest about what it is: a wait for a condition we have not wired an
    // actual notification for yet.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                    dispatch_get_main_queue(), ^{
        DuckInit();
    });
}
