# BGSIScript live Discord dashboard

This Worker maintains one persistent Discord Components V2 message. It stores active opted-in accounts in a Durable Object and expires accounts after 3 minutes without a heartbeat.

## Deploy

1. Create a Cloudflare Worker project and copy this folder into it.
2. Run `npm install -D wrangler` and `npx wrangler deploy`.
3. Set the three secrets/variables:
   - `npx wrangler secret put API_SECRET` — a long random value shared with the script's Dashboard Relay Key setting.
   - `npx wrangler secret put DISCORD_WEBHOOK_URL` — the full Discord webhook URL for the dashboard channel. The existing dashboard message must have been created by this same webhook.
   - `DASHBOARD_MESSAGE_ID` is already configured in wrangler.toml.
4. Copy the deployed Worker URL into the script's Dashboard Relay URL setting. Paste the same API secret into Dashboard Relay Key on each account that opts in.

The Worker edits message 1579308704992591945; it does not create duplicate messages. Keep the Discord webhook URL private and do not put it in the Roblox script.

## API

- POST /heartbeat with accountId, username, version, placeId
- DELETE /heartbeat with accountId to remove an opted-out account
- Both require Authorization: Bearer <API_SECRET>
