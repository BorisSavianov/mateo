// Starts each part of the page, and looks after the header and the link to a Mac.
import { startHero } from "./hero.js";
import { startReview } from "./review.js";
import { startShowcase } from "./showcase.js";

const address = "https://mateo-chess.vercel.app/";

startHero();
startReview();
startShowcase();

// The header is bare at the top of the first screen, solid once the page moves, and offers the download past it.
const header = document.querySelector(".top");
const hero = document.querySelector(".hero");
if (hero) {
  const update = () => {
    header.classList.toggle("solid", scrollY > 8);
    header.classList.toggle("past", hero.getBoundingClientRect().bottom < header.offsetHeight);
  };
  addEventListener("scroll", update, { passive: true });
  update();
}

// A phone can't open a Mac disk image, so it sends the address to a Mac instead.
for (const button of document.querySelectorAll(".send")) {
  button.addEventListener("click", async () => {
    const status = button.closest("section").querySelector(".sent");
    try {
      if (navigator.share) return await navigator.share({ title: "Mateo", url: address });
      await navigator.clipboard.writeText(address);
      status.textContent = "Link copied. Open it on your Mac.";
    } catch (error) {
      if (error.name !== "AbortError") status.textContent = "Open mateo-chess.vercel.app on your Mac.";
    }
  });
}
