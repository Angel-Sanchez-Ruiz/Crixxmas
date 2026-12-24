const sheet = document.querySelector(".sheet");
const qrImage = document.querySelector("#gift-qr");

if (sheet instanceof HTMLElement && qrImage instanceof HTMLImageElement) {
  qrImage.addEventListener("load", () => {
    sheet.classList.add("ready-to-print");
  });
}
