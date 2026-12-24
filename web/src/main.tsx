import "@fontsource-variable/anybody/standard.css";
import "@fontsource-variable/hanken-grotesk/wght.css";
import "./styles/base.css";
import "./styles/home.css";
import "./styles/fever.css";
import "./styles/round.css";
import "./styles/how.css";
import { render } from "solid-js/web";
import { App } from "./app";

const root = document.getElementById("app");
if (root) render(() => <App />, root);

if (import.meta.env.PROD && "serviceWorker" in navigator) {
  navigator.serviceWorker.register("./sw.js").catch(() => {
    // Sin service worker la página funciona igual, solo que no abre sin internet.
  });
}
