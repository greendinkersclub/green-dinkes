// Network-only PWA. Never caches responses, auth tokens or private Cloud data.
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));
self.addEventListener('fetch',e=>{
 const r=e.request,u=new URL(r.url);
 if(r.method!=='GET'||r.mode!=='navigate'||u.origin!==self.location.origin)return;
 const allowed=['cloud-v41-preview.html','auth-v41.html'].map(p=>new URL(p,self.registration.scope).pathname);
 if(!allowed.includes(u.pathname))return;
 e.respondWith(fetch(r,{cache:'no-store'}).catch(()=>new Response('<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>GDC – Mất kết nối</title><body style="font:18px system-ui;background:#f5f0dc;color:#0b4a23;padding:24px"><h1>GREEN DINKERS CLUB</h1><p>Chưa có kết nối mạng. Dữ liệu thi đấu và tài khoản không được lưu ngoại tuyến.</p><button onclick="location.reload()">Thử lại</button></body></html>',{status:503,headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'}})));
});
