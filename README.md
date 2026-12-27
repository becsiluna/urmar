# Urmar: instalare de la zero

1. Supabase: proiect nou (regiune UE). În SQL Editor rulează `setup.sql`.
2. Authentication > Users: creează utilizatorul, apoi rulează:
   `insert into public.sites values ('exemplu.ro', 'UUID-UL-UTILIZATORULUI');`
3. Rulează `ratelimit.sql`, apoi `countries-bots.sql`.
4. În acest director (cu Supabase CLI):

```bash
supabase login
supabase link --project-ref PROIECT
supabase secrets set RATE_SALT="$(openssl rand -hex 32)"
supabase functions deploy collect
```

5. Completează `config.js` și urcă fișierele pe GitHub; activează Pages.
6. Pe site-ul urmărit, după scriptul CMP:

```html
<script src="https://UTILIZATOR.github.io/REPO/t.js" data-site="exemplu.ro"
  data-url="https://PROIECT.supabase.co"></script>
```

7. După ce apar vizite în dashboard, rulează `lock.sql`.
