const dir = import.meta.dir;
Bun.serve({
  port: 49345,
  fetch(req) {
    const url = new URL(req.url);
    let path = decodeURIComponent(url.pathname);
    if (path === "/") path = "/index.html";
    const file = Bun.file(dir + path);
    return new Response(file);
  }
});
console.log("Prime OS preview server on http://127.0.0.1:49345");