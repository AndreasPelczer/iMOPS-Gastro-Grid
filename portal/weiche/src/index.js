// Schickt alles von gastromops.com auf die Kuechen-Seite weiter.
//
// Der Schluessel im Link (#k=...) ist ein Fragment: der Browser schickt es nie
// an den Server, und bei einer Umleitung ohne eigenes Fragment haengt er es an
// das neue Ziel an. Die Weiche sieht den Schluessel also nicht und verliert ihn
// trotzdem nicht.
export default {
  async fetch(req, env) {
    const herkunft = new URL(req.url);
    const ziel = new URL(env.ZIEL || 'https://pelczer.de/kueche/');
    if (herkunft.search) ziel.search = herkunft.search;   // ?-Anhaengsel mitnehmen
    return Response.redirect(ziel.toString(), 301);
  }
};
