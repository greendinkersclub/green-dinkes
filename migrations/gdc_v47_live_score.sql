-- GDC V4.7 Live Score Center. Apply only to the GDC Supabase project.
-- Daily singles/doubles; official results still follow gdc_v32_submit/review.
begin;
create table public.gdc_v47_live(
 match_id uuid primary key references public.gdc_v32_matches(id) on delete restrict,
 score_a integer not null default 0 check(score_a between 0 and 99),
 score_b integer not null default 0 check(score_b between 0 and 99),
 revision integer not null default 0 check(revision>=0),
 phase text not null default 'live' check(phase in ('live','submitted')),
 updated_at timestamptz not null default now(),
 updated_by uuid not null
);
create table public.gdc_v47_events(
 request_id uuid primary key,
 match_id uuid not null references public.gdc_v47_live(match_id) on delete restrict,
 actor uuid not null,
 action text not null check(action in ('start','a_plus','b_plus','a_minus','b_minus','finish')),
 expected_revision integer not null check(expected_revision>=0),
 new_revision integer not null check(new_revision=expected_revision+1),
 score_a integer not null check(score_a between 0 and 99),
 score_b integer not null check(score_b between 0 and 99),
 created_at timestamptz not null default now(),
 unique(match_id,new_revision)
);
alter table public.gdc_v47_live enable row level security;
alter table public.gdc_v47_events enable row level security;
revoke all on public.gdc_v47_live,public.gdc_v47_events from public,anon,authenticated;
grant select on public.gdc_v47_live to authenticated;
create policy gdc_v47_live_read on public.gdc_v47_live for select to authenticated
using ((select public.gdc_v32_role()) is not null and exists(select 1 from public.gdc_v32_matches m where m.id=match_id));
create function public.gdc_v47_action(p_match uuid,p_request uuid,p_expected integer,p_action text)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare m public.gdc_v32_matches%rowtype; l public.gdc_v47_live%rowtype; e public.gdc_v47_events%rowtype; who text:=public.gdc_v32_role(); uid uuid:=auth.uid(); a integer; b integer; win boolean;
begin
 if uid is null or who is null then raise exception 'Tai khoan chua hoat dong' using errcode='42501'; end if;
 if p_match is null or p_request is null or p_expected is null or p_expected<0 or p_action is null or p_action not in ('start','a_plus','b_plus','a_minus','b_minus','finish') then raise exception 'Yeu cau khong hop le'; end if;
 perform pg_advisory_xact_lock(63203201);
 select * into m from public.gdc_v32_matches where id=p_match for update;
 if not found then raise exception 'Tran khong ton tai'; end if;
 if who not in ('admin','organizer') and not(who='referee' and m.referee_id is not distinct from uid) then raise exception 'Chi Admin/BTC hoac trong tai duoc phan cong' using errcode='42501'; end if;
 select * into l from public.gdc_v47_live where match_id=p_match for update;
 select * into e from public.gdc_v47_events where request_id=p_request;
 if found then
  if e.match_id<>p_match or e.actor<>uid or e.action<>p_action or e.expected_revision<>p_expected then raise exception 'Ma yeu cau da dung'; end if;
  return jsonb_build_object('match_id',l.match_id,'score_a',l.score_a,'score_b',l.score_b,'revision',l.revision,'phase',l.phase,'duplicate',true);
 end if;
 if m.status not in ('scheduled','rejected') then raise exception 'Tran da gui ket qua, da duyet hoac da huy'; end if;
 if m.starts_at>now() then raise exception 'Chua den gio thi dau'; end if;
 if l.match_id is null then
  if p_action<>'start' or p_expected<>0 then raise exception 'Can bat dau tran'; end if;
  insert into public.gdc_v47_live(match_id,updated_by) values(p_match,uid) returning * into l;
 end if;
 if l.revision<>p_expected then raise exception 'Ty so da thay doi. Tai lai truoc khi thao tac' using errcode='40001'; end if;
 a:=l.score_a;b:=l.score_b;
 if p_action='start' then
  if l.revision<>0 and not(l.phase='submitted' and m.status='rejected') then raise exception 'Tran da bat dau'; end if;
  l.phase:='live';
 else
  if l.phase<>'live' then raise exception 'Can mo lai bang diem sau khi ket qua bi tu choi'; end if;
  win:=greatest(a,b)>=m.target and abs(a-b)>=2;
  if p_action in ('a_plus','b_plus') and win then raise exception 'Da du diem ket thuc. Xac nhan hoac sua diem'; end if;
  if p_action='a_plus' then a:=a+1;
  elsif p_action='b_plus' then b:=b+1;
  elsif p_action='a_minus' then a:=a-1;
  elsif p_action='b_minus' then b:=b-1;
  elsif p_action='finish' then
   if not win then raise exception 'Chua du diem ket thuc theo the le cham diem cach 2'; end if;
   perform public.gdc_v32_submit(p_match,a,b);
   l.phase:='submitted';
  end if;
 end if;
 if a not between 0 and 99 or b not between 0 and 99 then raise exception 'Ty so ngoai pham vi 0-99'; end if;
 update public.gdc_v47_live set score_a=a,score_b=b,phase=l.phase,revision=l.revision+1,updated_at=now(),updated_by=uid where match_id=p_match returning * into l;
 insert into public.gdc_v47_events(request_id,match_id,actor,action,expected_revision,new_revision,score_a,score_b) values(p_request,p_match,uid,p_action,p_expected,l.revision,a,b);
 return jsonb_build_object('match_id',l.match_id,'score_a',l.score_a,'score_b',l.score_b,'revision',l.revision,'phase',l.phase,'duplicate',false);
end; $fn$;
revoke all on function public.gdc_v47_action(uuid,uuid,integer,text) from public,anon,authenticated;
grant execute on function public.gdc_v47_action(uuid,uuid,integer,text) to authenticated;
notify pgrst,'reload schema';
commit;
