document.querySelector('#checks').onclick=async()=>{
 const d=frame.contentDocument,results=[],appearance=d.querySelector('#appearance'),previous=appearance.value,current=d.querySelector('[data-page][aria-current=page]'),oldWidth=frame.style.width,oldHeight=frame.style.height;
 const check=(name,fn)=>{try{fn();results.push({name,passed:true})}catch(e){results.push({name,passed:false,error:e.message})}};
 for(const width of [320,420,624])for(const height of [540,620])for(const theme of ['dark','light']){
  frame.style.width=width+'px';frame.style.height=height+'px';appearance.value=theme;appearance.dispatchEvent(new Event('change'));
  for(const page of ['transfer','layers','images','settings','connection']){
   d.querySelector('[data-page='+page+']').click();await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
   check(width+' × '+height+' / '+theme+' / '+page,()=>{
    const visible=[...d.querySelectorAll('[data-view]')].filter(v=>!v.hidden);if(visible.length!==1||visible[0].dataset.view!==page)throw Error('Navigation did not isolate page');
    const content=d.querySelector('.workspace-content');if(content.scrollWidth>content.clientWidth+1)throw Error('Content overflowed horizontally');
    const title=getComputedStyle(d.querySelector('h1')).color;if(title!==(theme==='dark'?'rgb(237, 237, 240)':'rgb(37, 37, 43)'))throw Error('Title contrast incorrect');
    const image=d.querySelector('.brand-mark img');if(!image.complete||!image.naturalWidth)throw Error('Brand asset did not load');
    const box=d.querySelector('.brand-mark').getBoundingClientRect(),brand=d.querySelector('.app-bar strong').getBoundingClientRect();if(Math.abs((box.top+box.height/2)-(brand.top+brand.height/2))>1)throw Error('Logo and product name are misaligned');
    if(page==='transfer'){
     const primary=d.querySelector(d.querySelector('.transfer-actions').dataset.ready==='true'?'#send':'#export');const more=d.querySelector('#more-options');if(primary.getBoundingClientRect().top<more.getBoundingClientRect().bottom)throw Error('Primary action appears above More options');
     if(!more.contains(d.querySelector('#save'))||!more.contains(d.querySelector('#json'))||!more.contains(d.querySelector('#details')))throw Error('Advanced transfer controls escaped More options');
    }
   });
  }
 }
 frame.style.width=oldWidth;frame.style.height=oldHeight;appearance.value=previous;appearance.dispatchEvent(new Event('change'));current.click();document.querySelector('#results').textContent=JSON.stringify({passed:results.filter(r=>r.passed).length,total:results.length,results},null,2);
};
