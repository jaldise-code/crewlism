<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.png">
  <img src="docs/logo-light.png" alt="Crewlism" width="300">
</picture>

### 🤖 AI employees for your business, on your own server

They learn your business, answer customers in chat and calls, and bring in a person when one is needed.

**A JALDiSE product**

[🚀 Install on Coolify](docs/COOLIFY.md) · [🐳 Install with Docker](docs/SERVER.md) · [🔑 Settings](docs/SETTINGS.md) · [🛠️ Problems](docs/TROUBLESHOOTING.md)

</div>

![The Crewlism home page](docs/home.png)

## 📦 What this repository is

The ready-to-run version of Crewlism: compiled apps, Docker files and setup guides. The source code isn't here.

## ✨ What it does

| | Feature | What you get |
| --- | --- | --- |
| 💬 | **Website chat** | One line of code, or the WordPress plugin. Works only on the domains you list |
| 📞 | **Calls with a talking avatar** | Use a ready portrait or your own photo. Voice is built in and runs on your server |
| 📚 | **Knowledge** | Files, web pages and typed answers. It answers from these and says so when it doesn't know |
| 🙋 | **People take over** | Questions it can't answer go to your team, and the reply returns to the same chat |
| 📅 | **Calendars** | Offers free times and books. Any calendar with a private iCal link, or Calendly |
| 🎫 | **Ticket systems** | Zendesk, Freshdesk, Jira Service Management, or any system that accepts email |
| 🔌 | **Other tools** | Shopify, WooCommerce, WordPress, HubSpot, Square, MCP servers and more |
| 🧠 | **Your own AI account** | OpenAI, Anthropic, Gemini, OpenRouter, or your own model server, with a backup model |
| 🛡️ | **Limits you set** | Read-only, Assisted or Authorized. Refunds and cancellations always wait for a person |
| 🔐 | **Two-step sign-in** | Each person can switch it on |

![A workspace with sample data](docs/workspace.png)

*A workspace with sample data.*

## ✅ What you need

- 🖥️ A Linux server with **2 CPUs and 4 GB of memory** or more
- 🌐 **Four addresses** that point to it, such as `app.`, `admin.`, `docs.` and `api.example.com`
- 🗄️ A **Supabase** project, new and empty. It holds accounts, data and files
- 🧠 A key from an **AI provider**. You add it inside the app, not here

## 🚀 Install

| You have | Follow | Time it takes you |
| --- | --- | --- |
| 🟣 Coolify | **[Coolify guide](docs/COOLIFY.md)** | 6 steps |
| 🐳 A plain server with Docker | **[Server guide](docs/SERVER.md)** | 5 steps |

The database is set up by itself on the first start, and brought up to date on every later one.

## 🧩 What runs

| | Service | Job | Public |
| --- | --- | --- | --- |
| 🏠 | `web` | Website and workspace | Yes |
| 🧑‍💼 | `admin` | Console for the person who runs the platform | Yes |
| 📖 | `docs` | Developer documentation | Yes |
| ⚙️ | `api` | Everything that changes data, and the AI's answers | Yes |
| 🔁 | `worker` | Imports, tickets, emails and alerts in the background | No |
| 🔊 | `voice` | The built-in voice. Uses about 1 GB of memory | No |
| ⏱️ | `redis` | Counts requests, to stop abuse | No |

```mermaid
flowchart LR
  V[Your customers] --> W[web] & A[api]
  T[Your team] --> W
  A --> R[redis] & S[voice]
  A & K[worker] --> D[(Supabase)]
  A & K --> P[Your AI provider]
```

## 🔒 Keep these safe

- 🗝️ **Back up `CREDENTIAL_KEYS`.** Without it, saved AI keys and passwords can't be read again.
- 🙈 **Never commit `.env`.** It is ignored by Git here.
- 🚫 **Never put the Supabase secret key in a field for the publishable key.** Crewlism refuses to start if it sees that.

## 📌 Good to know

- 🧪 Calendars, ticket systems, Stripe, Firebase and some other connections are tested against stand-ins, not yet with real accounts. Try yours
  before you rely on it.
- 🏢 This package starts with no plan limits. Selling paid plans needs prices in the database, which these guides don't cover.
- 📱 There is no phone app. The website works on phones.

## ⬆️ Update

On Coolify, press **Redeploy**. On your own server:

```bash
git pull
docker compose -f docker-compose.server.yml up -d --build
```

Back up the database first.

## 📄 Licence

No licence has been published yet. All rights are reserved by JALDiSE, so ask before you use, change or share it.
It includes open-source parts that keep their own licences.
