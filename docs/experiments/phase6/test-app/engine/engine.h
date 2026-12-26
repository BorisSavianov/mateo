#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct { int kind, score, depth, kind2, score2, count; uint64_t nodes; char best[8]; char pv[256]; } SFResult;
void *sfb_net(const char *path);                       // one shared copy of the network; NULL if refused
void sfb_net_free(void *net);
void *sfb_searcher(void *net, int hash_mb, int lines, unsigned qos);   // one thread, its own table
void sfb_searcher_free(void *s);
void sfb_clear(void *s);
int sfb_run(void *s, const char *fen, uint64_t nodes, SFResult *out);   // waits until done
void sfb_stop(void *s);
int sfb_energy(uint64_t *out, int n);                  // cpu ns, P-core ns, energy nJ, P-core energy nJ, instructions, footprint, neural footprint, peak footprint, start time
double sfb_hash(const char *path, char *hex);          // SHA-256 of a file, seconds
#ifdef __cplusplus
}
#endif
