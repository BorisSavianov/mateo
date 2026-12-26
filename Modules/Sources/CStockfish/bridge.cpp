// Mateo's thin layer around Stockfish 19: one shared network, single-threaded searchers. GPL v3 or later.
#include "CStockfish.h"
#include "giveback.h"
#undef posix_memalign
#undef free

#include "attacks.h"
#include "engine.h"
#include "position.h"
#include "score.h"
#include "search.h"
#include "thread.h"
#include "tt.h"
#include "ucioption.h"
#include "nnue/network.h"
#include <pthread.h>
#include <cstring>
#include <deque>
#include <mutex>

using namespace Stockfish;
namespace NN = Eval::NNUE;

namespace {

struct Network {
    NumaReplicationContext context{NumaConfig{}};
    NN::EvalFile file{std::nullopt, ""};
    LazyNumaReplicatedSystemWide<NN::Network> network;

    explicit Network(const char *path) : network(context, load(path, file)) {}

    static std::unique_ptr<NN::Network> load(const char *path, NN::EvalFile &file) {
        auto network = std::make_unique<NN::Network>();
        network->load({}, path, file);
        return network;
    }
};

struct Searcher {
    Network &shared;
    Position position;
    StateListPtr states{new std::deque<StateInfo>(1)};
    OptionsMap options;
    ThreadPool threads;
    TranspositionTable table;
    std::map<NumaIndex, SharedHistories> histories;
    Search::SearchManager::UpdateContext updates;
    MSFResult *result = nullptr;

    Searcher(Network &network, int hash) : shared(network) {
        options.add("NumaPolicy", Option("none"));
        options.add("Threads", Option(1, 1, 1024));
        options.add("Hash", Option(hash, 1, 4096));
        options.add("Ponder", Option(false));
        options.add("MultiPV", Option(1, 1, MAX_MOVES));
        options.add("Skill Level", Option(20, 0, 20));
        options.add("Move Overhead", Option(10, 0, 5000));
        options.add("nodestime", Option(0, 0, 10000));
        options.add("UCI_Chess960", Option(false));
        options.add("UCI_LimitStrength", Option(false));
        options.add("UCI_Elo", Option(1320, 1320, 3190));
        options.add("UCI_ShowWDL", Option(false));
        options.add("SyzygyPath", Option(""));
        options.add("SyzygyProbeDepth", Option(1, 1, 100));
        options.add("Syzygy50MoveRule", Option(true));
        options.add("SyzygyProbeLimit", Option(7, 0, 7));

        updates.onUpdateNoMoves = [](const auto &) {};
        updates.onIter = [](const auto &) {};
        updates.onStart = [] {};
        updates.onUpdateFull = [this](const Search::InfoFull &info) {
            if (!info.bound.empty()) return;
            if (info.score.is<Score::Mate>()) {
                result->mate = true;
                result->score = info.score.get<Score::Mate>().plies;
            } else if (info.score.is<Score::InternalUnits>()) {
                result->mate = false;
                result->score = info.score.get<Score::InternalUnits>().value;
            }
            result->depth = info.depth;
            result->nodes = info.nodes;
        };
        updates.onBestmove = [this](std::string_view best, std::string_view) {
            strlcpy(result->best, std::string(best).c_str(), sizeof result->best);
        };

        threads.set(shared.context.get_numa_config(), {options, threads, table, histories, shared.network}, updates);
        table.resize(hash, threads);
        threads.ensure_network_replicated();
    }

    bool search(const char *fen, uint64_t nodes, MSFResult *out) {
        table.clear(threads); // the same position gives the same answer, whatever was searched before
        threads.clear();
        states = StateListPtr(new std::deque<StateInfo>(1));
        if (position.set(fen, false, &states->back())) return false;
        std::memset(out, 0, sizeof *out);
        result = out;
        Search::LimitsType limits;
        limits.startTime = now();
        limits.nodes = nodes;
        threads.start_thinking(options, position, states, limits);
        threads.main_thread()->wait_for_search_finished();
        return true;
    }
};

std::once_flag tables;

}

void *msf_network_load(const char *path) {
    std::call_once(tables, [] { Attacks::init(); Position::init(); });
    auto *network = new Network(path);
    if (!network->file.current) {
        delete network;
        return nullptr;
    }
    return network;
}

void msf_network_free(void *network) { delete static_cast<Network *>(network); }

void *msf_searcher_new(void *network, int32_t hash_mb, uint32_t qos) {
    auto *searcher = new Searcher(*static_cast<Network *>(network), hash_mb);
    searcher->threads.run_on_thread(0, [qos] { pthread_set_qos_class_self_np(static_cast<qos_class_t>(qos), 0); });
    searcher->threads.wait_on_thread(0);
    return searcher;
}

void msf_searcher_free(void *searcher) { delete static_cast<Searcher *>(searcher); }

bool msf_searcher_search(void *searcher, const char *fen, uint64_t nodes, MSFResult *result) {
    return static_cast<Searcher *>(searcher)->search(fen, nodes, result);
}

void msf_searcher_stop(void *searcher) { static_cast<Searcher *>(searcher)->threads.stop = true; }

void msf_set_giveback(bool on) { mateo_giveback = on; }
