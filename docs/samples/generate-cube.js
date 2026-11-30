const fs = require("node:fs");
const path = require("node:path");

const outputPath = path.join(__dirname, "cube.stl");
const facets = [
  // Bottom (-Z)
  [[0, 0, -1], [0, 0, 0], [0, 20, 0], [20, 20, 0]],
  [[0, 0, -1], [0, 0, 0], [20, 20, 0], [20, 0, 0]],
  // Top (+Z)
  [[0, 0, 1], [0, 0, 20], [20, 0, 20], [20, 20, 20]],
  [[0, 0, 1], [0, 0, 20], [20, 20, 20], [0, 20, 20]],
  // Front (-Y)
  [[0, -1, 0], [0, 0, 0], [20, 0, 0], [20, 0, 20]],
  [[0, -1, 0], [0, 0, 0], [20, 0, 20], [0, 0, 20]],
  // Back (+Y)
  [[0, 1, 0], [0, 20, 0], [20, 20, 20], [20, 20, 0]],
  [[0, 1, 0], [0, 20, 0], [0, 20, 20], [20, 20, 20]],
  // Left (-X)
  [[-1, 0, 0], [0, 0, 0], [0, 0, 20], [0, 20, 20]],
  [[-1, 0, 0], [0, 0, 0], [0, 20, 20], [0, 20, 0]],
  // Right (+X)
  [[1, 0, 0], [20, 0, 0], [20, 20, 20], [20, 0, 20]],
  [[1, 0, 0], [20, 0, 0], [20, 20, 0], [20, 20, 20]],
];

const header = Buffer.alloc(80);
header.write("MeshSlicer 20mm calibration cube", "ascii");

const stl = Buffer.alloc(84 + facets.length * 50);
header.copy(stl, 0);
stl.writeUInt32LE(facets.length, 80);

let offset = 84;
for (const facet of facets) {
  const [normal, ...vertices] = facet;
  for (const value of [...normal, ...vertices.flat()]) {
    stl.writeFloatLE(value, offset);
    offset += 4;
  }
  stl.writeUInt16LE(0, offset);
  offset += 2;
}

fs.writeFileSync(outputPath, stl);
console.log(`Generated ${outputPath}`);
