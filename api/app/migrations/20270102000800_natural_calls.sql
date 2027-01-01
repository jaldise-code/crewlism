-- Interruptions in calls. The caller's browser says how much of an answer was heard, and the next answer builds on that.
alter table public.messages add column heard text; -- null: all of it. Empty: none of it.
alter table public.calls add column turn int not null default 0; -- questions so far
alter table public.calls add column stopped int not null default -1; -- the last turn the caller interrupted
alter table public.calls add column heard text not null default ''; -- what was heard of that turn
alter table public.calls add column answer_id bigint references public.messages(id) on delete set null; -- the last saved answer
alter table public.calls add column answer_turn int not null default 0;
