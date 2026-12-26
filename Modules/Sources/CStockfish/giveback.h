// Stockfish's memory.cpp is compiled with this in front of it, so that its source stays unchanged:
// large blocks come straight from the system and go straight back, instead of staying with the app.
#pragma once
#include <algorithm>
#include <array>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <vector>
#include <optional>
#include <functional>
#include <cassert>
#include <iostream>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <type_traits>
#include <utility>
#include <errno.h>
#include <stdlib.h>
#include <sys/mman.h>

extern std::atomic<bool> mateo_giveback;
int mateo_memalign(void **result, size_t alignment, size_t size);
void mateo_free(void *block);

#define posix_memalign mateo_memalign
#define free mateo_free
