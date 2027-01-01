# 🗄️ Prepare Supabase

Do this once, before you install. Use a **new, empty** project from [supabase.com](https://supabase.com).

### 1. 📋 Copy four values

| Value | Where it is in Supabase | Setting |
| --- | --- | --- |
| Project URL | Project Settings, API | `SUPABASE_URL` |
| Publishable key, starts with `sb_publishable_` | Project Settings, API keys | `SUPABASE_PUBLISHABLE_KEY` |
| Secret key, starts with `sb_secret_` | Project Settings, API keys | `SUPABASE_SECRET_KEY` |
| **Session pooler** string, with your database password in it | The **Connect** button | `DATABASE_URL` |

> ⚠️ If the database password has characters such as `@ # / : %`, write them as `%40 %23 %2F %3A %25` in `DATABASE_URL`.

### 2. 🔗 Allow your addresses

Under **Authentication, URL Configuration**:

- **Site URL:** `https://app.example.com`
- **Redirect URLs:** `https://app.example.com/**` and `https://admin.example.com/**`

### 3. ✉️ Check the sign-in settings

- Keep **Confirm email** on. It proves that the first administrator really owns their address.
- Turn on **TOTP** under Multi-Factor, so people can use two-step sign-in.
- Add your own SMTP server before real customers arrive. Supabase's own sender is only for testing.
