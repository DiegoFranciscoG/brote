// Convierte las provincias de Natural Earth en trazos para la página. Simplifica los bordes una sola
// vez para las dos provincias que los comparten, así que no quedan huecos entre vecinas.
//   npm run map
import { readFileSync, writeFileSync } from "node:fs";
import { geoMercator, geoPath } from "d3-geo";
import { feature } from "topojson-client";
import { topology } from "topojson-server";
import { presimplify, quantile, simplify } from "topojson-simplify";

const source = JSON.parse(readFileSync(new URL("../../art/mapa/ecuador.geojson", import.meta.url)));
const raw = presimplify(topology({ provinces: source }, 1e5));
const slim = simplify(raw, quantile(raw, 0.62));
const provinces = feature(slim, slim.objects.provinces).features;

const mainland = provinces.filter((p) => p.properties.code !== "20");
const islands = provinces.filter((p) => p.properties.code === "20");
const collection = (features) => ({ type: "FeatureCollection", features });

const WIDTH = 640;
const HEIGHT = 700;
const land = geoPath(
  geoMercator().fitExtent(
    [
      [60, 8],
      [WIDTH - 8, HEIGHT - 8],
    ],
    collection(mainland),
  ),
);
// Galápagos queda a mil kilómetros: va en su propio recuadro, a otra escala.
const INSET = [2, 458, 124, 104];
const sea = geoPath(
  geoMercator().fitExtent(
    [
      [INSET[0] + 5, INSET[1] + 5],
      [INSET[0] + INSET[2] - 5, INSET[1] + INSET[3] - 5],
    ],
    collection(islands),
  ),
);

const round = (d) => d.replace(/-?\d+\.\d+/g, (n) => Number(n).toFixed(1).replace(/\.0$/, ""));
const shapes = provinces
  .map((p) => {
    const path = p.properties.code === "20" ? sea : land;
    const [x, y] = path.centroid(p);
    return { code: p.properties.code, d: round(path(p)), x: Math.round(x), y: Math.round(y) };
  })
  .sort((a, b) => a.code.localeCompare(b.code));

const out = { width: WIDTH, height: HEIGHT, inset: INSET, shapes };
writeFileSync(new URL("../src/home/map.json", import.meta.url), `${JSON.stringify(out)}\n`);
console.log(shapes.length, "provincias,", JSON.stringify(out).length, "bytes");
