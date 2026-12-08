(() => {
 let promptEvent=null;
 window.addEventListener('beforeinstallprompt',e=>{e.preventDefault();promptEvent=e;});
 window.addEventListener('appinstalled',()=>{promptEvent=null;});
 window.gdcInstall41=async()=>{
  if(matchMedia('(display-mode: standalone)').matches||navigator.standalone){alert('GDC đang chạy ở chế độ ứng dụng.');return;}
  if(promptEvent){const e=promptEvent;promptEvent=null;try{await e.prompt();await e.userChoice;return;}catch{}}
  alert('Android: Chrome → ⋮ → Cài đặt ứng dụng / Thêm vào màn hình chính. iPhone: Safari → Chia sẻ → Thêm vào màn hình chính. Bản thử nghiệm V4.7: mở biểu tượng GDC để kiểm tra; chưa công bố cho toàn CLB.');
 };
 if('serviceWorker' in navigator && window.isSecureContext){navigator.serviceWorker.register('./sw-v47.js',{scope:'./cloud-v47-preview.html',updateViaCache:'none'}).catch(()=>{});}
})();
