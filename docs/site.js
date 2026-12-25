const trailer = { src: "", captions: "" };

if (trailer.src) {
  const player = document.querySelector(".trailer");
  if (trailer.captions) {
    const track = document.createElement("track");
    track.kind = "captions";
    track.srclang = "en";
    track.label = "English";
    track.src = trailer.captions;
    player.append(track);
  }
  player.src = trailer.src;
  player.hidden = false;
}

const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
const pausedByUser = new WeakSet();
const visiblePlayers = new Set();

function updatePlayback(player) {
  if (!visiblePlayers.has(player) || document.hidden || player.closest("[hidden]")) {
    player.pause();
  } else if (!reducedMotion.matches && !pausedByUser.has(player)) {
    // When the browser blocks autoplay, the native play button remains available.
    player.play().catch(() => {});
  }
}

const observer = "IntersectionObserver" in window && new IntersectionObserver(entries => {
  for (const { target, intersectionRatio } of entries) {
    if (intersectionRatio >= 0.5) visiblePlayers.add(target);
    else visiblePlayers.delete(target);
    updatePlayback(target);
  }
}, { threshold: 0.5 });

for (const group of document.querySelectorAll("[data-demos]")) {
  const controls = group.querySelector('[role="group"]');
  const buttons = controls.querySelectorAll("button");

  function selectClip(selected) {
    for (const button of buttons) {
      const panel = document.getElementById(button.getAttribute("aria-controls"));
      const active = selected === button;
      button.setAttribute("aria-pressed", String(active));
      panel.hidden = !active;
      if (!active) {
        const player = panel.querySelector("video");
        visiblePlayers.delete(player);
        player.pause();
      }
    }
  }

  selectClip(buttons[0]);
  controls.hidden = false;
  for (const button of buttons) {
    button.addEventListener("click", () => selectClip(button));
  }

  for (const player of group.querySelectorAll("video")) {
    player.addEventListener("pause", () => {
      if (visiblePlayers.has(player) && !document.hidden && !player.closest("[hidden]") && !reducedMotion.matches) {
        pausedByUser.add(player);
      }
    });
    player.addEventListener("play", () => pausedByUser.delete(player));
    if (observer) observer.observe(player);
  }
}

document.addEventListener("visibilitychange", () => visiblePlayers.forEach(updatePlayback));
reducedMotion.addEventListener("change", () => {
  for (const player of visiblePlayers) {
    if (reducedMotion.matches) player.pause();
    else updatePlayback(player);
  }
});

function gridRows(definition) {
  const size = definition.match(/^(\d+)x(\d+)$/);
  return size
    ? Array.from({ length: Number(size[2]) }, () => "A".repeat(Number(size[1])))
    : definition.split("/");
}

function renderCompartments(grid, definition) {
  const rows = gridRows(definition);
  const compartments = new Map();
  let cells = 0;

  rows.forEach((row, y) => {
    [...row].forEach((letter, x) => {
      if (letter === ".") return;
      cells += 1;

      if (!compartments.has(letter)) {
        compartments.set(letter, { left: x, top: y, right: x, bottom: y });
      }

      const bounds = compartments.get(letter);
      bounds.right = Math.max(bounds.right, x);
      bounds.bottom = y;
    });
  });

  grid.querySelectorAll(".compartment").forEach((compartment) => compartment.remove());
  grid.style.setProperty("--columns", rows[0].length);
  grid.style.setProperty("--rows", rows.length);

  for (const [index, bounds] of [...compartments.values()].entries()) {
    const compartment = document.createElement("span");
    compartment.className = "compartment";
    compartment.style.setProperty("--tone", index % 4);
    compartment.style.gridArea =
      `${bounds.top + 1} / ${bounds.left + 1} / ${bounds.bottom + 2} / ${bounds.right + 2}`;
    grid.append(compartment);
  }

  return { rows, cells, compartments: compartments.size };
}

for (const grid of document.querySelectorAll("[data-grid]")) {
  renderCompartments(grid, grid.dataset.grid);
}

const rotation = document.querySelector(".rotation-demo");
const rotationGrid = rotation.querySelector(".rotation-grid");
const rotationStatus = document.getElementById("rotation-status");
const rotateButton = document.getElementById("rotate-item");

renderCompartments(rotationGrid, "AABB/AACC/DDEE");

function rotateBottle() {
  const fits = rotationGrid.dataset.orientation === "vertical";
  rotationGrid.dataset.orientation = fits ? "horizontal" : "vertical";
  rotationStatus.textContent = fits
    ? "Fits · Both cells are in the same compartment."
    : "Blocked · The bottle crosses a divider.";
}

rotateButton.addEventListener("click", rotateBottle);
rotation.addEventListener("keydown", (event) => {
  if (event.key.toLowerCase() !== "r" || event.repeat || event.altKey || event.ctrlKey || event.metaKey) return;
  event.preventDefault();
  rotateBottle();
});
rotation.hidden = false;
