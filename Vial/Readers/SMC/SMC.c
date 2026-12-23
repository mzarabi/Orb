#include "SMC.h"
#include <IOKit/IOKitLib.h>
#include <string.h>

typedef struct { char major, minor, build, reserved; uint16_t release; } SMCVersion;
typedef struct { uint16_t version, length; uint32_t cpuLimit, gpuLimit, memLimit; } SMCPLimit;
typedef struct { uint32_t dataSize; uint32_t dataType; char dataAttributes; } SMCInfo;
typedef struct {
    uint32_t key;
    SMCVersion version;
    SMCPLimit pLimit;
    SMCInfo info;
    char result, status, command;
    uint32_t data32;
    uint8_t bytes[32];
} SMCParam;

enum { kSMCUserClient = 2, kSMCReadKey = 5, kSMCKeyAtIndex = 8, kSMCKeyInfo = 9 };

static io_connect_t connection = 0;

static bool call(SMCParam *input, SMCParam *output) {
    size_t size = sizeof(SMCParam);
    kern_return_t result = IOConnectCallStructMethod(connection, kSMCUserClient, input, sizeof(SMCParam), output, &size);
    return result == KERN_SUCCESS && output->result == 0;
}

bool smc_open(void) {
    if (connection) return true;
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!service) return false;
    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);
    return result == KERN_SUCCESS;
}

void smc_close(void) {
    if (connection) IOServiceClose(connection);
    connection = 0;
}

bool smc_key_info(uint32_t key, SMCKeyInfo *info) {
    SMCParam input = {0}, output = {0};
    input.key = key;
    input.command = kSMCKeyInfo;
    if (!call(&input, &output)) return false;
    info->key = key;
    info->size = output.info.dataSize;
    info->type = output.info.dataType;
    return true;
}

bool smc_read(SMCKeyInfo info, uint8_t bytes[32]) {
    SMCParam input = {0}, output = {0};
    input.key = info.key;
    input.info.dataSize = info.size;
    input.command = kSMCReadKey;
    if (!call(&input, &output)) return false;
    memcpy(bytes, output.bytes, 32);
    return true;
}

uint32_t smc_key_count(void) {
    SMCKeyInfo info;
    uint8_t bytes[32];
    if (!smc_key_info('#KEY', &info) || !smc_read(info, bytes)) return 0;
    return (uint32_t)bytes[0] << 24 | (uint32_t)bytes[1] << 16 | (uint32_t)bytes[2] << 8 | bytes[3];
}

uint32_t smc_key_at(uint32_t index) {
    SMCParam input = {0}, output = {0};
    input.command = kSMCKeyAtIndex;
    input.data32 = index;
    return call(&input, &output) ? output.key : 0;
}
