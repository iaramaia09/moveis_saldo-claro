-- Saldo Claro | instalar uma vez em projeto Supabase NOVO.
-- Todos os valores monetários são centavos. As exclusões são lógicas.
BEGIN;

create table public.categorias (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  sync_status text not null default 'synced' check (sync_status = 'synced'),
  changed_at timestamptz not null default clock_timestamp(),
  nome text not null check (char_length(trim(nome)) between 1 and 100),
  tipo text not null check (tipo in ('receita','despesa')),
  cor text not null,
  icone text not null,
  unique (id, user_id)
);

create index categorias_sync_idx on public.categorias(user_id, changed_at);
alter table public.categorias enable row level security;
create policy categorias_read on public.categorias for select to authenticated using (auth.uid() = user_id);
revoke all on public.categorias from anon, authenticated;
grant select on public.categorias to authenticated;

create table public.carteiras (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  sync_status text not null default 'synced' check (sync_status = 'synced'),
  changed_at timestamptz not null default clock_timestamp(),
  nome text not null check (char_length(trim(nome)) between 1 and 100),
  tipo text not null check (tipo in ('dinheiro','conta_corrente','poupanca','cartao')),
  saldo_inicial bigint not null,
  unique (id, user_id)
);

create index carteiras_sync_idx on public.carteiras(user_id, changed_at);
alter table public.carteiras enable row level security;
create policy carteiras_read on public.carteiras for select to authenticated using (auth.uid() = user_id);
revoke all on public.carteiras from anon, authenticated;
grant select on public.carteiras to authenticated;

create table public.transacoes (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  sync_status text not null default 'synced' check (sync_status = 'synced'),
  changed_at timestamptz not null default clock_timestamp(),
  categoria_id uuid not null,
  carteira_id uuid not null,
  valor bigint not null check (valor > 0),
  data timestamptz not null,
  descricao text not null check (char_length(trim(descricao)) between 1 and 200),
  comprovante_url text,
  unique (id, user_id),
  foreign key (categoria_id,user_id) references public.categorias(id,user_id),
  foreign key (carteira_id,user_id) references public.carteiras(id,user_id),
  check (comprovante_url is null or split_part(comprovante_url, '/', 1) = user_id::text)
);

create index transacoes_sync_idx on public.transacoes(user_id, changed_at);
alter table public.transacoes enable row level security;
create policy transacoes_read on public.transacoes for select to authenticated using (auth.uid() = user_id);
revoke all on public.transacoes from anon, authenticated;
grant select on public.transacoes to authenticated;

