# 🛠️ Problems

Look at the log of `api` first. When a setting is wrong, it says which one.

| 😕 What you see | 💡 What to do |
| --- | --- |
| `web` stops with "Crewlism can't start" | The next line names the setting that is missing or wrong |
| `api` says the database rejected the password | Put the right password in `DATABASE_URL`. Write `@ # / : %` as `%40 %23 %2F %3A %25` |
| `api` can't connect to the database | Use the **session pooler** string. The direct one needs IPv6, which many servers don't have |
| `api` says there is already an `organizations` table | That Supabase project is used for something else. Make a new one |
| Sign-up works, but pages show errors | `API_URL` must be exactly the address of `api`, and `APP_URL` the address in your browser |
| The link in the confirmation email opens the wrong page | Set the Site URL and Redirect URLs in [Supabase](SUPABASE.md) |
| No confirmation email | Supabase's own sender allows only a few per hour. Add your own SMTP server there |
| The admin console refuses you | Sign up with exactly `ADMIN_EMAIL`, confirm the email and wait a minute |
| The chat doesn't appear on your website | Add the website's domain to the deployment. `www.example.com` and `example.com` are two different ones |
| `worker` waits | It starts after `api` is healthy |
| The server runs out of memory | `voice` uses about 1 GB. Remove that service, or use a larger server |
