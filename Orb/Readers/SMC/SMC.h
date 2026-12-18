// A minimal, read-only client for the System Management Controller (AppleSMC), used for
// temperatures. The SMC's user client isn't documented; this follows the layout used by
// exelban/stats and VirtualSMC. Reading needs no privileges.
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
