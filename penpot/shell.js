(()=>{
 const el=id=>document.getElementById(id),appearance=el('appearance');let theme='dark',activePage='transfer';
 try{if(localStorage.getItem('penpot-bridge-appearance')==='light')theme='light'}catch{}
 const applyTheme=value=>{document.documentElement.dataset.theme=value;appearance.value=value};applyTheme(theme);
 appearance.onchange=()=>{applyTheme(appearance.value);try{localStorage.setItem('penpot-bridge-appearance',appearance.value)}catch{}};
 const pages={transfer:['WORKSPACE / TRANSFER','Transfer','Prepare and send your selection.'],layers:['WORKSPACE / LAYERS','Layers','Choose how each layer imports.'],images:['WORKSPACE / IMAGES','Images','Adjust how images import into Studio.'],settings:['PREFERENCES','Preferences','Keep your workspace comfortable.'],connection:['LOCAL CONNECTION','Connection','One helper. Both tools.']};
 const buttons=[...document.querySelectorAll('[data-page]')],views=[...document.querySelectorAll('[data-view]')];
 function showPage(key){
  if(!pages[key])return;activePage=key;
  for(const button of buttons){const active=button.dataset.page===key;button.classList.toggle('active',active);if(active)button.setAttribute('aria-current','page');else button.removeAttribute('aria-current')}
  for(const view of views)view.hidden=view.dataset.view!==key;
  const [category,title,description]=pages[key];el('page-category').textContent=category;el('page-title').textContent=title;el('page-description').textContent=description;
  const notice=el('notice');el(key==='transfer'?'transfer-notice-slot':'page-notice-slot').appendChild(notice);notice.hidden=key!=='transfer';
  document.querySelector('.workspace-content').scrollTop=0;
 }
 el('images-transfer').onclick=()=>showPage('transfer');
 for(const button of buttons)button.onclick=()=>showPage(button.dataset.page);
 globalThis.P2RShell={
  page:showPage,
  status(message){const notice=el('notice');notice.hidden=false;notice.dataset.kind=/failed|cannot|unavailable|error|did not respond|no response/i.test(message)?'error':'info'},
  connection(state){
   const value=state===true?'connected':state===false?'offline':'checking',label={connected:'Connected',offline:'Not connected',checking:'Checking…'}[value];
   for(const id of ['helper-state','helper-detail-state']){const node=el(id);node.dataset.state=value;node.textContent=label}
  },
  transfer({ready,busy}){
   el('images-title').textContent=busy?'Preparing images…':ready?'No images needed':'No images yet';
   el('images-hint').textContent=busy?'Images will appear here when preparation finishes.':ready?'This selection has no images to edit. You can send it to Studio.':'Prepare your selection to see which layers will import as images.';
   const actions=document.querySelector('.transfer-actions');actions.dataset.ready=String(ready);el('send').hidden=!ready;
   el('export').innerHTML=busy?'Preparing…':ready?'Prepare again':'Prepare selection <span aria-hidden="true">→</span>';
  }
 };
})();
