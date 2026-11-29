import load from "../../_build/js/release/build/server/server.js";

let handler;

export default {
  async fetch(request, env) {
    handler ??= load();
    return handler.fetch(request, env);
  },
  async scheduled(_controller, env) {
    handler ??= load();
    await handler.scheduled(env);
  },
};
