// Practice inventory. Grid maps use the same compartment letters as the mod.
const layoutPicker = document.getElementById("gear-layout");
const gearOptions = [...layoutPicker.options];
const iconURL = icon => icon === "water" ? "assets/water-bottle.webp" : `assets/kit/${icon}.webp`;
const stockMap = icon => gearOptions.find(option => option.dataset.icon === icon).value;

const supplies = {
  water: { name: "Water bottle", w: 1, h: 2 },
  bandage: { name: "Bandage", w: 1, h: 1 },
  mag: { name: "AK-74 magazine", w: 1, h: 2 },
  knife: { name: "Knife", w: 2, h: 1 },
  binocs: { name: "Binoculars", w: 2, h: 1 },
  med: { name: "Medical case", w: 2, h: 2, map: "AABBB/AABBB/CCCDD/CCCDD", accepts: ["bandage"] },
  armor: { name: "Armor case", w: 2, h: 3, map: "4x6", accepts: ["patrol"] },
  patrol: { name: "Patrol rig", w: 2, h: 3, map: stockMap("patrol"), accepts: ["mag", "bandage", "water", "knife", "binocs"] },
  food: { name: "Small food case", w: 2, h: 1, map: "ABCCC/ABCCC", accepts: ["water"] },
};

function item(icon, x, y, contents = []) {
  return { ...supplies[icon], icon, x, y, contents, rotated: false };
}

const sampleArmor = () => item("armor", 3, 0, [item("patrol", 0, 0, [item("mag", 0, 0), item("bandage", 2, 0)])]);
const sampleMed = () => item("med", 5, 0, [item("bandage", 0, 0), item("bandage", 1, 0)]);
const modernMagazine = (x, y) => ({ ...item("mag", x, y), name: "AK-74M magazine", sprite: "mag-modern" });
const fieldSupplies = ["knife", "water", "binocs", "bandage"];

function loadoutBoards() {
  return {
    rig: {
      label: "Tactical rig", name: "Smersh-AK", icon: "smersh", map: stockMap("smersh"),
      accepts: [...fieldSupplies, "mag"],
      items: [item("mag", 0, 0), modernMagazine(1, 0), item("knife", 5, 0), item("bandage", 5, 2)],
    },
    pockets: { label: "Pockets", map: "AB", accepts: ["bandage"], items: [item("bandage", 0, 0)] },
    hip: { label: "Hip pouch", name: "Field", icon: "field", map: stockMap("field"), accepts: fieldSupplies, items: [item("bandage", 2, 0)] },
    pack: {
      label: "Backpack", name: "Runner", icon: "runner", map: stockMap("runner"),
      items: [sampleArmor(), sampleMed(), item("water", 7, 0), item("binocs", 9, 0),
        item("food", 11, 0), modernMagazine(14, 0), item("bandage", 15, 1)],
    },
  };
}

function workbenchBoards() {
  const option = layoutPicker.selectedOptions[0];
  const icon = option.dataset.icon;
  const group = option.parentElement.label;
  const accepted = {
    "Backpacks": null,
    "Tactical rigs": [...fieldSupplies, "mag"],
    "Hip pouches": fieldSupplies,
    "Rig expansion pouches": icon === "medical" ? ["bandage"] : icon === "utility" ? fieldSupplies : ["mag"],
  };
  return {
    gear: { name: option.text, label: group, map: option.value, icon, accepts: accepted[group], items: [] },
    stash: {
      label: "Stash", map: "14x3",
      items: [item("water", 0, 0), item("mag", 1, 0), item("bandage", 2, 0), sampleArmor(),
        sampleMed(), item("knife", 7, 0), item("binocs", 9, 0), item("food", 11, 0), modernMagazine(13, 0)],
    },
  };
}

function footprint(supply, rotated = supply.rotated) {
  return rotated ? [supply.h, supply.w] : [supply.w, supply.h];
}

