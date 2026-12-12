# BGSIScript live Discord dashboard

This Worker maintains and edits one persistent Discord Components V2 message using a Durable Object. Every opted-in account updates its own presence record; the Worker combines all records and edits the configured message instead of creating duplicates.

## Configure and deploy

1. Deploy this Worker to Cloudflare with `npx wrangler deploy`.
2. Set Worker secrets:
   - `npx wrangler secret put API_SECRET` — a long random key shared with the script's **Dashboard Relay Key** setting.
   - `npx wrangler secret put DISCORD_WEBHOOK_URL` — the full Discord webhook URL that originally created the target message.
3. `DASHBOARD_MESSAGE_ID` is already set in `wrangler.toml` to `1581441079926853693`.
4. In BGSIScript's Webhook tab, set **Dashboard Relay URL** to the deployed Worker URL and **Dashboard Relay Key** to the same API_SECRET. Enable **Share Active Session** on each account you want listed.

The message is edited in place with Components V2. Accounts are grouped by session and rendered as styled single-line entries: **Display Name** (username) — 🥚 *Current Egg*. The Worker edits the configured Components V2 message with no accent color. Session grouping uses the supplied sessionId (or jobId fallback). No duplicate messages are created. Accounts expire after 3 minutes without a heartbeat.

Keep the Discord webhook URL in Cloudflare secrets, not in the Roblox script or public repository. The target message must have been created by this same webhook.

## API

- `POST /heartbeat` with `accountId`, `username`, `displayName`, `version`, `status`, `gameName`, `headshotUrl`, and `placeId`.
- `DELETE /heartbeat` with `accountId` removes an opted-out account.
- Both require `Authorization: Bearer <API_SECRET>`.
