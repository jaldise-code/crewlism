# 🔑 Settings

Change a setting, then deploy again. Nothing needs to be rebuilt by hand.

🙈 = secret. Never share it or show it in a browser.

## ✅ Required

| Setting | What it is |
| --- | --- |
| `SUPABASE_URL` | Your project's address, such as `https://abcd.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | The key that browsers may see |
| `SUPABASE_SECRET_KEY` 🙈 | The key for the server only |
| `DATABASE_URL` 🙈 | The session pooler string, with the password |
| `ADMIN_EMAIL` | The account with this confirmed email becomes the administrator. It works once, while there is no administrator |
| `APP_URL` `ADMIN_URL` `DOCS_URL` `API_URL` | The four addresses, with `https://` and no slash at the end |
| `CREDENTIAL_KEYS` 🙈 | Locks saved AI keys and passwords. Coolify makes it. **Back it up** |
| `SESSION_SIGNING_KEY` 🙈 | Signs chat sessions. Coolify makes it |

On your own server also set `APP_DOMAIN`, `ADMIN_DOMAIN`, `DOCS_DOMAIN` and `API_DOMAIN`: the same names without `https://`.

## ➕ Optional

| | To get | Set |
| --- | --- | --- |
| ✉️ | Email: invitations, calendar bookings, tickets by email | `SMTP_HOST` `SMTP_PORT` `SMTP_USERNAME` `SMTP_PASSWORD` 🙈 `SMTP_FROM` |
| 🔔 | Alerts in the browser | `FCM_SERVICE_ACCOUNT_B64` 🙈 and the five `NEXT_PUBLIC_FIREBASE_` values |
| 🧠 | One AI account that pays for everyone | `PLATFORM_AI_PROVIDER` (`openai`, `anthropic`, `gemini` or `openrouter`) `PLATFORM_AI_KEY` 🙈 `PLATFORM_AI_MODEL` |
| 🏠 | A live AI employee on the home page | `NEXT_PUBLIC_DEMO_AGENT_ID`, the public ID from Deployments |
| 🏢 | Limits on the free plan, if other businesses will sign up | `INSTALLATION_TYPE=customers` **before the first start**. The default is `own`, without limits |

`FCM_SERVICE_ACCOUNT_B64` is the whole service account file in one line: `base64 < file.json | tr -d '\n'`.

## 🔄 Change the encryption key

1. Set `CREDENTIAL_KEYS=1:<old key>,2:<new key>` and deploy.
2. Wait until the `worker` log says `re-encrypted`, with no errors.
3. Remove the old key and deploy again.
