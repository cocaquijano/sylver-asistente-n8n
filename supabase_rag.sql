-- =====================================================================
-- Proyecto final Coderhouse · SYLVER · Vector Store para el asistente (RAG)
-- Tabla y función que usa el nodo "Supabase Vector Store" de n8n.
-- Embeddings: Google gemini-embedding-001 (3072 dimensiones).
-- Se puede correr más de una vez.
-- =====================================================================
create extension if not exists vector with schema extensions;

create table if not exists public.documents (
  id        bigserial primary key,
  content   text,
  metadata  jsonb,
  embedding extensions.vector(3072)
);

create or replace function public.match_documents(
  query_embedding extensions.vector(3072),
  match_count int default null,
  filter jsonb default '{}'
) returns table (id bigint, content text, metadata jsonb, similarity float)
language plpgsql as $$
begin
  return query
  select d.id, d.content, d.metadata,
         1 - (d.embedding operator(extensions.<=>) query_embedding) as similarity
  from public.documents d
  where d.metadata @> filter
  order by d.embedding operator(extensions.<=>) query_embedding
  limit match_count;
end $$;

-- Solo el servidor (n8n con la clave secreta) usa esta tabla
alter table public.documents enable row level security;
revoke all on public.documents from anon, authenticated;
grant all on public.documents to service_role;
grant usage, select on sequence public.documents_id_seq to service_role;
revoke execute on function public.match_documents(extensions.vector, int, jsonb) from public, anon, authenticated;
grant execute on function public.match_documents(extensions.vector, int, jsonb) to service_role;

notify pgrst, 'reload schema';

select count(*) as documentos from public.documents;
