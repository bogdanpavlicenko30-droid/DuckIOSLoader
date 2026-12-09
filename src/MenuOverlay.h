// MenuOverlay.h
//
// Minimal UIKit overlay: a floating draggable button that expands into a
// panel with toggles. No Metal/GL hooking is required for the menu itself,
// which keeps this part independent of whatever renderer "laser" uses.
//
// Each toggle is wired to an std::atomic<bool> in CheatState so the (not yet
// written) hook code can read it without touching UIKit from a non-main
// thread.

#pragma once
#import <UIKit/UIKit.h>
#include <atomic>

struct CheatState {
    std::atomic<bool> espEnabled{false};
    std::atomic<bool> aimbotEnabled{false};
    std::atomic<bool> autoDodgeEnabled{false};

    // Set by the hook/init path once we know whether this build's offsets
    // are usable. The menu reads this to show the user real status instead
    // of silently pretending every feature works.
    std::atomic<bool> buildIdentityMatched{false};
};

CheatState &GetCheatState();

// Creates the overlay window and shows the floating toggle button.
// Must be called on the main thread (dispatch_async to main queue if unsure).
void ShowMenuOverlay();
