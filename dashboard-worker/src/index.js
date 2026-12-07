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
        version: String(body.version || "unknown").slice(0, 16),
        placeId: String(body.placeId || "unknown").slice(0, 24),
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
    const lines = list.length
      ? list.map((u, i) => `**${i + 1}. ${u.username}** · ${u.version} · Place ${u.placeId}`).join("\n")
      : "_No opted-in accounts currently online._";
    const content = [
      "## BGSIScript — Live Accounts",
      `**${list.length}** active account${list.length === 1 ? "" : "s"}`,
      " ",
      lines,
      " ",
      `Last refreshed: <t:${Math.floor(now / 1000)}:R>`
    ].join("\n").slice(0, 3900);

    const payload = {
      flags: 32768,
      components: [{
        type: 17,
        accent_color: 3447003,
        components: [
          { type: 10, content },
          { type: 14, divider: true, spacing: 1 },
          { type: 10, content: "Accounts appear only while **Share Active Session** is enabled. Entries expire after 3 minutes without a heartbeat." }
        ]
      }]
    };

    const webhook = this.env.DISCORD_WEBHOOK_URL;
    const messageId = this.env.DASHBOARD_MESSAGE_ID;
    if (!webhook || !messageId) return { ok: false, users };
    const response = await fetch(`${webhook.replace(/\/$/, "")}/messages/${messageId}`, {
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
