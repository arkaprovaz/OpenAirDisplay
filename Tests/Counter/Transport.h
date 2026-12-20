#pragma once
#include <stdint.h>

// Link only these two encoder callbacks in the isolated test binary.
// The host, session management and networking are not linked.
int OANeedsKey(uint64_t id);
void OAFrame(uint64_t id, void *buf, int size, double seconds);
