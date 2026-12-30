// The first screen: the game runs up to the sacrifice, and the visitor finishes it.
import { createBoard, still } from "./board.js";
import { notation } from "./game.js";
import { hint, pick, reply, start } from "./puzzle.js";
import { play, setMuted, wake } from "./sound.js";

const words = {
  turn: ["Your move.", "Paris Opera, 1858. White gave up the queen here and mated next move. Find the square."],
  mateTurn: ["Your move.", "Black had to take. Now finish it."],
  wrong: ["Not that one.", "There is a mate in two."],
  wrongAgain: ["Not that one.", "There is a mate in one."],
  brilliant: [notation(31).replace(" ", ""), "Brilliant. Black has only one reply."],
  mate: ["Mate.", "That is how Mateo talks: it stamps the move, says why, and lets you try again."],
};

export function startHero() {
  const hero = document.querySelector(".hero");
  if (!hero) return;
  const scene = hero.querySelector(".board-scene");
  const title = hero.querySelector(".turn-title");
  const text = hero.querySelector(".turn-text");
  const slam = hero.querySelector(".slam");
  const showMe = hero.querySelector(".show-me");
  const again = hero.querySelector(".again");
  const after = hero.querySelector(".after");
  const sound = hero.querySelector(".sound");
  const narrow = matchMedia("(max-width: 54rem)");

  const board = createBoard(scene, { onPick });
  let state = start();
  let timers = [];
  let busy = false;
  let replaying = false;

  const later = (delay, action) => timers.push(setTimeout(action, delay));
  const clear = () => {
    timers.forEach(clearTimeout);
    timers = [];
  };
  const say = (key) => {
    [title.textContent, text.textContent] = words[key];
  };
  const aim = () => board.camera(narrow.matches ? { tilt: 36, spin: -7 } : { tilt: 50, spin: -15 });

  function stamp(sign) {
    slam.textContent = sign;
    slam.classList.remove("land");
    slam.getBoundingClientRect();
    slam.classList.add("land");
    scene.classList.remove("shake");
    scene.getBoundingClientRect();
    scene.classList.add("shake");
  }

  function ready() {
    replaying = false;
    board.show(30);
    board.classes({ b3: "hint" });
  }

  function reset() {
    clear();
    busy = false;
    state = start();
    hero.dataset.state = "turn";
    board.mark(null);
    board.arrow(null);
    slam.classList.remove("land");
    say("turn");
    again.hidden = true;
    after.hidden = true;
    showMe.hidden = false;
    ready();
  }

  /** The opening 30 half moves, fast. A tap skips to the end of them. */
  function replay() {
    if (still()) return ready();
    replaying = true;
    scene.classList.add("replaying");
    board.show(0);
    for (let ply = 1; ply <= 30; ply += 1) {
      later(500 + ply * 80, () => {
        board.show(ply);
        if (ply === 30) {
          scene.classList.remove("replaying");
          ready();
        }
      });
    }
  }

  function skip() {
    if (!replaying) return;
    clear();
    scene.classList.remove("replaying");
    ready();
  }

  function wrong(to) {
    busy = true;
    board.classes({ [to]: "wrong" });
    board.mark(to, "?");
    say(state.ply === 30 ? "wrong" : "wrongAgain");
    play("wrong");
    later(1500, () => {
      busy = false;
      board.mark(null);
      board.classes(state.ply === 30 ? { b3: "hint" } : { d1: "hint" });
      say(state.ply === 30 ? "turn" : "mateTurn");
    });
  }

  function sacrifice() {
    busy = true;
    board.classes({});
    board.show(31, { animate: true });
    showMe.hidden = true;
    later(still() ? 0 : 400, () => {
      play("down");
      play("stamp");
      hero.dataset.state = "settled";
      board.mark("b8", "!!");
      stamp("!!");
      say("brilliant");
    });
    later(2100, () => {
      const answer = reply(state);
      state = answer.state;
      board.mark(null);
      board.show(32, { animate: true });
      play("capture");
      hero.dataset.state = "turn";
      say("mateTurn");
    });
    later(2600, () => {
      busy = false;
      board.classes({ d1: "hint" });
      showMe.hidden = false;
    });
  }

  function finish() {
    busy = true;
    board.classes({});
    board.show(33, { animate: true });
    showMe.hidden = true;
    later(still() ? 0 : 400, () => {
      play("check");
      hero.dataset.state = "settled";
      board.topple("e8");
      board.mark("d8", "#");
      stamp("#");
      say("mate");
      again.hidden = false;
      after.hidden = false;
    });
    later(900, () => play("over"));
  }

  function onPick(square) {
    wake();
    skip();
    if (busy) return;
    const result = pick(state, square);
    state = result.state;
    for (const event of result.events) {
      if (event.type === "select") {
        play("second");
        board.classes({ ...Object.fromEntries(event.targets.map((target) => [target, "target"])), [event.square]: "selected" });
      } else if (event.type === "deselect") {
        board.classes(state.ply === 30 ? { b3: "hint" } : { d1: "hint" });
      } else if (event.type === "wrong") {
        wrong(event.to);
      } else if (event.ply === 31) {
        sacrifice();
      } else {
        finish();
      }
    }
  }

  showMe.addEventListener("click", () => {
    wake();
    skip();
    if (busy) return;
    const move = hint(state);
    if (!move) return;
    state = { ...state, selected: null };
    onPick(move.from);
    busy = true;
    later(550, () => {
      busy = false;
      onPick(move.to);
    });
  });
  again.addEventListener("click", reset);
  sound.addEventListener("click", () => {
    const on = sound.getAttribute("aria-pressed") !== "true";
    sound.setAttribute("aria-pressed", String(on));
    sound.textContent = on ? "Sound on" : "Sound off";
    setMuted(!on);
    wake();
  });
  narrow.addEventListener("change", aim);

  aim();
  replay();
}
