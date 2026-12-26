// Mateo's thin layer around Stockfish 19. GPL v3 or later.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    bool mate;        // score is then the number of half-moves to mate, negative if being mated
    int32_t score;    // centipawns for the side to move
    int32_t depth;
    uint64_t nodes;
    char best[8];     // the move as two squares, with a promotion letter
} MSFResult;

// One copy of the network, shared by every searcher. NULL if the file isn't a network Stockfish can read.
void *msf_network_load(const char *path);
void msf_network_free(void *network);

// One thread with its own table. `qos` is a Darwin quality-of-service class for that thread.
void *msf_searcher_new(void *network, int32_t hash_mb, uint32_t qos);
void msf_searcher_free(void *searcher);

// Searches and waits. False, without searching, if Stockfish refuses the position.
bool msf_searcher_search(void *searcher, const char *fen, uint64_t nodes, MSFResult *result);
// Ends a running search early. Call from any thread.
void msf_searcher_stop(void *searcher);

// Whether large blocks go straight back to the system when freed. On unless a measurement turns it off.
void msf_set_giveback(bool on);

#ifdef __cplusplus
}
#endif
