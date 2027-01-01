# 🟣 Install on Coolify

### 1. 🗄️ Prepare Supabase

Follow [Prepare Supabase](SUPABASE.md) and keep the four values ready.

### 2. ➕ Add the repository

In your Coolify project, add a new resource from a **public Git repository**:

| Field | Value |
| --- | --- |
| Repository | `https://github.com/jaldise-code/crewlism` |
| Branch | `main` |
| Build pack | **Docker Compose** |
| Compose file | `/docker-compose.yml` |

### 3. 🌐 Set four domains

Point the four names at your server first. Then enter them in Coolify **with the port at the end**. The port only tells Coolify where to send
visitors. They never see it.

| Service | Domain |
| --- | --- |
| `web` | `https://app.example.com:3000` |
| `admin` | `https://admin.example.com:3000` |
| `docs` | `https://docs.example.com:3000` |
| `api` | `https://api.example.com:8000` |

Leave `worker`, `voice` and `redis` without a domain.

### 4. 🔑 Fill in the settings

Under **Environment Variables**, fill in these five. Everything else is optional, see [Settings](SETTINGS.md).

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`
- `SUPABASE_SECRET_KEY`
- `DATABASE_URL`
- `ADMIN_EMAIL`, the address you will sign up with

Also set the addresses, **without** a port:

```
APP_URL=https://app.example.com
ADMIN_URL=https://admin.example.com
DOCS_URL=https://docs.example.com
API_URL=https://api.example.com
```

Coolify makes the two encryption keys by itself. **Copy `SERVICE_REALBASE64_32_CREDENTIALS` to a password manager after the first deploy.**

### 5. 🚀 Deploy

Press **Deploy**. The first time takes longest, because the voice is downloaded. `api` creates the tables, then `worker` starts.

### 6. 👋 Sign up

1. Open `https://app.example.com/sign-up` and use the address from `ADMIN_EMAIL`.
2. Confirm the email. Within a minute you are the administrator.
3. Open `https://admin.example.com` to check.

🎉 Now create your first AI employee. Something wrong? See [Problems](TROUBLESHOOTING.md).

## ❓ Questions

**Can I leave out the voice?** Yes. Remove the `voice` service from your copy. Calls then use the voice in the visitor's browser.

**Can Supabase run on Coolify too?** Crewlism needs only its addresses, its keys and a direct connection to its database. This has not been
tested with a Supabase that runs on Coolify.
