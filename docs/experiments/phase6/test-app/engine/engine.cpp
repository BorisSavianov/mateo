// Throwaway test layer: one copy of the network, several single-threaded searches side by side. Stockfish's own source is unchanged.
#include "engine.h"
#include "attacks.h"
#include "engine.h"
#include "position.h"
#include "score.h"
#include "search.h"
#include "thread.h"
#include "tt.h"
#include "ucioption.h"
#include "nnue/network.h"
#include <CommonCrypto/CommonDigest.h>
#include <chrono>
#include <cstring>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mutex>
#include <pthread.h>
#include <string>
#include <sys/resource.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
using namespace Stockfish; namespace NN = Eval::NNUE;
extern "C" int proc_pid_rusage(int, int, void *);
struct Net { NumaReplicationContext ctx{NumaConfig{}}; NN::EvalFile file{std::nullopt, ""}; LazyNumaReplicatedSystemWide<NN::Network> net;
  Net(const char *p) : net(ctx, load(p, file)) {} static std::unique_ptr<NN::Network> load(const char *p, NN::EvalFile &f) { auto n = std::make_unique<NN::Network>(); n->load({}, p, f); return n; } };
struct Searcher { Net &n; Position pos; StateListPtr st{new std::deque<StateInfo>(1)}; OptionsMap o; ThreadPool th; TranspositionTable tt; std::map<NumaIndex, SharedHistories> h; Search::SearchManager::UpdateContext u; SFResult *out = nullptr;
  Searcher(Net &net, int hash, int lines) : n(net) {
    o.add("NumaPolicy", Option("none")); o.add("Threads", Option(1, 1, 1024)); o.add("Hash", Option(hash, 1, 4096)); o.add("Ponder", Option(false)); o.add("MultiPV", Option(lines, 1, MAX_MOVES)); o.add("Skill Level", Option(20, 0, 20)); o.add("Move Overhead", Option(10, 0, 5000)); o.add("nodestime", Option(0, 0, 10000)); o.add("UCI_Chess960", Option(false)); o.add("UCI_LimitStrength", Option(false)); o.add("UCI_Elo", Option(1320, 1320, 3190)); o.add("UCI_ShowWDL", Option(false)); o.add("SyzygyPath", Option("")); o.add("SyzygyProbeDepth", Option(1, 1, 100)); o.add("Syzygy50MoveRule", Option(true)); o.add("SyzygyProbeLimit", Option(7, 0, 7));
    u.onUpdateNoMoves = [](const auto &) {}; u.onIter = [](const auto &) {}; u.onStart = [] {};
    u.onUpdateFull = [this](const Search::InfoFull &i) { if (!std::string(i.bound).empty() || i.multiPV > 2) return; int k = 0, s = 0;
      if (i.score.is<Score::Mate>()) { k = 1; s = i.score.get<Score::Mate>().plies; } else if (i.score.is<Score::InternalUnits>()) s = i.score.get<Score::InternalUnits>().value;
      if (i.multiPV == 1) { out->kind = k; out->score = s; out->depth = i.depth; std::string p(i.pv); strlcpy(out->pv, p.c_str(), sizeof out->pv); } else { out->kind2 = k; out->score2 = s; } out->nodes = i.nodes; out->count++; };
    u.onBestmove = [this](std::string_view b, std::string_view) { strlcpy(out->best, std::string(b).c_str(), sizeof out->best); };
    th.set(n.ctx.get_numa_config(), {o, th, tt, h, n.net}, u); tt.resize(hash, th); th.ensure_network_replicated(); }
  void clear() { tt.clear(th); th.clear(); }
  bool run(const std::string &fen, uint64_t nodes, SFResult *r) { clear(); st = StateListPtr(new std::deque<StateInfo>(1)); if (pos.set(fen, false, &st->back())) return false; memset(r, 0, sizeof *r); out = r; Search::LimitsType l; l.startTime = now(); l.nodes = nodes; if (!nodes) l.infinite = 1; th.start_thinking(o, pos, st, l); th.main_thread()->wait_for_search_finished(); return true; } };
static std::once_flag once;
void *sfb_net(const char *p) { std::call_once(once, [] { Attacks::init(); Position::init(); }); auto *n = new Net(p); if (!n->file.current) { delete n; return nullptr; } return n; }
void sfb_net_free(void *n) { delete (Net *)n; }
void *sfb_searcher(void *n, int hash, int lines, unsigned qos) { auto *s = new Searcher(*(Net *)n, hash, lines); if (qos) { s->th.run_on_thread(0, [qos] { pthread_set_qos_class_self_np((qos_class_t)qos, 0); }); s->th.wait_on_thread(0); } return s; }
void sfb_searcher_free(void *s) { delete (Searcher *)s; }
void sfb_clear(void *s) { ((Searcher *)s)->clear(); }
int sfb_run(void *s, const char *fen, uint64_t nodes, SFResult *r) { return ((Searcher *)s)->run(fen, nodes, r); }
void sfb_stop(void *s) { ((Searcher *)s)->th.stop = true; }
int sfb_energy(uint64_t *o, int n) { struct rusage_info_v6 r; memset(&r, 0, sizeof r); if (proc_pid_rusage(getpid(), RUSAGE_INFO_V6, &r)) return 0; mach_timebase_info_data_t t; mach_timebase_info(&t); auto ns = [&](uint64_t x) { return (uint64_t)((__uint128_t)x * t.numer / t.denom); };
  uint64_t v[9] = {ns(r.ri_user_time + r.ri_system_time), ns(r.ri_user_ptime + r.ri_system_ptime), r.ri_energy_nj, r.ri_penergy_nj, r.ri_instructions, r.ri_phys_footprint, r.ri_neural_footprint, r.ri_lifetime_max_phys_footprint, ns(r.ri_proc_start_abstime)}; for (int i = 0; i < n && i < 9; i++) o[i] = v[i]; return 1; }
double sfb_hash(const char *p, char *hex) { auto t = std::chrono::steady_clock::now(); int f = open(p, O_RDONLY); struct stat s; fstat(f, &s); void *m = mmap(nullptr, s.st_size, PROT_READ, MAP_PRIVATE, f, 0); unsigned char d[32]; CC_SHA256(m, (CC_LONG)s.st_size, d); munmap(m, s.st_size); close(f); for (int i = 0; i < 32; i++) snprintf(hex + 2 * i, 3, "%02x", d[i]); return std::chrono::duration<double>(std::chrono::steady_clock::now() - t).count(); }
