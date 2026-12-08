// GDC V5.0 RC preview. Network only; never caches authenticated responses.
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));
self.addEventListener('fetch',e=>{const r=e.request,u=new URL(r.url);if(r.method!=='GET'||r.mode!=='navigate'||u.origin!==self.location.origin||u.pathname!==new URL('./cloud-v50-rc.html',self.location.href).pathname)return;e.respondWith(fetch(r,{cache:'no-store'}).catch(()=>new Response('GDC V5.0 RC can ket noi Internet. Vui long tai lai trang.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8','Cache-Control':'no-store'}})));});
