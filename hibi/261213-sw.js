const version='hibi-life261213-df24a07e-79a1-4a07-8d3e-fb9b43c4a9da',base=self.registration.scope
self.addEventListener('install',e=>e.waitUntil(caches.open(version).then(c=>c.addAll([base,base+'index.html',base+'261213-icon.png',base+'261213-hibi.webmanifest']))))
self.addEventListener('activate',e=>e.waitUntil((async()=>{for(const n of await caches.keys())if(n.startsWith('hibi-life261213-')&&n!==version)await caches.delete(n);await self.clients.claim()})()))
self.addEventListener('fetch',e=>{
 const u=new URL(e.request.url)
 if(e.request.method!=='GET'||![base,base+'index.html',base+'261213-icon.png',base+'261213-hibi.webmanifest'].includes(u.href))return
 e.respondWith((async()=>{const c=await caches.open(version);try{const r=await fetch(e.request);if(r.ok)await c.put(e.request,r.clone());return r}catch{return (await c.match(e.request))||Response.error()}})())
})
