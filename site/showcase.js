// Everything below the review: the app's own screens, and the smaller things, each shown rather than listed.
import { createBoard, still } from "./board.js";

const tabs = {
  play: {
    note: "A game against an opponent of about 1000, on both devices.",
    mac: ["img/app/mac-play.webp", "A game on the Mac: the board, the move list, Your move and your clock"],
    phone: ["img/app/phone-play.webp", "The same game on iPhone"],
  },
  review: {
    note: "The review names the move, says why, and shows how often players at your level find it.",
    mac: ["img/app/mac-review.webp", "A review on the Mac: 10.Nxb5 was a strong move, with the reason and the best moves"],
    phone: ["img/app/phone-review.webp", "The same moment on iPhone"],
  },
  study: {
    note: "Try your own line on the Mac, or read the summary on iPhone.",
    mac: ["img/app/mac-study.webp", "Your own line on the Mac, with the best moves next"],
    phone: ["img/app/phone-study.webp", "A summary on iPhone: accuracy and the marks of each side"],
  },
  progress: {
    note: "Your puzzle rating, days of practice and themes.",
    mac: ["img/app/mac-progress.webp", "Progress on the Mac: a puzzle rating of 1416 and its graph"],
    phone: ["img/app/phone-progress.webp", "Progress on iPhone"],
  },
};

export function startShowcase() {
  showTabs();
  tiltDevices();
  onceSeen(".clock", clocks, { immediately: true });
  onceSeen(".pair-art", pair);
  onceSeen(".scan-art", scan);
  onceSeen(".keys", (block) => block.classList.add("typed"));
  onceSeen(".never", (block) => block.classList.add("seen"));
  onceSeen(".finale", (block) => block.classList.add("seen"));
}

/** Runs `action` on the element when it is first scrolled to. */
function onceSeen(selector, action, { immediately = false } = {}) {
  const element = document.querySelector(selector);
  if (!element) return;
  if (immediately) return action(element);
  new IntersectionObserver(
    (entries, observer) => {
      if (!entries.some((entry) => entry.isIntersecting)) return;
      observer.disconnect();
      action(element);
    },
    { threshold: 0.4 },
  ).observe(element);
}

function showTabs() {
  const list = document.querySelector("[role=tablist]");
  if (!list) return;
  const buttons = [...list.querySelectorAll("[role=tab]")];
  const note = document.querySelector(".tab-note");
  const images = { mac: document.querySelector(".mac img"), phone: document.querySelector(".phone img") };
  const devices = document.querySelector(".devices");

  function choose(button) {
    const tab = tabs[button.dataset.tab];
    for (const other of buttons) {
      other.setAttribute("aria-selected", String(other === button));
      other.tabIndex = other === button ? 0 : -1;
    }
    for (const [device, image] of Object.entries(images)) [image.src, image.alt] = tab[device];
    note.textContent = tab.note;
    devices.classList.remove("swap");
    devices.getBoundingClientRect();
    devices.classList.add("swap");
  }

  list.addEventListener("click", (event) => {
    const button = event.target.closest("[role=tab]");
    if (button) choose(button);
  });
  list.addEventListener("keydown", (event) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (!step) return;
    event.preventDefault();
    const next = buttons[(buttons.indexOf(event.target) + step + buttons.length) % buttons.length];
    next.focus();
    choose(next);
  });
}

/** The two devices lie back as they come into view and stand up as they are scrolled to. */
function tiltDevices() {
  const devices = document.querySelector(".devices");
  if (!devices || still()) return;
  let queued = false;
  const lie = () => {
    queued = false;
    const top = devices.getBoundingClientRect().top;
    devices.style.setProperty("--lie", Math.min(Math.max((top - innerHeight * 0.2) / (innerHeight * 0.7), 0), 1).toFixed(3));
  };
  addEventListener(
    "scroll",
    () => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(lie);
    },
    { passive: true },
  );
  lie();
}

/** Two clock faces that hand the turn to each other. They stop when scrolled away from. */
function clocks(block) {
  const faces = [...block.querySelectorAll(".face")];
  const left = faces.map(() => 300);
  let running = -1;
  let timer = 0;
  const draw = () =>
    faces.forEach((face, index) => {
      const seconds = left[index];
      face.querySelector("b").textContent = `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
      face.classList.toggle("running", index === running);
      face.setAttribute("aria-pressed", String(index === running));
    });
  const stop = () => {
    clearInterval(timer);
    timer = 0;
  };
  faces.forEach((face, index) =>
    face.addEventListener("click", () => {
      running = 1 - index;
      stop();
      timer = setInterval(() => {
        left[running] = left[running] > 0 ? left[running] - 1 : 300;
        draw();
      }, 1000);
      draw();
    }),
  );
  new IntersectionObserver((entries) => {
    if (entries.some((entry) => entry.isIntersecting)) return;
    stop();
    running = -1;
    draw();
  }).observe(block);
  draw();
}

/** One game on two boards: the move made on the Mac arrives on the iPhone a moment later. */
function pair(art) {
  const boards = [...art.querySelectorAll(".board-scene")].map((scene) => createBoard(scene));
  const from = 18;
  boards.forEach((board) => {
    board.camera({ tilt: 0, spin: 0 });
    board.show(still() ? from + 5 : from);
  });
  if (still()) return;
  for (let ply = from + 1; ply <= from + 5; ply += 1) {
    const delay = (ply - from - 1) * 900 + 300;
    setTimeout(() => boards[0].show(ply, { animate: true }), delay);
    setTimeout(() => boards[1].show(ply, { animate: true }), delay + 350);
  }
}

/** A board seen as a camera sees it, caught by four corners and laid flat. */
function scan(art) {
  const board = createBoard(art.querySelector(".board-scene"));
  board.show(28);
  board.camera({ tilt: 48, spin: -24, zoom: 0.92 });
  if (still()) {
    board.camera({ tilt: 0, spin: 0 });
    return art.classList.add("locked", "read");
  }
  setTimeout(() => art.classList.add("locked"), 500);
  setTimeout(() => {
    board.camera({ tilt: 0, spin: 0 });
    art.classList.add("read");
  }, 1500);
}
