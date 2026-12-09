// ModuleUtils.h
#pragma once
#include <cstdint>
#include <string>
#include <optional>

struct ModuleInfo {
    uintptr_t base = 0;         // slid base address (ASLR), i.e. the real VA
    uint64_t textVMSize = 0;    // __TEXT segment vmsize
    std::string uuid;           // "xxxxxxxx-xxxx-..." formatted LC_UUID
    bool valid = false;
};

// Locates the main executable ("laser") in the current process image list,
// reads its LC_UUID and __TEXT vmsize directly from the in-memory Mach-O
// header (not from a config file), and returns them. This never guesses:
// if the main image cannot be found or parsed, ModuleInfo::valid is false
// and every caller must treat that as "do nothing."
ModuleInfo FindMainExecutableModule();

// Converts a module-relative RVA to a live virtual address, given a
// ModuleInfo already obtained from FindMainExecutableModule(). Returns
// std::nullopt if addr is outside the module's mapped __TEXT+__DATA range,
// which is a cheap but real sanity check against a wrong or stale offset.
std::optional<uintptr_t> RvaToLiveAddress(const ModuleInfo &mod, uint64_t rva,
                                           uint64_t maxMappedSize);
