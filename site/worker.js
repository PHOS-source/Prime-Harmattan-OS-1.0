// Prime Harmattan OS website worker: serves the static preview as-is.
export default {
  async fetch(request, env) {
    return env.ASSETS.fetch(request);
  },
};
