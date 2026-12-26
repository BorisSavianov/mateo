#include "giveback.h"

#undef posix_memalign
#undef free

namespace {
std::mutex lock;
std::map<void *, size_t> mapped;
constexpr size_t large = 1 << 20;
constexpr size_t page = 16384;
}

std::atomic<bool> mateo_giveback{true};

int mateo_memalign(void **result, size_t alignment, size_t size) {
    if (!mateo_giveback || size < large || alignment > page) return posix_memalign(result, alignment, size);
    size_t length = (size + page - 1) & ~(page - 1);
    void *block = mmap(nullptr, length, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (block == MAP_FAILED) return ENOMEM;
    std::lock_guard<std::mutex> hold(lock);
    mapped[block] = length;
    *result = block;
    return 0;
}

void mateo_free(void *block) {
    {
        std::lock_guard<std::mutex> hold(lock);
        auto found = mapped.find(block);
        if (found != mapped.end()) {
            munmap(block, found->second);
            mapped.erase(found);
            return;
        }
    }
    std::free(block);
}
