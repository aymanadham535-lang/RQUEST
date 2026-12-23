create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null
);
create table public.messages (
  id bigint generated always as identity primary key,
  uid uuid not null default auth.uid() references public.profiles on delete cascade,
  text text not null check (char_length(text) <= 2000),
  file text,
  type text,
  created_at timestamptz not null default now()
);
create function public.new_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name) values (new.id, split_part(new.email, '@', 1));
  return new;
end $$;
create trigger on_signup after insert on auth.users
for each row execute function public.new_profile();
insert into public.profiles (id, name)
select id, split_part(email, '@', 1) from auth.users;

alter table public.profiles enable row level security;
alter table public.messages enable row level security;
grant select on public.profiles to authenticated;
grant select, insert on public.messages to authenticated;
create policy "read profiles" on public.profiles for select to authenticated using (true);
create policy "read messages" on public.messages for select to authenticated using (true);
create policy "send own" on public.messages for insert to authenticated with check (uid = auth.uid());
alter publication supabase_realtime add table public.messages;

insert into storage.buckets (id, name, public) values ('files', 'files', false);
create policy "read files" on storage.objects for select to authenticated using (bucket_id = 'files');
create policy "upload own" on storage.objects for insert to authenticated
with check (bucket_id = 'files' and (storage.foldername(name))[1] = auth.uid()::text);
