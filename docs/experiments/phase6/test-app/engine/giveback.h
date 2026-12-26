// Forced into Stockfish's memory.cpp by the build, so its source stays unchanged: large blocks come straight from the system and go straight back.
#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <type_traits>
#include <utility>
#include <sys/mman.h>
inline std::mutex gb_lock; inline std::map<void *, size_t> gb_size;
inline int gb_memalign(void **p, size_t align, size_t n) { if (n < (1u << 20) || align > 16384) return posix_memalign(p, align, n); size_t r = (n + 16383) & ~(size_t)16383; void *m = mmap(nullptr, r, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0); if (m == MAP_FAILED) return 12; std::lock_guard<std::mutex> l(gb_lock); gb_size[m] = r; *p = m; return 0; }
inline void gb_free(void *p) { { std::lock_guard<std::mutex> l(gb_lock); auto i = gb_size.find(p); if (i != gb_size.end()) { munmap(p, i->second); gb_size.erase(i); return; } } std::free(p); }
#define posix_memalign gb_memalign
#define free gb_free
