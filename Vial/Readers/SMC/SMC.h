// A minimal, read-only client for the System Management Controller (AppleSMC), used for
// temperatures. Reading needs no privileges.
//
// The SMC's user client isn't documented. The request format (call 2, an 80-byte parameter
// struct, the key-info, read and key-at-index commands) was worked out by devnull's `smc`
// tool (2006) and popularized by smcFanControl; this is written to that format, not copied
// from it. Which keys are CPU core sensors on Apple Silicon follows exelban/stats and
// Acidanthera's VirtualSMC key reference (docs/SMCSensorKeys.txt).
#pragma once
#include <stdint.h>
#include <stdbool.h>

typedef struct {
    uint32_t key;
    uint32_t size;
    uint32_t type;
} SMCKeyInfo;

/// Opens a connection. Returns false if the SMC isn't available.
bool smc_open(void);
void smc_close(void);
/// The number of keys the SMC exposes, or 0.
uint32_t smc_key_count(void);
/// The key at `index`, or 0.
uint32_t smc_key_at(uint32_t index);
bool smc_key_info(uint32_t key, SMCKeyInfo *info);
/// Reads up to 32 bytes of a key's value.
bool smc_read(SMCKeyInfo info, uint8_t bytes[32]);