function fitError(board, supply, x, y, rotated) {
  const [width, height] = footprint(supply, rotated);
  if (board.accepts && !board.accepts.includes(supply.icon)) return "Wrong item type for this slot.";
  const letter = board.rows[y]?.[x];
  if (!letter || letter === ".") return "Outside the grid.";
  for (let row = y; row < y + height; row++) {
    for (let column = x; column < x + width; column++) {
      if (board.rows[row]?.[column] !== letter) return "Keep the item inside one compartment.";
    }
  }
  for (const other of board.items) {
    if (other === supply) continue;
    const [w, h] = footprint(other);
    if (x < other.x + w && x + width > other.x && y < other.y + h && y + height > other.y) {
      return "Those cells are occupied.";
    }
  }
  return "";
}

function firstFree(board, supply, rotated) {
  for (const turn of [rotated, !rotated]) {
    for (let y = 0; y < board.rows.length; y++) {
      for (let x = 0; x < board.rows[y].length; x++) {
        if (!fitError(board, supply, x, y, turn)) return { board, x, y, rotated: turn };
      }
    }
  }
}

function place(element, x, y, width, height) {
  element.style.gridArea = `${y + 1} / ${x + 1} / span ${height} / span ${width}`;
}

function itemGraphic(supply, rotated) {
  const image = new Image();
  image.src = iconURL(supply.sprite ?? supply.icon);
  image.alt = "";
  image.draggable = false;
  image.className = "supply-icon";
  if (rotated) image.classList.add("turned");
  image.style.width = `calc(var(--cell) * ${supply.w} - 4px)`;
  image.style.height = `calc(var(--cell) * ${supply.h} - 4px)`;
  return image;
}

