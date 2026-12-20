-- PATCH-20: nomor WhatsApp guru (untuk mengirim PIN acak lewat WhatsApp oleh Bagian Pengajaran)
-- Dipisah dari tabel guru supaya HANYA admin yang bisa membaca/mengubahnya (tabel guru dibaca semua akun).
-- Isi nomor TIDAK disimpan di repo: diisi lewat aplikasi (Data Guru) atau skrip lokal di luar repo.

create table if not exists public.kontak_guru (
  kode       text primary key references public.guru(kode) on update cascade on delete cascade,
  no_wa      text check (no_wa is null or no_wa ~ '^62[0-9]{8,13}$'),   -- format internasional tanpa "+", mis. 6281234567890
  updated_at timestamptz not null default now()
);

alter table public.kontak_guru enable row level security;

drop policy if exists kontak_guru_admin on public.kontak_guru;
create policy kontak_guru_admin on public.kontak_guru for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

revoke all on public.kontak_guru from public, anon;
grant select, insert, update, delete on public.kontak_guru to authenticated;

create or replace function public.kontak_guru_waktu() returns trigger language plpgsql
  set search_path = public as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists trg_kontak_guru_waktu on public.kontak_guru;
create trigger trg_kontak_guru_waktu before update on public.kontak_guru for each row execute function public.kontak_guru_waktu();
