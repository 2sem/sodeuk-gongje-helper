-- Published, versioned 연말정산 rule sets. Public read-only data: no personal information is stored.
create table if not exists public.tax_rule_sets (
    id bigint generated always as identity primary key,
    tax_year int not null,
    version int not null,
    rules jsonb not null,
    is_published boolean not null default false,
    created_at timestamptz not null default now(),
    unique (tax_year, version)
);

alter table public.tax_rule_sets enable row level security;

-- Anyone (anon key) may read published rows; writes only via the dashboard / service role.
create policy "Published rule sets are readable"
    on public.tax_rule_sets for select
    to anon, authenticated
    using (is_published);

-- Newer projects do not auto-grant table access to the API roles.
grant select on public.tax_rule_sets to anon, authenticated;
