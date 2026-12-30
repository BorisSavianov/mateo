// Plays the game on the board as the chapters are read, or move by move on the ruler.
import { marks, moves, notation, positionAfter } from "./game.js";

const stage = document.querySelector(".stage");
const board = document.querySelector(".board");
const stamp = board.querySelector(".stamp");
const lastSquares = [...board.querySelectorAll(".last")];
const caption = document.querySelector(".caption");
const ruler = document.querySelector(".ruler");
const slider = ruler.querySelector("input");
const chapters = [...document.querySelectorAll(".chapter")];
const still = matchMedia("(prefers-reduced-motion: reduce)");
const narrow = matchMedia("(max-width: 54rem)");

// Each piece is known by the square it started on.
const pieces = [...board.querySelectorAll(".piece")].map((element) => ({ element, home: element.dataset.home }));
const mated = Object.entries(positionAfter(moves.length)).find(([, piece]) => piece === "bK")[0];

const at = (square) => [(square.charCodeAt(0) - 97) * 100, (8 - Number(square[1])) * 100];

/** Where each piece stands after `ply` half moves. A taken piece has no square. */
function squaresAfter(ply) {
  const on = new Map(pieces.map(({ home }) => [home, home]));
  for (const move of moves.slice(0, ply)) {
    for (const { from, to } of move.also ? [move, move.also] : [move]) {
      const mover = on.get(from);
      on.delete(from);
      on.set(to, mover);
    }
  }
  return new Map([...on].map(([square, home]) => [home, square]));
}

function draw(ply) {
  const squares = squaresAfter(ply);
  for (const { element, home } of pieces) {
    const square = squares.get(home);
    element.classList.toggle("taken", !square);
    if (!square) continue;
    const [x, y] = at(square);
    const fallen = ply === moves.length && square === mated;
    element.classList.toggle("fallen", fallen);
    element.style.transform = fallen
      ? `translate(${x + 50}px, ${y + 50}px) rotate(90deg) translate(-50px, -50px)`
      : `translate(${x}px, ${y}px)`;
  }
  const last = moves[ply - 1];
  lastSquares.forEach((tint, index) => {
    const square = last && (index === 0 ? last.from : last.to);
    tint.style.display = square ? "inline" : "none";
    if (!square) return;
    const [x, y] = at(square);
    tint.setAttribute("x", x);
    tint.setAttribute("y", y);
  });
  const written = notation(ply) || "White to move.";
  caption.textContent = written;
  slider.value = ply;
  slider.setAttribute("aria-valuetext", written);
  board.setAttribute("aria-label", ply ? `The game after ${written}` : "The game, before the first move");
}

let shown = 0;
let wanted = 0;
let timer = 0;

/** Stamps the mark of the move just reached on the square it moved to. */
function arrive() {
  const sign = marks[shown];
  stamp.textContent = sign ?? "";
  stamp.classList.remove("landing");
  if (!sign) return;
  const [x, y] = at(moves[shown - 1].to);
  stamp.setAttribute("x", Math.min(x + 112, 752));
  stamp.setAttribute("y", Math.max(y + 34, 66));
  stamp.getBoundingClientRect(); // so that the landing starts over
  stamp.classList.add("landing");
  if (sign === "!!" && !still.matches) stage.classList.add("flood");
}

/** Plays one half move at a time toward the wanted position, or jumps if it is far or motion is unwanted. */
function advance() {
  clearTimeout(timer);
  if (shown === wanted) return arrive();
  const distance = Math.abs(wanted - shown);
  shown = still.matches || distance > 16 ? wanted : shown + Math.sign(wanted - shown);
  draw(shown);
  timer = setTimeout(advance, shown === wanted ? 180 : distance > 3 ? 90 : 220);
}

function goTo(ply) {
  wanted = Math.max(0, Math.min(moves.length, ply));
  stamp.textContent = "";
  stage.classList.remove("flood");
  advance();
}

let reading = -1;

function follow() {
  // The chapter being read is the last one whose top has passed the middle of what is left beside the board.
  const line = narrow.matches ? (stage.getBoundingClientRect().bottom + innerHeight) / 2 : innerHeight * 0.6;
  let next = -1;
  chapters.forEach((chapter, index) => {
    if (chapter.getBoundingClientRect().top < line) next = index;
  });
  if (next === reading) return;
  chapters[reading]?.classList.remove("current");
  chapters[next]?.classList.add("current");
  reading = next;
  goTo(next < 0 ? 0 : Number(chapters[next].dataset.ply));
}

let queued = false;
const onScroll = () => {
  if (queued) return;
  queued = true;
  requestAnimationFrame(() => {
    queued = false;
    follow();
  });
};

// The ruler, with each chapter's mark over its move.
const pins = ruler.querySelector(".pins");
for (const chapter of chapters) {
  const ply = Number(chapter.dataset.ply);
  const pin = document.createElement("span");
  pin.textContent = marks[ply];
  pin.style.left = `${(ply / moves.length) * 100}%`;
  pins.append(pin);
}
slider.addEventListener("input", () => goTo(Number(slider.value)));
for (const button of ruler.querySelectorAll(".step")) {
  button.addEventListener("click", () => goTo(wanted + Number(button.dataset.step)));
}
ruler.hidden = false;

// "Your move." arrives the way it does in the app: the band floods once and settles.
const finale = document.querySelector(".finale");
new IntersectionObserver((entries, observer) => {
  if (!entries.some((entry) => entry.isIntersecting)) return;
  finale.classList.add("arrived");
  observer.disconnect();
}, { threshold: 0.4 }).observe(finale);

draw(0);
addEventListener("scroll", onScroll, { passive: true });
addEventListener("resize", onScroll);
follow();
