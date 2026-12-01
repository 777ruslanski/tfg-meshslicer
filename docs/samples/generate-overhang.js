const fs = require("node:fs");
const path = require("node:path");

const outputPath = path.resolve(
  process.argv[2] || path.join(__dirname, "overhang.stl"),
);
const depth = 10;
const polygon = [
  [0, 0],
  [10, 0],
  [10, 25],
  [35, 25],
  [35, 30],
  [0, 30],
];
const facets = [];

function addTriangle(a, b, c) {
  const ab = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
  const ac = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
  const normal = [
    ab[1] * ac[2] - ab[2] * ac[1],
    ab[2] * ac[0] - ab[0] * ac[2],
    ab[0] * ac[1] - ab[1] * ac[0],
  ];
  const magnitude = Math.hypot(...normal);
  facets.push([
    normal.map((component) => component / magnitude),
    a,
    b,
    c,
  ]);
}

function addCapRectangle(x0, x1, z0, z1, y, reversed = false) {
  const corners = [
    [x0, y, z0],
    [x1, y, z0],
    [x1, y, z1],
    [x0, y, z1],
  ];
  const orderedCorners = reversed
    ? [corners[0], corners[3], corners[2], corners[1]]
    : corners;
  addTriangle(orderedCorners[0], orderedCorners[1], orderedCorners[2]);
  addTriangle(orderedCorners[0], orderedCorners[2], orderedCorners[3]);
}

for (const [y, reversed] of [[0, false], [depth, true]]) {
  addCapRectangle(0, 10, 0, 30, y, reversed);
  addCapRectangle(10, 35, 25, 30, y, reversed);
}

for (let index = 0; index < polygon.length; index += 1) {
  const start = polygon[index];
  const end = polygon[(index + 1) % polygon.length];
  const startFront = [start[0], 0, start[1]];
  const endFront = [end[0], 0, end[1]];
  const startBack = [start[0], depth, start[1]];
  const endBack = [end[0], depth, end[1]];

  addTriangle(endFront, startFront, startBack);
  addTriangle(endFront, startBack, endBack);
}

const header = Buffer.alloc(80);
header.write("MeshSlicer overhang support validation model", "ascii");

const stl = Buffer.alloc(84 + facets.length * 50);
header.copy(stl, 0);
stl.writeUInt32LE(facets.length, 80);

let offset = 84;
for (const [normal, ...vertices] of facets) {
  for (const value of [...normal, ...vertices.flat()]) {
    stl.writeFloatLE(value, offset);
    offset += 4;
  }
  stl.writeUInt16LE(0, offset);
  offset += 2;
}

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, stl);
console.log(`Generated ${outputPath}`);
