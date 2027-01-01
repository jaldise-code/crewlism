-- The built-in talking avatar and voice.
alter table public.ai_employees add column face_map jsonb; -- points of the face in avatar_image, written by the API only. Null means the photo stays still.
alter table public.calls drop constraint calls_voice_check;
alter table public.calls add constraint calls_voice_check check (voice in ('browser','provider','built_in'));
alter table public.calls drop constraint calls_avatar_check;
alter table public.calls add constraint calls_avatar_check check (avatar in ('portrait','live','built_in'));
