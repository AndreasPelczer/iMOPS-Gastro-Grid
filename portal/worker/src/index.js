// Kuechen-Portal Gastro Grid — nimmt die Antworten auf die vier Fragen an.
// Muster uebernommen von funk-portal (09.10.2026): Zugang nur mit Schluessel im
// Header x-schluessel, CORS-Liste aus ERLAUBT, fail-closed ohne Secrets.
//
// Kundenschluessel (die Kueche): darf EINTRAGEN, aber nichts lesen.
//   Absicht: wer den Link weitergibt, gibt keine fremden Antworten mit heraus.
// Adminschluessel (Andreas): liest alle Antworten und setzt den Status.

const STATUS = ['neu', 'gelesen', 'erledigt'];
const FELDER = ['f1', 'f1_text', 'f2', 'f2_text', 'f3', 'f3_text', 'f4', 'f4_text', 'rest'];

function gleich(a, b) { if (!a || !b || a.length !== b.length) return false; let x = 0; for (let i = 0; i < a.length; i++) x |= a.charCodeAt(i) ^ b.charCodeAt(i); return x === 0; }

export default {
  async fetch(req, env) {
    const url = new URL(req.url), herkunft = req.headers.get('origin') || '';
    const erlaubt = (env.ERLAUBT || '').split(',').map(s => s.trim());
    const cors = {
      'Access-Control-Allow-Origin': erlaubt.includes(herkunft) ? herkunft : erlaubt[0],
      'Access-Control-Allow-Headers': 'content-type, x-schluessel',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Vary': 'Origin'
    };
    const json = (d, s = 200) => new Response(JSON.stringify(d), {
      status: s, headers: { ...cors, 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' }
    });
    if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
    if (!env.KUNDEN_KEY || !env.ADMIN_KEY) return json({ fehler: 'Portal nicht eingerichtet' }, 503);  // fail-closed

    const k = req.headers.get('x-schluessel') || '';
    const rolle = gleich(k, env.ADMIN_KEY) ? 'admin' : gleich(k, env.KUNDEN_KEY) ? 'kunde' : null;
    if (!rolle) return json({ fehler: 'kein Zugang' }, 401);

    try {
      if (req.method === 'GET' && url.pathname === '/wer') return json({ rolle });

      // Nur Andreas liest. Die Kueche soll keine fremden Antworten sehen koennen.
      if (req.method === 'GET' && url.pathname === '/antworten') {
        if (rolle !== 'admin') return json({ fehler: 'nur Andreas' }, 403);
        const r = await env.DB.prepare(
          'SELECT id, zeit, von, wer, betrieb, bogen, status FROM antworten ORDER BY id DESC LIMIT 500'
        ).all();
        return json({ antworten: r.results });
      }

      if (req.method === 'POST' && url.pathname === '/antwort') {
        let d; try { d = await req.json(); } catch (e) { return json({ fehler: 'kein JSON' }, 400); }

        const bogen = {};
        for (const f of FELDER) bogen[f] = String(d[f] || '').slice(0, 4000);
        const wer = String(d.wer || '').slice(0, 120);
        const betrieb = String(d.betrieb || '').slice(0, 160);

        const text = JSON.stringify(bogen);
        if (text.length > 30000) return json({ fehler: 'zu lang' }, 413);
        if (!FELDER.some(f => bogen[f])) return json({ fehler: 'leerer Bogen' }, 400);

        const r = await env.DB.prepare(
          'INSERT INTO antworten (von, wer, betrieb, bogen) VALUES (?, ?, ?, ?)'
        ).bind(rolle, wer, betrieb, text).run();
        return json({ ok: true, id: r.meta.last_row_id });
      }

      if (req.method === 'POST' && url.pathname === '/status') {
        if (rolle !== 'admin') return json({ fehler: 'nur Andreas' }, 403);
        let d; try { d = await req.json(); } catch (e) { return json({ fehler: 'kein JSON' }, 400); }
        if (!STATUS.includes(d.status)) return json({ fehler: 'status' }, 400);
        await env.DB.prepare('UPDATE antworten SET status = ? WHERE id = ?')
          .bind(d.status, parseInt(d.id, 10)).run();
        return json({ ok: true });
      }

      return json({ fehler: 'nicht da' }, 404);
    } catch (e) {
      return json({ fehler: 'Serverfehler' }, 500);
    }
  }
};
