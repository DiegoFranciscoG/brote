// Escribe el service worker con la lista exacta de archivos de esta versión. La página abre sin
// internet desde la segunda visita; los datos se piden siempre primero a la red.
import { createHash } from "node:crypto";
import type { Plugin } from "vite";

const EXTRA = ["./", "manifest.webmanifest", "llanta-64.png", "llanta-180.png"];

function worker(version: string, files: string[]): string {
  return `const CACHE = "brote-${version}";
const FILES = ${JSON.stringify(files)};
self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(FILES)).then(() => self.skipWaiting()));
});
self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => key.startsWith("brote-") && key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});
self.addEventListener("fetch", (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin) return;
  if (request.mode === "navigate" || url.pathname.endsWith("/datos/brote.json")) {
    event.respondWith(
      fetch(request)
        .then((response) => {
          if (response.ok) {
            const copy = response.clone();
            caches.open(CACHE).then((cache) => cache.put(request.mode === "navigate" ? "./" : request, copy));
          }
          return response;
        })
        .catch(() => caches.match(request.mode === "navigate" ? "./" : request, { ignoreSearch: true, ignoreVary: true }).then((hit) => hit ?? Response.error())),
    );
    return;
  }
  event.respondWith(caches.match(request, { ignoreVary: true }).then((hit) => hit ?? fetch(request)));
});
`;
}

export function offline(): Plugin {
  return {
    name: "brote-offline",
    apply: "build",
    generateBundle(_, bundle) {
      // Las letras de otros alfabetos y los dibujos grandes de pantalla ancha se guardan al usarse, no antes.
      const files = Object.keys(bundle)
        .filter((name) => name !== "index.html" && !/vietnamese|cyrillic|-ext-|-1600/.test(name))
        .sort();
      const all = [...EXTRA, "datos/brote.json", ...files];
      const version = createHash("sha256").update(JSON.stringify(all)).digest("hex").slice(0, 12);
      this.emitFile({ type: "asset", fileName: "sw.js", source: worker(version, all) });
    },
  };
}

const POLICY =
  "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'self'; manifest-src 'self'; worker-src 'self'; base-uri 'self'; form-action 'none'";

/** GitHub Pages no deja poner cabeceras: la política de contenido va dentro de la página. */
export function policy(): Plugin {
  return {
    name: "brote-policy",
    apply: "build",
    transformIndexHtml: () => [
      { tag: "meta", attrs: { "http-equiv": "Content-Security-Policy", content: POLICY }, injectTo: "head-prepend" },
    ],
  };
}
