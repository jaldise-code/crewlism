# 🐳 Install on your own server

For a server with nothing else on ports 80 and 443. HTTPS certificates are made for you.

### 1. 🗄️ Prepare Supabase

Follow [Prepare Supabase](SUPABASE.md) and keep the four values ready.

### 2. 🌐 Point four names at the server

Such as `app.example.com`, `admin.example.com`, `docs.example.com` and `api.example.com`.

### 3. 📥 Get Crewlism

Install [Docker](https://docs.docker.com/engine/install/), then:

```bash
git clone https://github.com/jaldise-code/crewlism.git
cd crewlism
cp .env.example .env
chmod 600 .env
```

### 4. 🔑 Fill in `.env`

Fill in everything in the first part of the file. Make the two encryption keys with:

```bash
echo "CREDENTIAL_KEYS=1:$(openssl rand -base64 32)"
echo "SESSION_SIGNING_KEY=$(openssl rand -base64 32)"
```

Paste both lines over the empty ones, and **keep a copy in a password manager**.

### 5. 🚀 Start

```bash
docker compose -f docker-compose.server.yml up -d --build
```

Open `https://app.example.com/sign-up`, use the address from `ADMIN_EMAIL` and confirm the email. Within a minute you are the administrator.

## 🧰 Useful commands

| | What | Command |
| --- | --- | --- |
| 👀 | See what runs | `docker compose -f docker-compose.server.yml ps` |
| 📜 | Read the log | `docker compose -f docker-compose.server.yml logs -f api worker` |
| ⬆️ | Update | `git pull && docker compose -f docker-compose.server.yml up -d --build` |
| ⏹️ | Stop | `docker compose -f docker-compose.server.yml down` |
