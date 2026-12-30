// A board seen at an angle, with the pieces standing on it like cut-outs. It only draws: the game is in game.js.
import { moves, positionAfter } from "./game.js";

const FILES = "abcdefgh";
const names = { K: "king", Q: "queen", R: "rook", B: "bishop", N: "knight", P: "pawn" };
const colors = { w: "White", b: "Black" };

export const at = (square) => [FILES.indexOf(square[0]), 8 - Number(square[1])];
export const still = () => matchMedia("(prefers-reduced-motion: reduce)").matches;

const make = (tag, className) => {
  const element = document.createElement(tag);
  element.className = className;
  return element;
};
const art = (piece) => `<svg viewBox="0 0 100 100" aria-hidden="true"><use href="img/pieces.svg#${piece}"/></svg>`;
const place = ([file, rank], lift = 0) => `translate3d(${file * 100}%, ${rank * 100}%, ${lift}px)`;

/** Which square each piece, known by the square it started on, stands on after `ply` half moves. */
function squaresAfter(ply) {
  const on = new Map(Object.keys(positionAfter(0)).map((home) => [home, home]));
  for (const move of moves.slice(0, ply)) {
    for (const { from, to } of move.also ? [move, move.also] : [move]) {
      const home = on.get(from);
      on.delete(from);
      on.set(to, home);
    }
  }
  return new Map([...on].map(([square, home]) => [home, square]));
}

