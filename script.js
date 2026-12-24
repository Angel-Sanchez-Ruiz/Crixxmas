const revealButton = document.querySelector("#reveal-gift");
const gift = document.querySelector("#gift");

if (revealButton instanceof HTMLButtonElement && gift instanceof HTMLElement) {
  gift.hidden = true;

  revealButton.addEventListener("click", () => {
    gift.hidden = false;
    revealButton.setAttribute("aria-expanded", "true");
    revealButton.setAttribute("aria-label", "Tu regalo está abierto");
    const behavior = window.matchMedia("(prefers-reduced-motion: reduce)").matches
      ? "auto"
      : "smooth";
    gift.scrollIntoView({ behavior, block: "start" });
  });
}
