// The new tab page: every bookmark in Firefox's "Bookmarks Toolbar" folder is a bird on a wire.
//
// A page cannot read bookmarks by itself. denchu.cfg writes them to bookmarks.js beside this file, which calls
// showBookmarks() below.

const WIRES = 4;
const BIRD_WIDTH = 124;

let bookmarks = [];

// The point at `position` (0 = left edge, 1 = right edge) on one of the wires.
function pointOnWire(wire, position) {
    const left = innerHeight * (0.14 + wire * 0.135);
    const right = innerHeight * (0.1 + wire * 0.155);
    const sag = innerHeight * (0.045 + 0.012 * wire);
    return {
        x: innerWidth * position,
        y: left + (right - left) * position + 4 * sag * position * (1 - position),
    };
}

function drawWires() {
    const paths = [];
    for (let wire = 0; wire < WIRES; wire++) {
        const points = [];
        for (let step = 0; step <= 50; step++) {
            const { x, y } = pointOnWire(wire, step / 50);
            points.push(`${x.toFixed(1)} ${y.toFixed(1)}`);
        }
        paths.push(`<path d="M${points.join("L")}"/>`);
    }
    document.getElementById("wires").innerHTML = paths.join("");
}

// A number from 0 to 1 that is always the same for the same text, so birds do not change places between visits.
function steadyRandom(text) {
    let hash = 7;
    for (const letter of text) hash = (hash * 31 + letter.charCodeAt(0)) % 9973;
    return hash / 9973;
}

function makeBird(bookmark, wire, position) {
    const { x, y } = pointOnWire(wire, position);
    const bird = document.createElement("a");
    bird.className = "bird";
    bird.classList.toggle("facing-right", steadyRandom(bookmark.url) > 0.5);
    bird.href = bookmark.url;
    bird.title = bookmark.url;
    bird.style.left = `${x}px`;
    bird.style.top = `${y}px`;
    bird.append(document.getElementById("crow").content.cloneNode(true));

    const name = document.createElement("span");
    name.textContent = bookmark.title;
    bird.append(name);
    return bird;
}

// Fills the wires from the top, in the order of the bookmarks, spaced out unevenly the way birds sit.
function drawBirds() {
    const roomPerWire = Math.floor((innerWidth * 0.9) / BIRD_WIDTH);
    const perWire = Math.min(roomPerWire, Math.max(3, Math.ceil(bookmarks.length / WIRES)));

    const birds = bookmarks.slice(0, perWire * WIRES).map((bookmark, index) => {
        const wire = Math.floor(index / perWire);
        const slot = 0.9 / perWire;
        const spare = Math.max(0, slot - BIRD_WIDTH / innerWidth);
        const nudge = (steadyRandom(bookmark.url + wire) - 0.5) * spare;
        return makeBird(bookmark, wire, 0.05 + slot * ((index % perWire) + 0.5) + nudge);
    });
    document.getElementById("birds").replaceChildren(...birds);

    document.getElementById("hint").textContent = bookmarks.length
        ? "Ctrl+D adds a page, Ctrl+Shift+O edits them"
        : "Bookmark a page with Ctrl+D and it will sit here";
}

function drawClock() {
    const now = new Date();
    const time = now.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
    const date = now.toLocaleDateString([], { weekday: "long", day: "numeric", month: "long" });
    document.getElementById("clock").innerHTML = `${time}<small>${date}</small>`;
}

function draw() {
    drawWires();
    drawBirds();
}

// Called by the script that denchu.cfg writes.
function showBookmarks(list) {
    bookmarks = list;
    draw();
}

function loadBookmarks() {
    const script = document.createElement("script");
    script.src = `bookmarks.js?${Date.now()}`;
    script.onload = () => script.remove();
    script.onerror = () => {
        // at the very first start the file may not be there yet
        script.remove();
        setTimeout(loadBookmarks, 700);
    };
    document.head.append(script);
}

draw();
drawClock();
loadBookmarks();
setInterval(drawClock, 5000);
addEventListener("resize", draw);
addEventListener("focus", loadBookmarks);
