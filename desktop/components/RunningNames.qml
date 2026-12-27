import QtQuick

// The names of the programs that are running, wired up like a telephone exchange. Only seen inside the shadows.
// The shader reads the green channel.
Canvas {
    id: map

    required property var town
    property var programs: []     // [{name, pid, port}]

    renderStrategy: Canvas.Cooperative
    onProgramsChanged: requestPaint()
    onWidthChanged: requestPaint()

    function hash(text) {   // FNV-1a
        let h = 2166136261;
        for (let i = 0; i < text.length; i++)
            h = Math.imul(h ^ text.charCodeAt(i), 16777619);
        return h >>> 0;
    }

    // A program's place depends only on its name and pid, so it stays where it is while others come and go.
    function place(program) {
        const across = hash(program.name + program.pid);
        const down = hash(program.pid + program.name + "y");
        return {
            program: program,
            x: (0.05 + 0.90 * (across % 9973) / 9973) * width,
            y: (0.04 + 0.92 * (down % 9967) / 9967) * height,
            textSize: [13, 13, 13, 17, 17, 26, 44][across % 7]
        };
    }

    function nearest(spot, others) {
        const distance = other => (other.x - spot.x) ** 2 + (other.y - spot.y) ** 2;
        return others.reduce((best, other) => !best || distance(other) < distance(best) ? other : best, null);
    }

    onPaint: {
        const context = getContext("2d");
        const unit = town.unit;
        const spots = programs.map(place);
        context.reset();

        const line = (...corners) => {
            context.beginPath();
            context.moveTo(corners[0].x, corners[0].y);
            for (const corner of corners.slice(1))
                context.lineTo(corner.x, corner.y);
            context.stroke();
        };
        const write = (text, x, y, size) => {
            context.font = Math.round(size * unit) + "px '" + Wire.bitmap + "'";
            context.fillText(text, x, y);
        };

        context.lineWidth = unit;
        context.strokeStyle = "rgba(0, 255, 0, 0.34)";
        const pole = Qt.point(town.sx(0.872), town.sy(0.52));
        spots.forEach((spot, i) => {
            const neighbour = nearest(spot, spots.slice(0, i));
            if (neighbour)
                line(spot, Qt.point(spot.x, neighbour.y), neighbour);
            if (spot.program.port)   // it is talking to the network, which leaves through the pole
                line(spot, pole);
        });

        for (const spot of spots) {
            context.fillStyle = spot.textSize > 30 ? "rgba(0, 255, 0, 0.55)" : "rgba(0, 255, 0, 0.85)";
            context.fillRect(spot.x - 2 * unit, spot.y - 2 * unit, 4 * unit, 4 * unit);
            write(spot.program.name, spot.x + 7 * unit, spot.y - 5 * unit, spot.textSize);
            if (spot.textSize < 20) {
                const port = spot.program.port ? "  → :" + spot.program.port : "";
                write(spot.program.pid + port, spot.x + 7 * unit, spot.y + 9 * unit, 11);
            }
        }
    }
}
