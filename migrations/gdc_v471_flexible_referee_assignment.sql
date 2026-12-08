-- V4.7.1 match-scoped referee rights
CREATE OR REPLACE FUNCTION public.gdc_v32_create_match(p_id uuid, p_start timestamp with time zone, p_duration integer, p_court integer, p_target integer, p_a uuid[], p_b uuid[], p_referee uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
-- GDC V4.1 singles and doubles
declare who text:=public.gdc_v32_role(); ids uuid[]; old public.gdc_v32_matches%rowtype; na text[]; nb text[];
begin
 if who is null then raise exception 'Tai khoan chua hoat dong'; end if;
 if p_id is null or p_start is null or p_duration is null or p_court is null or p_target is null or p_a is null or p_b is null or cardinality(p_a) not in (1,2) or cardinality(p_b)<>cardinality(p_a) or array_ndims(p_a) is distinct from 1 or array_ndims(p_b) is distinct from 1 or array_lower(p_a,1) is distinct from 1 or array_lower(p_b,1) is distinct from 1 then raise exception 'Thieu thong tin tran'; end if;
 ids:=p_a||p_b;
 if (select count(distinct x) from unnest(ids) x)<>cardinality(ids) then raise exception 'VDV phai khac nhau'; end if;
 if who not in ('admin','organizer') and not (auth.uid()=any(ids)) then raise exception 'Chi duoc tao tran minh tham gia'; end if;
 if p_duration not between 10 and 180 or p_court not between 1 and 20 or p_target not in (11,15,21) then raise exception 'Thong so tran khong hop le'; end if;
 if p_referee is not null and (who not in ('admin','organizer') or p_referee=any(ids) or not exists(select 1 from public.gdc_members where id=p_referee and status='active')) then raise exception 'Trong tai khong hop le'; end if;
 -- Serialize booking / approval operations; overlapping court, players or referee cannot be double-booked.
 perform pg_advisory_xact_lock(63203201);
 select * into old from public.gdc_v32_matches where id=p_id;
 if found then
  if old.created_by=auth.uid() and old.starts_at=p_start and old.duration_min=p_duration and old.court=p_court and old.target=p_target and old.team_a=p_a and old.team_b=p_b and old.referee_id is not distinct from p_referee then return p_id; end if;
  raise exception 'Ma tran da ton tai';
 end if;
 if (p_start at time zone 'Asia/Ho_Chi_Minh')::date < (now() at time zone 'Asia/Ho_Chi_Minh')::date or p_start>now()+interval '365 days' then raise exception 'Chi lap lich tu hom nay den 365 ngay toi'; end if;
 if (select count(*) from public.gdc_members where id=any(ids) and status='active')<>cardinality(ids) then raise exception 'VDV phai duoc phe duyet'; end if;
 if exists(select 1 from public.gdc_v32_matches m where m.status<>'cancelled' and m.starts_at < p_start+make_interval(mins=>p_duration) and m.starts_at+make_interval(mins=>m.duration_min)>p_start and (m.court=p_court or (m.team_a||m.team_b||array[m.referee_id]) && (ids||array[p_referee]))) then raise exception 'Trung lich san, VDV hoac trong tai'; end if;
 select array_agg(coalesce(nullif(m.full_name,''),'GDC') order by t.ord) into na from unnest(p_a) with ordinality t(id,ord) join public.gdc_members m on m.id=t.id;
 select array_agg(coalesce(nullif(m.full_name,''),'GDC') order by t.ord) into nb from unnest(p_b) with ordinality t(id,ord) join public.gdc_members m on m.id=t.id;
 insert into public.gdc_v32_matches(id,starts_at,duration_min,court,target,team_a,team_b,names_a,names_b,referee_id,created_by) values(p_id,p_start,p_duration,p_court,p_target,p_a,p_b,na,nb,p_referee,auth.uid());
 insert into public.gdc_v32_events(match_id,actor,action) values(p_id,auth.uid(),'created'); return p_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.gdc_v32_review(p_id uuid, p_approve boolean, p_expected timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
-- GDC V4.1 singles and doubles
declare who text:=public.gdc_v32_role(); m public.gdc_v32_matches%rowtype; a1 numeric; a2 numeric; b1 numeric; b2 numeric; ta numeric; tb numeric; d numeric; x uuid; before_val numeric; after_val numeric; won_match boolean; change_val numeric;
begin
 if who is null or who not in ('admin','organizer') then raise exception 'Chi Admin/BTC duoc duyet'; end if;
 if p_approve is null then raise exception 'Quyet dinh khong hop le'; end if;
 perform pg_advisory_xact_lock(63203201);
 select * into m from public.gdc_v32_matches where id=p_id for update;
 if not found then raise exception 'Khong tim thay tran'; end if;
 if p_approve and m.referee_id is not distinct from auth.uid() and m.status='pending' then raise exception 'Trong tai duoc phan cong khong tu phe duyet ket qua tran nay' using errcode='42501'; end if;
 if p_expected is null or m.submitted_at is distinct from p_expected then raise exception 'Ket qua da thay doi; tai lai'; end if;
 if m.status='approved' and p_approve then return; end if;
 if m.status='rejected' and not p_approve then return; end if;
 if m.status<>'pending' then raise exception 'Tran khong cho duyet'; end if;
 if not p_approve then
  update public.gdc_v32_matches set status='rejected',reviewed_by=auth.uid(),reviewed_at=now() where id=p_id;
  insert into public.gdc_v32_events(match_id,actor,action,score_a,score_b) values(p_id,auth.uid(),'rejected',m.score_a,m.score_b); return;
 end if;
 -- A suspended player may keep historical results; deleted identities must be resolved first.
 if (select count(*) from public.gdc_members where id=any(m.team_a||m.team_b))<>cardinality(m.team_a||m.team_b) then raise exception 'Thieu ho so VDV; lien he Admin'; end if;
 insert into public.gdc_v32_ratings(member_id,hpf) select id,case when gender='Nữ' then 2.00 else 2.25 end from public.gdc_members where id=any(m.team_a||m.team_b) on conflict(member_id) do nothing;
 select hpf into a1 from public.gdc_v32_ratings where member_id=m.team_a[1];
 select hpf into a2 from public.gdc_v32_ratings where member_id=m.team_a[2];
 select hpf into b1 from public.gdc_v32_ratings where member_id=m.team_b[1];
 select hpf into b2 from public.gdc_v32_ratings where member_id=m.team_b[2];
 if cardinality(m.team_a)=1 then
  ta:=a1; tb:=b1;
 else
  ta:=(a1+a2)/2-0.25*abs(a1-a2)/2; tb:=(b1+b2)/2-0.25*abs(b1-b2)/2;
 end if;
 d:=round(greatest(-0.15,least(0.15,0.08*(m.score_a::numeric/(m.score_a+m.score_b)-1/(1+exp(-1.8*(ta-tb)))+case when m.score_a>m.score_b then 0.04 else -0.04 end))),3);
 foreach x in array (m.team_a||m.team_b) loop
  select hpf into before_val from public.gdc_v32_ratings where member_id=x;
  change_val:=case when x=any(m.team_a) then d else -d end;
  won_match:=(x=any(m.team_a))=(m.score_a>m.score_b);
  after_val:=round(greatest(1.5,least(8.0,before_val+change_val)),2);
  insert into public.gdc_v32_rating_ledger(match_id,member_id,before_hpf,after_hpf,won) values(p_id,x,before_val,after_val,won_match);
  update public.gdc_v32_ratings set hpf=after_val,wins=wins+case when won_match then 1 else 0 end,losses=losses+case when won_match then 0 else 1 end,updated_at=now() where member_id=x;
 end loop;
 update public.gdc_v32_matches set status='approved',reviewed_by=auth.uid(),reviewed_at=now(),delta_a=d,delta_b=-d where id=p_id;
 insert into public.gdc_v32_events(match_id,actor,action,score_a,score_b) values(p_id,auth.uid(),'approved',m.score_a,m.score_b);
end; $function$;

CREATE OR REPLACE FUNCTION public.gdc_v32_submit(p_id uuid, p_a integer, p_b integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who text:=public.gdc_v32_role(); m public.gdc_v32_matches%rowtype;
begin
 if who is null then raise exception 'Tai khoan chua hoat dong'; end if;
 select * into m from public.gdc_v32_matches where id=p_id for update;
 if not found then raise exception 'Khong tim thay tran'; end if;
 if who not in ('admin','organizer') and not (auth.uid()=any(m.team_a||m.team_b) or (m.referee_id is not null and m.referee_id=auth.uid() and not(auth.uid()=any(m.team_a||m.team_b)))) then raise exception 'Khong co quyen nhap diem tran nay'; end if;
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
   if not win then raise exception 'Chua du diem ket thuc theo the le cham diem cach 2'; end if;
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
