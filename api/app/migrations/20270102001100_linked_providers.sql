-- The list of integrations lives in the API's catalogue, which refuses unknown ones. A second copy here only blocked new ones.
alter table public.integrations drop constraint integrations_provider_check;
alter table public.integrations add constraint integrations_provider_check check (provider ~ '^[a-z][a-z0-9_]{1,39}$');
