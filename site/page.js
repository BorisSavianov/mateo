// Plays the game on the board as the score is read.
import { moves, positionAfter } from "./game.js";

const stage = document.querySelector(".stage");
const board = document.querySelector(".board");
const stamp = board.querySelector(".stamp");
const marks = [...board.querySelectorAll(".last")];
const caption = document.querySelector(".caption");
const steps = [...document.querySelectorAll(".move")];
const still = matchMedia("(prefers-reduced-motion: reduce)");

// Each piece is known by the square it started on.
const pieces = [...board.querySelectorAll(".piece")].map((element) => ({ element, home: element.dataset.home }));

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
  const mated = ply === moves.length;
  const mateKing = Object.entries(positionAfter(moves.length)).find(([, piece]) => piece === "bK")[0];
  for (const { element, home } of pieces) {
    const square = squares.get(home);
    element.classList.toggle("taken", !square);
    if (!square) continue;
    const [x, y] = at(square);
    const fallen = mated && square === mateKing;
    element.classList.toggle("fallen", fallen);
    element.style.transform = fallen
      ? `translate(${x + 50}px, ${y + 50}px) rotate(90deg) translate(-50px, -50px)`
      : `translate(${x}px, ${y}px)`;
  }
  const last = moves[ply - 1];
  marks.forEach((mark, index) => {
    const square = last && (index === 0 ? last.from : last.to);
    mark.style.display = square ? "inline" : "none";
    if (!square) return;
    const [x, y] = at(square);
    mark.setAttribute("x", x);
    mark.setAttribute("y", y);
  });
  caption.textContent = last ? `${Math.ceil(ply / 2)}${ply % 2 ? "." : "..."} ${last.san}` : "Paris Opera, 1858. White to move.";
}

let shown = 0;
let wanted = 0;
let timer = 0;
let current;

function stampFor(step) {
  const sign = step.dataset.sign;
  const square = sign && moves[Number(step.dataset.ply) - 1]?.to;
  stamp.textContent = sign ?? "";
  stamp.classList.remove("landing");
  if (!square) return;
  const [x, y] = at(square);
  stamp.setAttribute("x", Math.min(x + 112, 762));
  stamp.setAttribute("y", Math.max(y + 34, 66));
  stamp.getBoundingClientRect(); // so that the landing starts over
  stamp.classList.add("landing");
}

function arrive() {
  stampFor(current);
  if (current.dataset.sign === "!!" && !still.matches) {
    stage.classList.add("flood");
  }
}

/** Plays one half move at a time toward the wanted position, or jumps if it is far or motion is unwanted. */
function advance() {
  clearTimeout(timer);
  if (shown === wanted) return arrive();
  const far = Math.abs(wanted - shown) > 4;
  shown = still.matches || far ? wanted : shown + Math.sign(wanted - shown);
  draw(shown);
  timer = setTimeout(advance, shown === wanted ? 200 : 230);
}

function follow() {
  // The move being read is the last one whose top has passed the middle of what is left beside the board.
  const narrow = matchMedia("(max-width: 54rem)").matches;
  const line = narrow ? (stage.getBoundingClientRect().bottom + innerHeight) / 2 : innerHeight * 0.6;
  let next = steps[0];
  for (const step of steps) if (step.getBoundingClientRect().top < line) next = step;
  if (innerHeight + scrollY >= document.documentElement.scrollHeight - 2) next = steps.at(-1);
  if (next === current) return;
  current?.classList.remove("current");
  current = next;
  current.classList.add("current");
  stamp.textContent = "";
  stage.classList.remove("flood");
  wanted = Number(current.dataset.ply);
  advance();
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

draw(0);
addEventListener("scroll", onScroll, { passive: true });
addEventListener("resize", onScroll);
follow();
