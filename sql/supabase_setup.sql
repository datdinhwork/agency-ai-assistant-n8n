-- Agency AI Assistant – Supabase setup
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run (choose "Run and enable RLS")

-- 1) Vector store for the knowledge base (SOPs + case studies)
create extension if not exists vector;

create table if not exists documents (
  id bigserial primary key,
  content text,
  metadata jsonb,
  embedding vector(1536)          -- OpenAI text-embedding-3-small
);

create or replace function match_documents (
  query_embedding vector(1536),
  match_count int default null,
  filter jsonb default '{}'
) returns table (id bigint, content text, metadata jsonb, similarity float)
language plpgsql
as $$
#variable_conflict use_column
begin
  return query
  select id, content, metadata,
         1 - (documents.embedding <=> query_embedding) as similarity
  from documents
  where metadata @> filter
  order by documents.embedding <=> query_embedding
  limit match_count;
end;
$$;

-- 2) Usage log (one row per request) for adoption KPIs
create table if not exists usage_log (
  id bigserial primary key,
  created_at timestamptz default now(),
  user_name text,
  request_type text,              -- 'question' | 'quotation'
  question text,
  approved boolean,               -- null for questions
  response_seconds numeric
);

-- 3) Row Level Security on, access only for the server-side service_role key
alter table documents enable row level security;
alter table usage_log enable row level security;

grant usage on schema public to service_role;
grant all on table public.documents to service_role;
grant all on table public.usage_log to service_role;
grant usage, select on all sequences in schema public to service_role;
grant execute on function public.match_documents to service_role;