function inventory(root, initialBoards) {
  root.append(document.getElementById("kit-controls").content.cloneNode(true));
  const status = root.querySelector(".kit-status");
  const windowPanel = root.querySelector(".kit-window");
  const action = name => root.querySelector(`[data-action="${name}"]`);
  const preview = document.createElement("span");
  preview.className = "drop-preview";
  const tooltip = document.createElement("div");
  tooltip.className = "kit-tooltip";
  tooltip.hidden = true;
  root.append(tooltip);
  const path = [];
  const contentsByButton = new WeakMap();
  let boards;
  let selection;
  let pointer;
  let target;
  let ghost;

  function message(text, error = false) {
    status.textContent = text;
    status.classList.toggle("error", error);
  }

  function controls() {
    action("open").disabled = !selection?.supply.map;
    action("cancel").disabled = !selection;
    action("rotate").disabled = !selection || selection.supply.w === selection.supply.h;
  }

  function clearSelection() {
    tooltip.hidden = true;
    selection?.button.classList.remove("picked");
    selection = null;
    pointer = null;
    target = null;
    ghost?.remove();
    ghost = null;
    preview.remove();
    preview.replaceChildren();
    controls();
  }

  function inspect(button, supply) {
    if (selection || !button.isConnected) return;
    const heading = document.createElement("strong");
    heading.textContent = supply.name;
    tooltip.replaceChildren(heading, footprint(supply).join(" × ") + " cells");
    if (supply.map) {
      const contents = document.createElement("div");
      contents.textContent = supply.contents.map(entry => entry.name).join(", ") || "Empty";
      tooltip.append(contents);
    }
    tooltip.hidden = false;
    const rect = button.getBoundingClientRect();
    const frame = root.getBoundingClientRect();
    const left = Math.min(rect.left - frame.left, frame.width - tooltip.offsetWidth - 8);
    tooltip.style.left = Math.max(8, left) + "px";
    tooltip.style.top = (rect.top - frame.top - tooltip.offsetHeight - 6) + "px";
  }

  function drawBoard(key) {
    const board = boards[key];
    const host = root.querySelector(`[data-board="${key}"]`);
    host.replaceChildren();
    const grid = document.createElement("div");
    grid.className = "compartment-grid live-grid";
    grid.tabIndex = 0;
    grid.setAttribute("aria-label", board.name || board.label);
    grid.setAttribute("role", "group");
    board.grid = grid;
    const { rows, cells, compartments } = renderCompartments(grid, board.map);
    board.rows = rows;
    host.classList.toggle("compact-gear", key === "gear" && rows[0].length <= 10);
    const count = board.items.reduce((sum, supply) => sum + supply.w * supply.h, 0);
    const plate = document.createElement("div");
    plate.className = "plate";
    const title = document.createElement("strong");
    title.textContent = board.label;
    plate.append(title);
    if (board.name) plate.append(board.name);
    const total = document.createElement("span");
    total.textContent = `${count} / ${cells}`;
    plate.append(total);
    const row = document.createElement("div");
    row.className = "kit-row";
    if (board.icon) {
      const equipment = new Image();
      equipment.alt = board.name;
      equipment.src = iconURL(board.icon);
      equipment.className = "gear-icon";
      row.append(equipment);
    }
    for (const supply of board.items) {
      const button = document.createElement("button");
      button.className = "supply";
      if (supply.map) contentsByButton.set(button, supply);
      button.setAttribute("aria-label", supply.name);
      button.setAttribute("aria-description", footprint(supply).join(" by ") + " cells" +
        (supply.map ? ". Contains " + (supply.contents.map(entry => entry.name).join(", ") || "no items") : ""));
      button.addEventListener("pointerenter", event => {
        if (event.pointerType === "mouse") inspect(button, supply);
      });
      button.addEventListener("pointerleave", () => { tooltip.hidden = true; });
      button.addEventListener("focus", () => {
        if (button.matches(":focus-visible")) inspect(button, supply);
      });
      button.addEventListener("blur", () => { tooltip.hidden = true; });
      place(button, supply.x, supply.y, ...footprint(supply));
      button.append(itemGraphic(supply, supply.rotated));
      if (supply.contents.length) button.dataset.count = "+" + supply.contents.length;
      button.addEventListener("pointerdown", event => pickUp(event, board, supply, button));
      button.addEventListener("contextmenu", event => {
        if (!supply.map) return;
        event.preventDefault();
        openContainer(supply);
      });
      button.addEventListener("click", event => {
        if (event.detail === 0) select(board, supply, button);
      });
      grid.append(button);
    }
    row.append(grid);
    host.append(plate, row);
    if (key === "gear") {
      const stats = document.createElement("div");
      stats.className = "gear-stats";
      stats.textContent = `${cells} usable cells · ${compartments} compartment${compartments === 1 ? "" : "s"}`;
      host.append(stats);
    }
  }

  function draw() {
    for (const key of Object.keys(boards)) drawBoard(key);
  }

  function showContainer() {
    clearSelection();
    const current = path.at(-1);
    windowPanel.hidden = !current;
    action("back").hidden = path.length < 2;
    if (current) {
      windowPanel.querySelector("strong").textContent = path.map(entry => entry.name).join(" / ");
      boards.inside = { label: "Contents", map: current.map, accepts: current.accepts, items: current.contents };
      drawBoard("inside");
      boards.inside.grid.focus({ preventScroll: true });
      message("Move supplies between open grids. Press Esc to step back.");
    } else {
      delete boards.inside;
      message("Container closed.");
    }
  }

  function openContainer(supply) {
    if (path.includes(supply)) path.splice(path.indexOf(supply));
    else if (!boards.inside?.items.includes(supply)) path.length = 0;
    path.push(supply);
    showContainer();
  }

  function select(board, supply, button) {
    clearSelection();
    if (path.includes(supply)) {
      message("Close the container before moving it.", true);
      return;
    }
    selection = { board, supply, button, rotated: supply.rotated, dx: 0, dy: 0 };
    button.classList.add("picked");
    controls();
    message(`${supply.name} · ${footprint(supply).join(" × ")} · Choose a cell${supply.map ? " or open the container" : ""}.`);
  }

  function mark(board, x, y) {
    const { supply, rotated } = selection;
    const [w, h] = footprint(supply, rotated);
    const error = fitError(board, supply, x, y, rotated);
    target = { board, x, y, error };
    const left = Math.max(0, x);
    const top = Math.max(0, y);
    const width = Math.min(x + w, board.rows[0].length) - left;
    const height = Math.min(y + h, board.rows.length) - top;
    preview.remove();
    if (width > 0 && height > 0) {
      place(preview, left, top, width, height);
      preview.classList.toggle("blocked", !!error);
      board.grid.append(preview);
    }
    message(error || `${supply.name} · Fits in ${board.name || board.label}`, !!error);
  }

  function commit() {
    if (!target || target.error) return;
    const { board, x, y, rotated = selection.rotated, parent } = target;
    const { supply, board: source } = selection;
    source.items.splice(source.items.indexOf(supply), 1);
    Object.assign(supply, { x, y, rotated });
    board.items.push(supply);
    clearSelection();
    draw();
    let result = `${supply.name} → ${board.name || board.label}`;
    if (supply.icon === "water" && boards.pack) {
      result += board === boards.pack ? " · PACK" : parent || board === boards.inside ? " · Stowed" : " · READY";
    }
    message(result);
    (parent || board).grid.focus({ preventScroll: true });
  }

  function deposit(parent, container) {
    const { supply, rotated } = selection;
    const destination = {
      name: container.name, rows: gridRows(container.map),
      items: container.contents, accepts: container.accepts,
    };
    const free = firstFree(destination, supply, rotated);
    const error = container.accepts.includes(supply.icon) ? "No room inside." : "Wrong item type for this container.";
    target = free ? { ...free, parent } : { error };
    preview.replaceChildren();
    place(preview, container.x, container.y, ...footprint(container));
    preview.classList.toggle("blocked", !free);
    parent.grid.append(preview);
    message(free ? `Store ${supply.name} in ${container.name}` : error, !free);
  }

  function pointAt(x, y) {
    const hovered = document.elementFromPoint(x, y);
    const grid = hovered?.closest(".live-grid");
    const board = Object.values(boards).find(entry => entry.grid === grid);
    if (!board) {
      preview.remove();
      target = null;
      return;
    }
    const container = contentsByButton.get(hovered.closest(".supply"));
    if (container && container !== selection.supply && !path.includes(container)) {
      deposit(board, container);
      return;
    }
    const rect = grid.getBoundingClientRect();
    const cell = rect.width / board.rows[0].length;
    mark(board, Math.floor((x - rect.left) / cell) - selection.dx,
      Math.floor((y - rect.top) / cell) - selection.dy);
  }

  function pickUp(event, board, supply, button) {
    if (event.button !== 0 || !event.isPrimary || pointer) return;
    const same = selection?.supply === supply;
    if (!same && selection && supply.accepts?.includes(selection.supply.icon) && !path.includes(supply)) {
      deposit(board, supply);
      commit();
      return;
    }
    if (!same) select(board, supply, button);
    if (!selection) return;
    if (event.shiftKey && boards.rig && (board === boards.pack || board === boards.rig)) {
      const destination = board === boards.rig ? boards.pack : boards.rig;
      target = firstFree(destination, supply, supply.rotated);
      if (target) commit();
      else cancel("No compatible space for a quick transfer.");
      return;
    }
    button.focus({ preventScroll: true });
    const rect = button.getBoundingClientRect();
    const [w, h] = footprint(supply, selection.rotated);
    const cell = board.grid.getBoundingClientRect().width / board.rows[0].length;
    selection.dx = Math.min(w - 1, Math.floor((event.clientX - rect.left) / cell));
    selection.dy = Math.min(h - 1, Math.floor((event.clientY - rect.top) / cell));
    pointer = { id: event.pointerId, same, x: event.clientX, y: event.clientY, cell };
    button.setPointerCapture(event.pointerId);
  }

  function moveGhost(x, y) {
    if (!ghost) {
      preview.replaceChildren();
      ghost = document.createElement("div");
      ghost.className = "kit-ghost";
      ghost.style.setProperty("--cell", pointer.cell + "px");
      document.body.append(ghost);
    }
    const [width, height] = footprint(selection.supply, selection.rotated);
    if (ghost.dataset.rotation !== String(selection.rotated)) {
      ghost.replaceChildren(itemGraphic(selection.supply, selection.rotated));
      ghost.dataset.rotation = selection.rotated;
    }
    ghost.style.left = x + (width / 2 - selection.dx - .5) * pointer.cell + "px";
    ghost.style.top = y + (height / 2 - selection.dy - .5) * pointer.cell + "px";
    pointAt(x, y);
  }

  root.addEventListener("pointermove", event => {
    if (!selection) return;
    if (!pointer) {
      if (event.pointerType === "mouse") pointAt(event.clientX, event.clientY);
      return;
    }
    if (event.pointerId !== pointer.id) return;
    if (!ghost && Math.hypot(event.clientX - pointer.x, event.clientY - pointer.y) < 4) return;
    pointer.x = event.clientX;
    pointer.y = event.clientY;
    moveGhost(pointer.x, pointer.y);
  });

  root.addEventListener("pointerup", event => {
    if (pointer?.id !== event.pointerId) return;
    if (ghost) {
      pointAt(event.clientX, event.clientY);
      if (target && !target.error) commit();
      else cancel(target?.error || "Move cancelled.");
    } else if (pointer.same && selection.supply.map) {
      openContainer(selection.supply);
    } else {
      pointer = null;
      selection.dx = 0;
      selection.dy = 0;
    }
  });

  root.addEventListener("click", event => {
    if (!selection || !event.target.closest(".live-grid") || event.target.closest(".supply")) return;
    pointAt(event.clientX, event.clientY);
    commit();
  });

  function rotate() {
    if (!selection || action("rotate").disabled) return;
    const [, height] = footprint(selection.supply, selection.rotated);
    selection.rotated = !selection.rotated;
    [selection.dx, selection.dy] = [height - 1 - selection.dy, selection.dx];
    if (ghost) moveGhost(pointer.x, pointer.y);
    else {
      selection.dx = selection.dy = 0;
      const { board, supply, rotated } = selection;
      if (target?.parent || !target?.board) target = null;
      mark(target?.board || board, target?.x ?? supply.x, target?.y ?? supply.y);
      preview.replaceChildren(itemGraphic(supply, rotated));
    }
  }

  function cancel(text = "Move cancelled.") {
    clearSelection();
    message(text);
  }

  function reset() {
    clearSelection();
    path.length = 0;
    windowPanel.hidden = true;
    boards = initialBoards();
    draw();
    message("Drag or tap to move · R to rotate · Right-click a case to open it");
  }

  root.addEventListener("keydown", event => {
    if (event.altKey || event.ctrlKey || event.metaKey || event.target === layoutPicker) return;
    if (event.key === "Escape" || (event.key.toLowerCase() === "x" && path.length)) {
      tooltip.hidden = true;
      if (selection) cancel();
      else if (path.length) {
        path.pop();
        showContainer();
      }
    }
    if (!selection) return;
    if (event.key.toLowerCase() === "r" && !event.repeat) rotate();
    if (event.key.startsWith("Arrow")) {
      event.preventDefault();
      const board = Object.values(boards).find(entry => entry.grid === event.target) || selection.board;
      const start = target?.board === board ? target : board === selection.board ? selection.supply : { x: 0, y: 0 };
      const dx = Number(event.key === "ArrowRight") - Number(event.key === "ArrowLeft");
      const dy = Number(event.key === "ArrowDown") - Number(event.key === "ArrowUp");
      mark(board, Math.max(0, Math.min(board.rows[0].length - 1, start.x + dx)),
        Math.max(0, Math.min(board.rows.length - 1, start.y + dy)));
    }
    if (event.key === "Enter" && target && event.target.closest(".live-grid")) {
      event.preventDefault();
      commit();
    }
  });

  action("rotate").onclick = rotate;
  action("open").onclick = () => openContainer(selection.supply);
  action("cancel").onclick = () => cancel();
  action("reset").onclick = reset;
  action("back").onclick = () => { path.pop(); showContainer(); };
  action("close").onclick = () => { path.length = 0; showContainer(); };
  root.addEventListener("pointercancel", () => { if (pointer) cancel(); });
  window.addEventListener("blur", () => { if (pointer) cancel(); });
  if (root.contains(layoutPicker)) layoutPicker.addEventListener("change", reset);
  root.hidden = false;
  reset();
}

inventory(document.getElementById("loadout"), loadoutBoards);
document.getElementById("fallback").hidden = true;
inventory(document.getElementById("workbench"), workbenchBoards);
