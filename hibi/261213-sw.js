const version='hibi-life261213-261215-sync-1',base=self.registration.scope;
const urls=[base,base+'index.html',base+'261213-icon.png',base+'261213-hibi.webmanifest'];
self.addEventListener('install',e=>e.waitUntil(caches.open(version).then(c=>c.addAll(urls))));
self.addEventListener('activate',e=>e.waitUntil((async()=>{
 for(const n of await caches.keys())if(n.startsWith('hibi-life261213-')&&n!==version)await caches.delete(n);
 await self.clients.claim();
})()));
self.addEventListener('fetch',e=>{
 const u=new URL(e.request.url);
 if(e.request.method!=='GET'||!urls.includes(u.origin+u.pathname))return;
 // Cache only the encrypted application shell; never auth/API traffic.
 const key=u.origin+u.pathname;
 e.respondWith((async()=>{
  const c=await caches.open(version),controller=new AbortController();
  const timer=setTimeout(()=>controller.abort(),4000);
  try{
   const r=await fetch(e.request,{signal:controller.signal});
   if(r.ok){await c.put(key,r.clone());return r}
   return await c.match(key)||r;
  }catch{return await c.match(key)||Response.error()}
  finally{clearTimeout(timer)}
 })());
});