create table public.orcamentos (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  sync_status text not null default 'synced' check (sync_status = 'synced'),
  changed_at timestamptz not null default clock_timestamp(),
  categoria_id uuid not null,
  valor_limite bigint not null check (valor_limite > 0),
  mes_referencia text not null check (mes_referencia ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  unique (id, user_id),
  foreign key (categoria_id,user_id) references public.categorias(id,user_id)
);

create index orcamentos_sync_idx on public.orcamentos(user_id, changed_at);
alter table public.orcamentos enable row level security;
create policy orcamentos_read on public.orcamentos for select to authenticated using (auth.uid() = user_id);
revoke all on public.orcamentos from anon, authenticated;
grant select on public.orcamentos to authenticated;

create unique index orcamento_ativo_unico on public.orcamentos(user_id,categoria_id,mes_referencia) where deleted_at is null;

-- RPC de escrita: serializa alterações da mesma conta, valida propriedade e
-- integridade, e retorna a versão que prevaleceu. Empates: última escrita aceita.
create or replace function public.saldo_sync_apply(p_table text, p_row jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  rid uuid := (p_row->>'id')::uuid;
  old_row jsonb;
  result jsonb;
  incoming_time timestamptz := (p_row->>'updated_at')::timestamptz;
  deleting boolean := p_row->>'deleted_at' is not null;
  cols text;
  updates text;
begin
  if uid is null or (p_row->>'user_id')::uuid is distinct from uid then raise exception 'Usuário inválido'; end if;
  if p_table not in ('categorias','carteiras','transacoes','orcamentos') then raise exception 'Tabela inválida'; end if;
  if rid is null or incoming_time is null then raise exception 'Registro inválido'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text,0));
  execute format('select to_jsonb(t) from public.%I t where id = $1',p_table) into old_row using rid;
  if old_row is not null and (old_row->>'user_id')::uuid <> uid then raise exception 'Registro inválido'; end if;
  if old_row is null and deleting then return null; end if;
  if old_row is not null and (old_row->>'updated_at')::timestamptz > incoming_time then return old_row; end if;
  if p_table = 'categorias' then
    if old_row is not null and old_row->>'tipo' is distinct from p_row->>'tipo' then raise exception 'Tipo da categoria é imutável'; end if;
    if deleting and exists(select 1 from public.transacoes where user_id=uid and categoria_id=rid and deleted_at is null) then raise exception 'Categoria possui transações vinculadas'; end if;
    if deleting then
      update public.orcamentos set deleted_at=(p_row->>'deleted_at')::timestamptz, updated_at=greatest(updated_at,incoming_time), changed_at=clock_timestamp() where user_id=uid and categoria_id=rid and deleted_at is null;
    end if;
  elsif p_table = 'carteiras' then
    if deleting and exists(select 1 from public.transacoes where user_id=uid and carteira_id=rid and deleted_at is null) then raise exception 'Carteira possui transações vinculadas'; end if;
  elsif p_table = 'transacoes' and not deleting then
    if not exists(select 1 from public.categorias where id=(p_row->>'categoria_id')::uuid and user_id=uid and deleted_at is null) or not exists(select 1 from public.carteiras where id=(p_row->>'carteira_id')::uuid and user_id=uid and deleted_at is null) then raise exception 'Categoria ou carteira indisponível'; end if;
  elsif p_table = 'orcamentos' then
    if old_row is not null and (old_row->>'categoria_id' is distinct from p_row->>'categoria_id' or old_row->>'mes_referencia' is distinct from p_row->>'mes_referencia') then raise exception 'Categoria e mês do orçamento são imutáveis'; end if;
    if not deleting and not exists(select 1 from public.categorias where id=(p_row->>'categoria_id')::uuid and user_id=uid and tipo='despesa' and deleted_at is null) then raise exception 'Orçamento requer categoria de despesa ativa'; end if;
  end if;
  p_row := p_row || jsonb_build_object('user_id',uid,'sync_status','synced','changed_at',clock_timestamp());
  if old_row is not null then p_row := p_row || jsonb_build_object('created_at',old_row->>'created_at'); end if;
  case p_table

    when 'categorias' then cols := 'id,user_id,created_at,updated_at,deleted_at,sync_status,changed_at,nome,tipo,cor,icone'; updates := 'updated_at=excluded.updated_at,deleted_at=excluded.deleted_at,sync_status=excluded.sync_status,changed_at=excluded.changed_at,nome=excluded.nome,tipo=excluded.tipo,cor=excluded.cor,icone=excluded.icone';

    when 'carteiras' then cols := 'id,user_id,created_at,updated_at,deleted_at,sync_status,changed_at,nome,tipo,saldo_inicial'; updates := 'updated_at=excluded.updated_at,deleted_at=excluded.deleted_at,sync_status=excluded.sync_status,changed_at=excluded.changed_at,nome=excluded.nome,tipo=excluded.tipo,saldo_inicial=excluded.saldo_inicial';

    when 'transacoes' then cols := 'id,user_id,created_at,updated_at,deleted_at,sync_status,changed_at,categoria_id,carteira_id,valor,data,descricao,comprovante_url'; updates := 'updated_at=excluded.updated_at,deleted_at=excluded.deleted_at,sync_status=excluded.sync_status,changed_at=excluded.changed_at,categoria_id=excluded.categoria_id,carteira_id=excluded.carteira_id,valor=excluded.valor,data=excluded.data,descricao=excluded.descricao,comprovante_url=excluded.comprovante_url';

    when 'orcamentos' then cols := 'id,user_id,created_at,updated_at,deleted_at,sync_status,changed_at,categoria_id,valor_limite,mes_referencia'; updates := 'updated_at=excluded.updated_at,deleted_at=excluded.deleted_at,sync_status=excluded.sync_status,changed_at=excluded.changed_at,categoria_id=excluded.categoria_id,valor_limite=excluded.valor_limite,mes_referencia=excluded.mes_referencia';

  end case;
  execute format('insert into public.%1$I as t (%2$s) select %2$s from pg_catalog.jsonb_populate_record(null::public.%1$I,$1) where true on conflict(id) do update set %3$s returning to_jsonb(t)',p_table,cols,updates) into result using p_row;
  return result;
end;
$$;

-- Cursor gerado pelo servidor, independente do relógio do dispositivo. A trava
-- é compartilhada com saldo_sync_apply para evitar perder alterações concorrentes.
create or replace function public.saldo_sync_pull(p_since timestamptz default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); watermark timestamptz;
begin
  if uid is null then raise exception 'Autenticação obrigatória'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text,0));
  watermark := clock_timestamp();
  return jsonb_build_object('cursor',watermark,

    'categorias', (select coalesce(jsonb_agg(to_jsonb(x) order by changed_at,id),'[]'::jsonb) from public.categorias x where user_id=uid and (p_since is null or changed_at >= p_since) and changed_at <= watermark),
    'carteiras', (select coalesce(jsonb_agg(to_jsonb(x) order by changed_at,id),'[]'::jsonb) from public.carteiras x where user_id=uid and (p_since is null or changed_at >= p_since) and changed_at <= watermark),
    'transacoes', (select coalesce(jsonb_agg(to_jsonb(x) order by changed_at,id),'[]'::jsonb) from public.transacoes x where user_id=uid and (p_since is null or changed_at >= p_since) and changed_at <= watermark),
    'orcamentos', (select coalesce(jsonb_agg(to_jsonb(x) order by changed_at,id),'[]'::jsonb) from public.orcamentos x where user_id=uid and (p_since is null or changed_at >= p_since) and changed_at <= watermark)

  );
end;
$$;
revoke all on function public.saldo_sync_apply(text,jsonb) from public,anon;
revoke all on function public.saldo_sync_pull(timestamptz) from public,anon;
grant execute on function public.saldo_sync_apply(text,jsonb) to authenticated;
grant execute on function public.saldo_sync_pull(timestamptz) to authenticated;

-- Bucket privado. O primeiro segmento do caminho é o UUID do proprietário.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('comprovantes','comprovantes',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
create policy comprovantes_read on storage.objects for select to authenticated using (bucket_id='comprovantes' and (storage.foldername(name))[1]=auth.uid()::text);
create policy comprovantes_insert on storage.objects for insert to authenticated with check (bucket_id='comprovantes' and (storage.foldername(name))[1]=auth.uid()::text);
COMMIT;