/** Draws a board into `root`. With `onPick`, its squares and pieces can be tapped and reached with the keyboard. */
export function createBoard(root, { onPick } = {}) {
  const slab = make("div", "slab");
  const plane = make("div", "plane");
  const squares = new Map();
  for (let rank = 8; rank >= 1; rank -= 1) {
    for (const [file, letter] of [...FILES].entries()) {
      const square = make(onPick ? "button" : "div", `square ${(file + rank) % 2 ? "dark" : "light"}`);
      const name = letter + rank;
      if (onPick) {
        square.type = "button";
        square.tabIndex = -1;
      }
      square.dataset.square = name;
      if (rank === 1) square.dataset.file = letter;
      if (file === 0) square.dataset.rank = rank;
      squares.set(name, square);
      plane.append(square);
    }
  }

  const arrows = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  arrows.setAttribute("viewBox", "0 0 800 800");
  arrows.setAttribute("class", "arrows");
  arrows.setAttribute("aria-hidden", "true");
  plane.append(arrows);

  const pieces = Object.entries(positionAfter(0)).map(([home, piece]) => {
    const element = make("div", "piece");
    element.innerHTML = `<span class="cast">${art(piece)}</span><span class="stand">${art(piece)}</span>`;
    element.style.transform = place(at(home));
    element.dataset.square = home;
    return { element, home };
  });

  const flag = make("div", "flag");
  const flagText = make("span", "stand");
  flag.setAttribute("aria-hidden", "true");
  flag.append(flagText);
  flag.hidden = true;

  const edges = ["near", "far", "left", "right"].map((side) => make("span", `edge ${side}`));
  slab.append(...edges, plane, ...pieces.map((piece) => piece.element), flag);
  root.replaceChildren(slab);

  let shown = 0;

  function show(ply, { animate = false } = {}) {
    const on = squaresAfter(ply);
    const position = positionAfter(ply);
    for (const { element, home } of pieces) {
      const square = on.get(home);
      element.classList.toggle("taken", !square);
      if (!square) continue;
      element.classList.remove("fallen");
      const before = at(element.dataset.square);
      const after = at(square);
      element.dataset.square = square;
      element.style.transform = place(after);
      if (animate && !still() && (before[0] !== after[0] || before[1] !== after[1])) {
        const middle = [(before[0] + after[0]) / 2, (before[1] + after[1]) / 2];
        element.animate([{ transform: place(before) }, { transform: place(middle, 90) }, { transform: place(after) }], {
          duration: 420,
          easing: "cubic-bezier(0.5, 0, 0.3, 1)",
        });
      }
    }
    const last = moves[ply - 1];
    for (const [name, square] of squares) {
      square.classList.toggle("last", Boolean(last) && (name === last.from || name === last.to));
      if (onPick) {
        const piece = position[name];
        square.setAttribute("aria-label", `${name}, ${piece ? `${colors[piece[0]]} ${names[piece[1]]}` : "empty"}`);
      }
    }
    shown = ply;
  }

  /** Gives squares a look: `{ b3: "selected", b8: "target" }`. Every other square loses its look. */
  function classes(looks = {}) {
    for (const [name, square] of squares) {
      square.classList.remove("hint", "selected", "target", "wrong");
      if (looks[name]) square.classList.add(looks[name]);
    }
    for (const { element } of pieces) element.classList.toggle("lifted", looks[element.dataset.square] === "selected");
  }

  /** Stands a chess mark on a square, or takes it away. */
  function mark(square, sign) {
    flag.hidden = !sign;
    if (!sign) return;
    flagText.textContent = sign;
    flag.style.transform = place(at(square), 2);
    flag.classList.remove("land");
    flag.getBoundingClientRect(); // so that the landing starts over
    flag.classList.add("land");
  }

  function arrow(from, to) {
    arrows.replaceChildren();
    if (!from) return;
    const [ax, ay] = at(from).map((value) => value * 100 + 50);
    const [bx, by] = at(to).map((value) => value * 100 + 50);
    const length = Math.hypot(bx - ax, by - ay);
    const [ux, uy] = [(bx - ax) / length, (by - ay) / length];
    const tip = [bx - ux * 18, by - uy * 18];
    const neck = [tip[0] - ux * 44, tip[1] - uy * 44];
    const points = [
      [ax - uy * 9, ay + ux * 9],
      [neck[0] - uy * 9, neck[1] + ux * 9],
      [neck[0] - uy * 28, neck[1] + ux * 28],
      tip,
      [neck[0] + uy * 28, neck[1] - ux * 28],
      [neck[0] + uy * 9, neck[1] - ux * 9],
      [ax + uy * 9, ay - ux * 9],
    ];
    const shape = document.createElementNS("http://www.w3.org/2000/svg", "polygon");
    shape.setAttribute("points", points.map((point) => point.map((value) => value.toFixed(1)).join(",")).join(" "));
    arrows.append(shape);
  }

  function topple(square) {
    pieces.find(({ element }) => element.dataset.square === square && !element.classList.contains("taken"))?.element.classList.add("fallen");
  }

  /** Looks at the board from another place. `focus` draws a square toward the middle. */
  function camera({ tilt, spin, zoom = 1, focus, pull = 0.45 }) {
    const [file, rank] = focus ? at(focus) : [3.5, 3.5];
    root.style.setProperty("--tilt", `${tilt}deg`);
    root.style.setProperty("--spin", `${spin}deg`);
    root.style.setProperty("--zoom", zoom);
    root.style.setProperty("--fx", `${(((3.5 - file) / 8) * 100 * pull).toFixed(2)}%`);
    root.style.setProperty("--fy", `${(((3.5 - rank) / 8) * 100 * pull).toFixed(2)}%`);
  }

  if (onPick) {
    squares.get("b3").tabIndex = 0;
    slab.addEventListener("click", (event) => {
      const tapped = event.target.closest(".square, .piece");
      if (tapped) onPick(tapped.dataset.square);
    });
    plane.addEventListener("keydown", (event) => {
      const step = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key];
      if (!step) return;
      event.preventDefault();
      const [file, rank] = at(event.target.dataset.square);
      const next = squares.get(FILES[file + step[0]] + (8 - rank - step[1]));
      if (!next) return;
      event.target.tabIndex = -1;
      next.tabIndex = 0;
      next.focus();
    });
  }

  return { show, classes, mark, arrow, topple, camera, get ply() { return shown; } };
}
