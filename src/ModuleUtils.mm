// ModuleUtils.mm
#include "ModuleUtils.h"
#include "GameConfig.h"

#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/dyld_images.h>
#include <cstdio>
#include <cstring>

namespace {

std::string FormatUUID(const uint8_t uuid[16]) {
    char buf[37];
    snprintf(buf, sizeof(buf),
             "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
             uuid[0], uuid[1], uuid[2], uuid[3], uuid[4], uuid[5], uuid[6], uuid[7],
             uuid[8], uuid[9], uuid[10], uuid[11], uuid[12], uuid[13], uuid[14], uuid[15]);
    return std::string(buf);
}

// Walks the load commands of a loaded image's header looking for the
// __TEXT segment's vmsize and the LC_UUID. image is the *header pointer*
// dyld gives us for an already-mapped image, so this only reads memory
// that is known to be valid and backed by the loader.
bool ParseHeader(const struct mach_header_64 *mh, uint64_t &textVMSize, std::string &uuidOut) {
    if (mh->magic != MH_MAGIC_64) return false;
    const uint8_t *cur = reinterpret_cast<const uint8_t *>(mh) + sizeof(mach_header_64);
    bool gotText = false, gotUUID = false;
    for (uint32_t i = 0; i < mh->ncmds; ++i) {
        auto *lc = reinterpret_cast<const load_command *>(cur);
        if (lc->cmd == LC_SEGMENT_64) {
            auto *seg = reinterpret_cast<const segment_command_64 *>(lc);
            if (strncmp(seg->segname, "__TEXT", 16) == 0) {
                textVMSize = seg->vmsize;
                gotText = true;
            }
        } else if (lc->cmd == LC_UUID) {
            auto *u = reinterpret_cast<const uuid_command *>(lc);
            uuidOut = FormatUUID(u->uuid);
            gotUUID = true;
        }
        cur += lc->cmdsize;
    }
    return gotText && gotUUID;
}

} // namespace

ModuleInfo FindMainExecutableModule() {
    ModuleInfo info;
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; ++i) {
        const struct mach_header *mh32 = _dyld_get_image_header(i);
        if (!mh32 || mh32->magic != MH_MAGIC_64) continue;
        auto *mh = reinterpret_cast<const struct mach_header_64 *>(mh32);
        // The main executable is MH_EXECUTE; everything else loaded into the
        // process (frameworks, this dylib itself) is MH_DYLIB or similar.
        if (mh->filetype != MH_EXECUTE) continue;

        uint64_t textSize = 0;
        std::string uuid;
        if (!ParseHeader(mh, textSize, uuid)) continue;

        info.base = reinterpret_cast<uintptr_t>(mh);
        info.textVMSize = textSize;
        info.uuid = uuid;
        info.valid = true;
        return info;
    }
    return info; // valid == false
}

std::optional<uintptr_t> RvaToLiveAddress(const ModuleInfo &mod, uint64_t rva,
                                           uint64_t maxMappedSize) {
    if (!mod.valid) return std::nullopt;
    if (rva >= maxMappedSize) return std::nullopt; // outside what we expect to be mapped
    return mod.base + static_cast<uintptr_t>(rva);
}

bool LaserBuildMatchesKnownIdentity() {
    ModuleInfo mod = FindMainExecutableModule();
    if (!mod.valid) return false;
    // Compare UUID case-insensitively; dyld reports lowercase hex already.
    if (mod.uuid != LaserBuildIdentity::kKnownUUID) return false;
    if (mod.textVMSize != LaserBuildIdentity::kKnownTextVMSize) return false;
    return true;
}
