export class DashboardState {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === "/heartbeat" && request.method === "POST") {
      const body = await request.json();
      const id = String(body.accountId || "").slice(0, 32);
      const username = String(body.username || "").replace(/[\r\n@<>]/g, "").slice(0, 32);
      if (!id || !username) return Response.json({ error: "accountId and username are required" }, { status: 400 });
      const users = await this.ctx.storage.get("users") || {};
      users[id] = {
        username,
        displayName: String(body.displayName || username).replace(/[\\r\\n@<>]/g, "").slice(0, 32),
        version: String(body.version || "unknown").slice(0, 16),
        status: String(body.status || "Running").replace(/[\\r\\n@<>]/g, "").slice(0, 32),
        gameName: String(body.gameName || "Bubble Gum Simulator INFINITY").replace(/[\\r\\n@<>]/g, "").slice(0, 80),
        placeId: String(body.placeId || "unknown").slice(0, 24),
        headshotUrl: /^https:\/\//i.test(String(body.headshotUrl || "")) ? String(body.headshotUrl).slice(0, 500) : "",
        lastSeen: Date.now()
      };
      await this.ctx.storage.put("users", users);
      const result = await this.render();
      return Response.json({ ok: true, active: Object.keys(result.users).length, discordUpdated: result.ok });
    }

    if (url.pathname === "/heartbeat" && request.method === "DELETE") {
      const body = await request.json();
      const id = String(body.accountId || "").slice(0, 32);
      const users = await this.ctx.storage.get("users") || {};
      delete users[id];
      await this.ctx.storage.put("users", users);
      const result = await this.render();
      return Response.json({ ok: true, active: Object.keys(result.users).length, discordUpdated: result.ok });
    }

    if (url.pathname === "/cleanup" && request.method === "POST") {
      const result = await this.render();
      return Response.json({ ok: true, active: Object.keys(result.users).length, discordUpdated: result.ok });
    }

    return new Response("Not found", { status: 404 });
  }

  async render() {
    const users = await this.ctx.storage.get("users") || {};
    const now = Date.now();
    for (const [id, user] of Object.entries(users)) {
      if (!user || now - Number(user.lastSeen || 0) > 180000) delete users[id];
    }
    await this.ctx.storage.put("users", users);

    const list = Object.values(users).sort((a, b) => a.username.localeCompare(b.username));
    const components = [
      { type: 10, content: "# BGSIScript · Live Users" },
      { type: 10, content: `**${list.length}** active account${list.length === 1 ? "" : "s"} · Updated <t:${Math.floor(now / 1000)}:R>` },
      { type: 14, divider: true, spacing: 2 }
    ];

    if (!list.length) {
      components.push({ type: 10, content: "_Nobody is using BGSIScript right now._" });
    } else {
      for (const user of list.slice(0, 20)) {
        const lines = [
          `### ${user.displayName && user.displayName !== user.username ? user.displayName + " · " : ""}${user.username}`,
          `Version **${user.version}** · ${user.status || "Running"}`,
          user.gameName || "Bubble Gum Simulator INFINITY",
          `Place: ${user.placeId || "Unknown"}`
        ];
        const section = { type: 9, components: [{ type: 10, content: lines.join("\\n") }] };
        if (user.headshotUrl && /^https:\/\//i.test(user.headshotUrl)) {
          section.accessory = { type: 11, media: { url: user.headshotUrl }, description: user.username + " Roblox headshot" };
        }
        components.push(section);
        components.push({ type: 14, divider: true, spacing: 1 });
      }
      if (list.length > 20) components.push({ type: 10, content: `_And ${list.length - 20} more active accounts._` });
    }

    components.push({ type: 10, content: "Accounts appear while **Share Active Session** is enabled. Entries expire after 3 minutes without a heartbeat." });
    const payload = { flags: 32768, components: [{ type: 17, accent_color: 3447003, components }] };

    const webhook = this.env.DISCORD_WEBHOOK_URL;
    const messageId = this.env.DASHBOARD_MESSAGE_ID;
    if (!webhook || !messageId) return { ok: false, users };
    const response = await fetch(`${webhook.replace(/\\/$/, "")}/messages/${messageId}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    return { ok: response.ok, status: response.status, users };
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname !== "/heartbeat") return new Response("Not found", { status: 404 });
    if (request.method !== "POST" && request.method !== "DELETE") return new Response("Method not allowed", { status: 405 });
    const supplied = request.headers.get("Authorization") || "";
    if (!env.API_SECRET || supplied !== `Bearer ${env.API_SECRET}`) return new Response("Unauthorized", { status: 401 });
    const id = env.DASHBOARD.idFromName("bgsiscript-live-dashboard");
    return env.DASHBOARD.get(id).fetch(request);
  },

  async scheduled(controller, env) {
    const id = env.DASHBOARD.idFromName("bgsiscript-live-dashboard");
    await env.DASHBOARD.get(id).fetch("https://dashboard.internal/cleanup", { method: "POST" });
  }
};
