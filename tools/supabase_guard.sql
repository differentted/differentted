-- ================================================================
-- 打卡乐园：云端数据库把关 —— 拒收"旧网页"写来的家庭存档（2026-12-01）
--
-- 为什么要这个：
--   版本号核对以前只写在网页代码里。可是别人家（或自己家）某台设备上的网页如果一直开着没刷新，
--   它跑的是旧代码，根本不会核对版本号，屏幕一亮就把旧存档直接盖到云端（茜茜 11/18、11/30 两次丢宠物）。
--   不可能跑到每家去让人刷新，所以改成由数据库自己把关：不管哪台设备、哪个版本的网页来改，
--   只要不符合新规则，就不执行这次修改，云端保持原样。
--
-- 规则（只管"家庭存档主行"：id 里没有冒号、原来的数据里有 accounts）：
--   新网页每次写入，存档里的 _syncVer 一定等于这次写入的 updated_at（同一个时间）。
--   对不上、或者没有 _syncVer → 这是旧网页写的 → 直接不执行（返回 NULL），云端原样保留。
--   新建家庭（INSERT）、其它行（reg: / backup: / pkinbox: / session: …）都不受影响。
--
-- 怎么用：Supabase 网站 → 打卡乐园那个项目 → 左边 SQL Editor → New query →
--         把这整份内容粘贴进去 → 点右下角绿色 Run → 看到 Success 就好了。可以重复运行，不会出错。
-- 想撤销：运行最下面注释掉的那两行。
-- ================================================================

create or replace function public.kuluomi_guard_family_row()
returns trigger
language plpgsql
as $$
declare
  v text;
begin
  -- 只管家庭存档主行
  if position(':' in new.id) = 0 and (old.data::jsonb ? 'accounts') then
    v := new.data::jsonb ->> '_syncVer';
    if v is null or v = '' then
      return null;                       -- 没有版本号：旧网页写的，不执行
    end if;
    begin
      if v::timestamptz is distinct from new.updated_at::timestamptz then
        return null;                     -- 版本号和写入时间对不上：旧网页写的，不执行
      end if;
    exception when others then
      return null;                       -- 版本号不是合法时间：不执行
    end;
  end if;
  return new;
end
$$;

drop trigger if exists kuluomi_guard_family_row on public.kuluomi_sync;
create trigger kuluomi_guard_family_row
  before update on public.kuluomi_sync
  for each row execute function public.kuluomi_guard_family_row();

-- 撤销（需要时才运行）：
-- drop trigger if exists kuluomi_guard_family_row on public.kuluomi_sync;
-- drop function if exists public.kuluomi_guard_family_row();
