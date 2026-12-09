// GameConfig.h
//
// All build-dependent values for the "laser" (Brawl Stars) executable live here.
// Each entry records:
//   - the build it was taken from (UUID + __TEXT size, both read at startup)
//   - whether the value is an RVA (offset from the Mach-O base) or something else
//   - whether it is confirmed, derived, or still unknown
//
// NOTHING in this file is invented. Everything marked UNKNOWN must be found
// before the matching feature can work, and the code gates that feature off
// until it is set.

#pragma once
#include <cstdint>
#include <optional>
#include <string>

// Identity of the "laser" main executable this config was built for.
// Taken directly from the Mach-O LC_UUID of the file you supplied
// (laser, 20021216 bytes, 2026-12-09 upload). If the UUID of the running
// process does not match this, every offset below is assumed invalid and
// all hook-dependent features stay disabled.
struct LaserBuildIdentity {
    static constexpr const char *kKnownUUID = "60961a62-be7e-427a-8a4c-eeb2a4c482f4";
    static constexpr uint64_t kKnownTextVMSize = 0x10bc000; // __TEXT vmsize, from LC_SEGMENT_64
    static constexpr uint64_t kKnownFileSize   = 20021216;  // bytes, from the uploaded file
};

// An RVA (offset relative to the executable's load base) that is either
// confirmed from analysis, or explicitly unset. Never store 0 to mean
// "unknown" -- 0 is a legitimate RVA for some fields, so we use std::optional.
using RVA = std::optional<uint64_t>;

struct LaserOffsets {
    // ---- CONFIRMED (found by string xref in the uploaded "laser" binary) ----
    // These are *data table field-name* string locations used by the game's
    // CSV/table loader (e.g. AutoAimHalfwayToTarget, AimGuideType). They tell
    // us which part of the binary is responsible for aim/targeting config,
    // not where to read live player/target state from. Treat them as
    // navigation aids for further static analysis, not as hookable addresses.
    static constexpr uint64_t kStr_AutoAimHalfwayToTarget = 0xfd62a4;
    static constexpr uint64_t kStr_AimGuideType            = 0xfc65a8;
    static constexpr uint64_t kStr_AutoAttackMode          = 0xfcb56a;
    static constexpr uint64_t kStr_AimableArea             = 0xfd5eb2;
    static constexpr uint64_t kStr_AimAtTeammates          = 0xfd62fe;
    static constexpr uint64_t kStr_AllowBotTargeting       = 0xfd2799;
    static constexpr uint64_t kStr_AllowAimOutsideMap      = 0xfd69b1;

    // First code reference (adrp+add pair) to each string above. These sit
    // inside what looks like a single table-column registration routine
    // (all xrefs cluster in 0xa9a450-0xb05920), so they are a starting point
    // for tracing outward to the actual field-reader functions, not final.
    static constexpr uint64_t kXref_AutoAimHalfwayToTarget = 0xb02998;
    static constexpr uint64_t kXref_AimGuideType            = 0xa9a450;
    static constexpr uint64_t kXref_AutoAttackMode          = 0xab6c1c;
    static constexpr uint64_t kXref_AimableArea             = 0xb01330;
    static constexpr uint64_t kXref_AimAtTeammates          = 0xb02ae0;
    static constexpr uint64_t kXref_AllowBotTargeting       = 0xae8604;
    static constexpr uint64_t kXref_AllowAimOutsideMap      = 0xb05920;

    // ---- UNKNOWN: required before the matching feature can run ----
    // Local player / own entity pointer chain.
    RVA localPlayerPtrChainBase; // UNKNOWN
    // Entity list (all players/bots currently in the match).
    RVA entityListBase;          // UNKNOWN
    RVA entityListCount;         // UNKNOWN
    RVA entityListStride;        // UNKNOWN
    // Per-entity field offsets, relative to one entity's base pointer
    // (not relative to the module -- these are struct offsets, not RVAs).
    std::optional<uint32_t> entity_PositionOffset;   // UNKNOWN
    std::optional<uint32_t> entity_HealthOffset;     // UNKNOWN
    std::optional<uint32_t> entity_TeamOffset;        // UNKNOWN
    std::optional<uint32_t> entity_IsDeadOffset;      // UNKNOWN
    // Camera / view-projection, for world-to-screen.
    RVA cameraStateBase;          // UNKNOWN
    // Local input: joystick vector and attack-trigger function.
    RVA joystickInputBase;        // UNKNOWN
    RVA fnTriggerAttack;           // UNKNOWN (function RVA, not data)
    RVA fnTriggerDodge;            // UNKNOWN (function RVA, not data; may not
                                    //  exist as a single call -- "dodge" could
                                    //  be a synthesized double-tap-move input)
};

// Returns true only if the running image's UUID and __TEXT vmsize match the
// build this config was written for. Call this before trusting any RVA above.
bool LaserBuildMatchesKnownIdentity();
