import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { marks, moves, notation } from "../../site/game.js";

const root = fileURLToPath(new URL("../..", import.meta.url));
const read = (path) => readFileSync(root + path, "utf8");
const pages = readdirSync(root + "site").filter((name) => name.endsWith(".html"));

test("Vercel builds the site folder from the repository root", () => {
  const config = JSON.parse(read("vercel.json"));
  assert.equal(config.outputDirectory, "site");
  assert.ok(existsSync(root + "site/index.html"));
  assert.ok(config.headers[0].headers.some((header) => header.key === "Content-Security-Policy"));
  assert.ok(!existsSync(root + "site/vercel.json"), "one config, at the root");
});

test("has a page for a wrong address", () => {
  assert.ok(pages.includes("404.html"));
});

test("asks for the not-found page's files from the root, as it is served at any depth", () => {
  for (const [, address] of read("site/404.html").matchAll(/(?:src|href|srcset)="([^"]+)"/g)) {
    assert.match(address, /^(\/|https:|#)/, address);
  }
});

test("asks for no file that is not there", () => {
  for (const page of pages) {
    for (const [, address] of read("site/" + page).matchAll(/(?:src|href|srcset)="([^"]+)"/g)) {
      if (/^(https:|mailto:|#)/.test(address)) continue;
      const path = address.split("#")[0].replace(/^\//, "") || "index";
      assert.ok(existsSync(root + "site/" + path) || existsSync(root + `site/${path}.html`), `${page}: ${address}`);
    }
  }
});

test("points every link within a page at something on it", () => {
  for (const page of pages) {
    const html = read("site/" + page);
    for (const [, id] of html.matchAll(/href="#([^"]+)"/g)) assert.match(html, new RegExp(`id="${id}"`), `${page}: #${id}`);
  }
});

test("keeps to the content security policy: no inline script or style", () => {
  for (const page of pages) {
    const html = read("site/" + page);
    assert.doesNotMatch(html, /<style|\sstyle="|\son[a-z]+="|<script(?![^>]*\ssrc=)/, page);
  }
});

test("writes each move the way a score sheet does", () => {
  assert.equal(notation(0), "");
  assert.equal(notation(1), "1. e4");
  assert.equal(notation(12), "6... Nf6?");
  assert.equal(notation(31), "16. Qb8+!!");
  assert.equal(notation(33), "17. Rd8#");
});

test("puts every chapter on a move that has a mark, in the order of the game", () => {
  const chapters = [...read("site/index.html").matchAll(/data-ply="(\d+)"/g)].map((match) => Number(match[1]));
  assert.deepEqual(chapters, [12, 19, 25, 31, 33]);
  for (const ply of chapters) assert.ok(marks[ply], `no mark on ply ${ply}`);
});

test("prints in each chapter the move it stands on", () => {
  const html = read("site/index.html");
  for (const [, ply, written] of html.matchAll(/data-ply="(\d+)"[\s\S]*?<span class="notation">([\s\S]*?)<\/span>/g)) {
    assert.equal(written.replace(/<[^>]+>/g, "").trim(), notation(Number(ply)));
  }
});

test("marks only moves that are in the game", () => {
  for (const ply of Object.keys(marks).map(Number)) assert.ok(ply >= 1 && ply <= moves.length);
  assert.equal(marks[33], "#");
});

test("asks nothing of another host", () => {
  for (const name of readdirSync(root + "site").filter((name) => /\.(html|css|js)$/.test(name))) {
    const loads = read("site/" + name).match(/(src=|srcset=|url\(|import[^;]*from |new Audio\()\s*["'`]?https?:[^"'`)]*/g);
    assert.deepEqual(loads ?? [], [], name);
  }
});

test("has every sound and picture that the scripts name", () => {
  for (const name of readdirSync(root + "site").filter((name) => name.endsWith(".js"))) {
    for (const [, path] of read("site/" + name).matchAll(/["'`]((?:img|sounds)\/[\w./-]+\.\w+)["'`#]/g)) {
      assert.ok(existsSync(root + "site/" + path), `${name}: ${path}`);
    }
  }
});

test("says what the download weighs", () => {
  assert.match(read("site/index.html"), /138 MB/);
});
