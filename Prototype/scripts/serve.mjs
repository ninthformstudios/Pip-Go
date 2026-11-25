import { createServer } from "node:http";
import { readFile, stat } from "node:fs/promises";
import { extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const requestedPort = Number(process.env.PORT ?? 4173);
const mimeTypes = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
};

const server = createServer(async (request, response) => {
  try {
    const url = new URL(request.url ?? "/", "http://localhost");
    const relativePath = url.pathname === "/" ? "index.html" : decodeURIComponent(url.pathname.slice(1));
    const registryRequest = relativePath === "module-registry.json";
    const candidate = registryRequest ? fileURLToPath(new URL("../../Apps/PipGoWatch/Resources/module-registry.json", import.meta.url)) : normalize(join(root, relativePath));
    if (!registryRequest && !candidate.startsWith(root)) throw new Error("Path outside prototype root");
    const info = await stat(candidate);
    const filePath = info.isDirectory() ? join(candidate, "index.html") : candidate;
    const data = await readFile(filePath);
    response.writeHead(200, {
      "Content-Type": mimeTypes[extname(filePath)] ?? "application/octet-stream",
      "Cache-Control": "no-store",
    });
    response.end(data);
  } catch {
    response.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    response.end("Not found");
  }
});

server.listen(requestedPort, "127.0.0.1", () => {
  console.log(`PIP-GO prototype: http://127.0.0.1:${server.address().port}`);
});
