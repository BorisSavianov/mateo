// The review: one pinned screen where scrolling, the graph or the buttons move between five key moments.
import { createBoard, still } from "./board.js";
import { chance, marks, moves, notation, score } from "./game.js";

/** For each moment: where to look from, and the arrow the app would draw. */
const views = [
  { camera: { tilt: 44, spin: -14, focus: "f6" }, arrow: ["g8", "f6"] },
  { camera: { tilt: 34, spin: 9, zoom: 1.12, focus: "b5" }, arrow: ["c4", "b5"] },
  { camera: { tilt: 50, spin: -22, zoom: 1.1, focus: "d7" }, arrow: ["d1", "d7"] },
  { camera: { tilt: 54, spin: 19, zoom: 1.1, focus: "b8" }, arrow: ["b3", "b8"] },
  { camera: { tilt: 26, spin: 0, focus: "d8" }, arrow: ["d1", "d8"] },
];

const kinds = { "!!": "brilliant", "!": "strong", "?!": "inaccuracy", "?": "mistake", "#": "mate" };

export function startReview() {
  const review = document.querySelector(".review");
  if (!review) return;
  const moments = [...review.querySelectorAll(".moment")];
  const plies = moments.map((moment) => Number(moment.dataset.ply));
  const scene = review.querySelector(".board-scene");
  const slam = review.querySelector(".slam");
  const graph = review.querySelector(".graph");
  const scoreBox = graph.querySelector(".score");
  const cursor = graph.querySelector(".cursor");
  const [previous, next] = review.querySelectorAll(".steps button");
  const narrow = matchMedia("(max-width: 54rem)");
  const board = createBoard(scene);

  let current = -1;
  let shown = plies[0];
  let timer = 0;

  drawGraph(graph);

  function arrive(index) {
    board.arrow(...views[index].arrow);
    board.mark(moves[shown - 1].to, marks[shown]);
    scoreBox.textContent = score(shown);
    cursor.style.left = `${(shown / moves.length) * 100}%`;
  }

  /** Plays the moves in between one at a time, or jumps if motion is unwanted. */
  function travel(index) {
    clearTimeout(timer);
    const target = plies[index];
    if (shown === target || still()) {
      shown = target;
      board.show(shown);
      return arrive(index);
    }
    shown += Math.sign(target - shown);
    board.show(shown, { animate: shown === target });
    scoreBox.textContent = score(shown);
    cursor.style.left = `${(shown / moves.length) * 100}%`;
    timer = setTimeout(() => (shown === target ? arrive(index) : travel(index)), shown === target ? 430 : 70);
  }

  function aim() {
    const { camera } = views[current];
    // A phone has less room around the board, so it looks closer to straight on.
    board.camera(narrow.matches ? { ...camera, tilt: camera.tilt * 0.7, spin: camera.spin * 0.55, zoom: 1, pull: 0 } : camera);
  }

  function go(index) {
    if (index === current) return;
    current = index;
    moments.forEach((moment, i) => moment.classList.toggle("on", i === index));
    for (const pin of graph.querySelectorAll("button")) {
      pin.toggleAttribute("aria-current", Number(pin.dataset.moment) === index);
    }
    previous.classList.toggle("unused", index === 0);
    next.textContent = index === moments.length - 1 ? "Get Mateo" : "Next moment";
    const sign = marks[plies[index]];
    slam.textContent = sign;
    slam.classList.remove("land");
    slam.getBoundingClientRect();
    slam.classList.add("land");
    board.arrow(null);
    board.mark(null);
    aim();
    travel(index);
  }

  /** How far the pinned screen can be scrolled; nothing where it is not pinned. */
  const span = () => review.offsetHeight - innerHeight;
  const pinned = () => getComputedStyle(review.querySelector(".stage")).position === "sticky";

  function follow() {
    if (!pinned()) return;
    const progress = Math.min(Math.max(-review.getBoundingClientRect().top / span(), 0), 0.999);
    go(Math.floor(progress * moments.length));
  }

  function jump(index) {
    if (index >= moments.length) return document.querySelector("#get").scrollIntoView();
    if (index < 0) return;
    if (pinned()) {
      const top = review.getBoundingClientRect().top + scrollY + (span() * (index + 0.5)) / moments.length;
      scrollTo({ top, behavior: "instant" });
    }
    go(index);
  }

  previous.addEventListener("click", () => jump(current - 1));
  next.addEventListener("click", () => jump(current + 1));
  graph.addEventListener("click", (event) => {
    const pin = event.target.closest("button");
    if (pin) jump(Number(pin.dataset.moment));
  });
  review.addEventListener("keydown", (event) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (!step || current + step >= moments.length) return;
    event.preventDefault();
    jump(current + step);
  });

  let queued = false;
  const onScroll = () => {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => {
      queued = false;
      follow();
    });
  };
  addEventListener("scroll", onScroll, { passive: true });
  addEventListener("resize", onScroll);
  narrow.addEventListener("change", aim);

  board.show(shown);
  go(0);
  follow();
}

/** White's chances through the game, with each mark as a stamp; the chapters' stamps can be pressed. */
function drawGraph(graph) {
  const plies = [...document.querySelectorAll(".moment")].map((moment) => Number(moment.dataset.ply));
  const points = Array.from({ length: moves.length + 1 }, (_, ply) => `${ply * 10},${(100 - chance(ply)).toFixed(1)}`);
  const line = `M${points.join("L")}`;
  graph.querySelector(".area").setAttribute("d", `${line}L330,100L0,100Z`);
  graph.querySelector(".line").setAttribute("d", line);

  const pins = graph.querySelector(".pins");
  for (const [ply, sign] of Object.entries(marks)) {
    const moment = plies.indexOf(Number(ply));
    const pin = document.createElement(moment < 0 ? "span" : "button");
    pin.className = `pin ${kinds[sign]}`;
    pin.textContent = sign;
    pin.style.left = `${(ply / moves.length) * 100}%`;
    pin.style.top = `${100 - chance(Number(ply))}%`;
    if (moment < 0) {
      pin.setAttribute("aria-hidden", "true");
    } else {
      pin.type = "button";
      pin.dataset.moment = moment;
      pin.setAttribute("aria-label", notation(Number(ply)));
    }
    pins.append(pin);
  }
}
