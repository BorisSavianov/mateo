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
#include <algorithm>
#include <atomic>
#include <cstring>
#include <deque>
#include <map>
#include <mutex>
#include <sstream>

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
    uint32_t qos = 0;
    // Set by a stop that may come before the search has begun, when Stockfish would forget it.
    std::atomic<bool> cancelled{false};
    // The last report's moves, best first, and each move's last exact line. A search that ends partway through
    // a depth reports some lines with only a bound, and those keep their last exact figures.
    std::vector<std::string> order;
    std::map<std::string, MSFLine> exact;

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
            const std::string pv(info.pv), first = pv.substr(0, pv.find(' '));
            if (info.multiPV == 1) order.clear();
            order.push_back(first);
            result->nodes = info.nodes;
            if (!info.bound.empty() && exact.count(first)) return;
            MSFLine line{};
            if (info.score.is<Score::Mate>()) {
                line.mate = true;
                line.score = info.score.get<Score::Mate>().plies;
            } else if (info.score.is<Score::InternalUnits>()) {
                line.score = info.score.get<Score::InternalUnits>().value;
            }
            // Whole moves only.
            size_t length = std::min(pv.size(), sizeof line.moves - 1);
            if (length < pv.size() && pv[length] != ' ') length = pv.rfind(' ', length);
            std::memcpy(line.moves, pv.data(), length);
            exact[first] = line;
            if (info.multiPV == 1) result->depth = info.depth;
        };
        updates.onBestmove = [this](std::string_view best, std::string_view) {
            strlcpy(result->best, std::string(best).c_str(), sizeof result->best);
        };

        threads.set(shared.context.get_numa_config(), {options, threads, table, histories, shared.network}, updates);
        table.resize(hash, threads);
        threads.ensure_network_replicated();
    }

    void set(uint32_t wanted) {
        if (wanted == qos) return;
        qos = wanted;
        threads.run_on_thread(0, [wanted] { pthread_set_qos_class_self_np(static_cast<qos_class_t>(wanted), 0); });
        threads.wait_on_thread(0);
    }

    bool search(const char *fen, uint64_t nodes, int lines, MSFResult *out) {
        table.clear(threads); // the same position gives the same answer, whatever was searched before
        threads.clear();
        states = StateListPtr(new std::deque<StateInfo>(1));
        if (position.set(fen, false, &states->back())) return false;
        std::istringstream multiPV("name MultiPV value " + std::to_string(std::clamp(lines, 1, MSF_LINES)));
        options.setoption(multiPV);
        std::memset(out, 0, sizeof *out);
        result = out;
        order.clear();
        exact.clear();
        Search::LimitsType limits;
        limits.startTime = now();
        limits.nodes = nodes;
        threads.start_thinking(options, position, states, limits);
        if (cancelled) threads.stop = true;
        threads.main_thread()->wait_for_search_finished();
        for (const auto &move : order)
            if (out->count < MSF_LINES && exact.count(move)) out->lines[out->count++] = exact[move];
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
    searcher->set(qos);
    return searcher;
}

void msf_searcher_free(void *searcher) { delete static_cast<Searcher *>(searcher); }

bool msf_searcher_search(void *searcher, const char *fen, uint64_t nodes, int32_t lines, uint32_t qos, MSFResult *result) {
    static_cast<Searcher *>(searcher)->set(qos);
    return static_cast<Searcher *>(searcher)->search(fen, nodes, lines, result);
}

void msf_searcher_ready(void *searcher) { static_cast<Searcher *>(searcher)->cancelled = false; }

void msf_searcher_stop(void *searcher) {
    auto *self = static_cast<Searcher *>(searcher);
    self->cancelled = true;
    self->threads.stop = true;
}

void msf_set_giveback(bool on) { mateo_giveback = on; }
