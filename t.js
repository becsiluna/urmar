(() => {
  const { site, url } = document.currentScript.dataset;
  let allowed = false, last = '';
  const ua = navigator.userAgent;
  const browser = /Edg/.test(ua) ? 'Edge' : /Firefox|FxiOS/.test(ua) ? 'Firefox'
    : /Chrome|CriOS/.test(ua) ? 'Chrome' : /Safari/.test(ua) ? 'Safari' : 'Altul';
  const sid = () => {
    let id = sessionStorage.getItem('urmar');
    if (!id) sessionStorage.setItem('urmar', id = crypto.randomUUID());
    return id;
  };
  const vid = () => {
    let id = localStorage.getItem('urmar_v');
    if (!id) localStorage.setItem('urmar_v', id = crypto.randomUUID());
    return id;
  };
  // Chromium on Android can report the model; iOS, Firefox and desktop browsers do not.
  let model;
  const deviceName = () => model ??= Promise.resolve(navigator.userAgentData?.getHighEntropyValues(['model']))
    .then(v => v?.model, () => '')
    .then(m => m || (/iPhone/.test(ua) ? 'iPhone' : /iPad/.test(ua) ? 'iPad' : /Android/.test(ua) ? 'Android'
      : /Mobi/.test(ua) ? 'Mobil' : 'Desktop'));
  const send = async (type, path) => {
    if (!allowed || navigator.webdriver) return;
    const q = new URLSearchParams(location.search);
    let referrer = '';
    try { referrer = new URL(document.referrer).hostname; } catch {}
    const name = await deviceName();
    if (!allowed) return;
    navigator.sendBeacon(`${url}/functions/v1/collect`, JSON.stringify({
        site, sid: sid(), vid: vid(), type, tz: Intl.DateTimeFormat().resolvedOptions().timeZone, path: path.slice(0, 300),
      browser: `${browser} / ${/Android/.test(ua) ? 'Android' : /iPhone|iPad/.test(ua) ? 'iOS' : /Windows/.test(ua) ? 'Windows' : /Mac OS/.test(ua) ? 'macOS' : 'Linux/altul'}`,
        device: `${name.slice(0, 18)} ${screen.width}x${screen.height}`.slice(0, 30),
        referrer: referrer === location.hostname ? '' : referrer.slice(0, 200),
        campaign: ['utm_source', 'utm_medium', 'utm_campaign'].map(k => q.get(k)).filter(Boolean).join(' / ').slice(0, 200),
        paid: ['gclid', 'msclkid'].some(k => q.has(k)) || ['cpc', 'ppc', 'paid'].includes(q.get('utm_medium'))
    }));
  };
  const view = () => {
    if (!allowed || document.visibilityState !== 'visible' || location.pathname === last) return;
    send('view', last = location.pathname);
  };
  const consent = ok => {
    allowed = !!ok;
    if (allowed) view(); else { sessionStorage.removeItem('urmar'); localStorage.removeItem('urmar_v'); last = ''; }
  };
  window.urmar = { consent };
  if (window.__tcfapi) window.__tcfapi('addEventListener', 2, (d, ok) => {
    if (!ok || !['tcloaded', 'useractioncomplete'].includes(d.eventStatus)) return;
    const p = d.purpose?.consents ?? {};
    consent(d.gdprApplies === false || (p[1] && p[8]));
  });
  for (const name of ['pushState', 'replaceState']) {
    const original = history[name];
    history[name] = function (...args) { original.apply(this, args); view(); };
  }
  addEventListener('popstate', view);
  document.addEventListener('visibilitychange', view);
  addEventListener('click', e => {
    const a = e.target.closest?.('a[href]');
    if (!a || !a.protocol.startsWith('http')) return;
    if (/\.(pdf|zip|docx?|xlsx?|apk|mp3|mp4)$/i.test(a.pathname)) send('download', a.host + a.pathname);
    else if (a.host !== location.host) send('exit', a.host + a.pathname);
  }, true);
})();
