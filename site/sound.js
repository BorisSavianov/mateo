// The app's own sounds. They play only once the visitor has touched the board, and a missing one is silence.
const files = {
  down: "sounds/set-down-1.wav",
  second: "sounds/set-down-2.wav",
  capture: "sounds/capture-1.wav",
  stamp: "sounds/stamp-1.wav",
  check: "sounds/check-1.wav",
  wrong: "sounds/wrong-1.wav",
  over: "sounds/game-over-1.wav",
};

let context;
let muted = false;
const buffers = new Map();

export function setMuted(value) {
  muted = value;
}

/** Call from a tap or a key press: browsers allow sound only after one. */
export function wake() {
  if (context || !window.AudioContext) return;
  context = new AudioContext();
  for (const [name, path] of Object.entries(files)) {
    buffers.set(
      name,
      fetch(path)
        .then((response) => response.arrayBuffer())
        .then((data) => context.decodeAudioData(data))
        .catch(() => null),
    );
  }
}

export async function play(name) {
  if (muted || !context) return;
  const buffer = await buffers.get(name);
  if (!buffer) return;
  context.resume().catch(() => {});
  const source = context.createBufferSource();
  source.buffer = buffer;
  source.connect(context.destination);
  source.start();
}
