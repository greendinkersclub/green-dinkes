-- V4.9 targeted performance and Live Score integrity
set local lock_timeout='5s';
create index if not exists gdc_members_v49_reviewed_by_idx on public.gdc_members(reviewed_by);
create index if not exists gdc_v32_events_v49_match_id_idx on public.gdc_v32_events(match_id);
create index if not exists gdc_v33_awards_v49_team_id_idx on public.gdc_v33_awards(team_id);
create index if not exists gdc_v33_events_v49_tour_id_idx on public.gdc_v33_events(tour_id);
create index if not exists gdc_v33_fixtures_v49_tour_id_team_a_idx on public.gdc_v33_fixtures(tour_id,team_a);
create index if not exists gdc_v33_fixtures_v49_tour_id_team_b_idx on public.gdc_v33_fixtures(tour_id,team_b);
create index if not exists gdc_v34_events_v49_challenge_id_idx on public.gdc_v34_events(challenge_id);
CREATE OR REPLACE FUNCTION public.gdc_v32_submit(p_id uuid, p_a integer, p_b integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who text:=public.gdc_v32_role(); m public.gdc_v32_matches%rowtype;
begin
 if who is null then raise exception 'Tai khoan chua hoat dong'; end if;
 perform pg_advisory_xact_lock(63203201);
 select * into m from public.gdc_v32_matches where id=p_id for update;
 if not found then raise exception 'Khong tim thay tran'; end if;
 if who not in ('admin','organizer') and not (auth.uid()=any(m.team_a||m.team_b) or (m.referee_id is not null and m.referee_id=auth.uid() and not(auth.uid()=any(m.team_a||m.team_b)))) then raise exception 'Khong co quyen nhap diem tran nay'; end if;
 if exists(select 1 from public.gdc_v47_live l where l.match_id=p_id and l.phase='live') then
  if who not in ('admin','organizer') and m.referee_id is distinct from auth.uid() then raise exception 'Tran dang Live Score; chi nguoi dieu hanh duoc gui ket qua' using errcode='42501'; end if;
  if not exists(select 1 from public.gdc_v47_live l where l.match_id=p_id and l.score_a=p_a and l.score_b=p_b) then raise exception 'Ty so phai khop Live Score'; end if;
 end if;
 if m.status='pending' and m.score_a=p_a and m.score_b=p_b and m.submitted_by=auth.uid() then return; end if;
 if m.status not in ('scheduled','rejected') or now()<m.starts_at then raise exception 'Tran chua bat dau hoac da gui ket qua'; end if;
 if p_a is null or p_b is null or least(p_a,p_b)<0 or greatest(p_a,p_b)>99 or greatest(p_a,p_b)<>greatest(m.target,least(p_a,p_b)+2) or abs(p_a-p_b)<2 then raise exception 'Ty so sai: cham muc tieu, cach 2'; end if;
 update public.gdc_v32_matches set status='pending',score_a=p_a,score_b=p_b,submitted_by=auth.uid(),submitted_at=now(),reviewed_at=null,reviewed_by=null where id=p_id;
 insert into public.gdc_v32_events(match_id,actor,action,score_a,score_b) values(p_id,auth.uid(),'submitted',p_a,p_b);
end; $function$;
CREATE OR REPLACE FUNCTION public.gdc_v47_action(p_match uuid, p_request uuid, p_expected integer, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.gdc_v32_matches%rowtype; l public.gdc_v47_live%rowtype; e public.gdc_v47_events%rowtype; who text:=public.gdc_v32_role(); uid uuid:=auth.uid(); a integer; b integer; win boolean;
begin
 if uid is null or who is null then raise exception 'Tai khoan chua hoat dong' using errcode='42501'; end if;
 if p_match is null or p_request is null or p_expected is null or p_expected<0 or p_action is null or p_action not in ('start','a_plus','b_plus','a_minus','b_minus','finish') then raise exception 'Yeu cau khong hop le'; end if;
 perform pg_advisory_xact_lock(63203201);
 select * into m from public.gdc_v32_matches where id=p_match for update;
 if not found then raise exception 'Tran khong ton tai'; end if;
 if who not in ('admin','organizer') and not(m.referee_id is not distinct from uid and not(uid=any(m.team_a||m.team_b))) then raise exception 'Chi Admin/BTC hoac trong tai duoc phan cong' using errcode='42501'; end if;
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
   if not win or greatest(a,b)<>greatest(m.target,least(a,b)+2) then raise exception 'Ty so ket thuc khong hop le; sua diem truoc khi gui'; end if;
   perform public.gdc_v32_submit(p_match,a,b);
   l.phase:='submitted';
  end if;
 end if;
 if a not between 0 and 99 or b not between 0 and 99 then raise exception 'Ty so ngoai pham vi 0-99'; end if;
 update public.gdc_v47_live set score_a=a,score_b=b,phase=l.phase,revision=l.revision+1,updated_at=now(),updated_by=uid where match_id=p_match returning * into l;
 insert into public.gdc_v47_events(request_id,match_id,actor,action,expected_revision,new_revision,score_a,score_b) values(p_request,p_match,uid,p_action,p_expected,l.revision,a,b);
 return jsonb_build_object('match_id',l.match_id,'score_a',l.score_a,'score_b',l.score_b,'revision',l.revision,'phase',l.phase,'duplicate',false);
end; $function$;
notify pgrst,'reload schema';
