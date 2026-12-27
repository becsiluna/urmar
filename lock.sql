-- Rulează DUPĂ ce funcția și noul t.js sunt live: închide scrierea directă.
drop policy collect on public.ev;
revoke insert on public.ev from anon, authenticated;
revoke insert (site,sid,type,path,referrer,campaign,paid,browser,device) on public.ev from anon, authenticated;
