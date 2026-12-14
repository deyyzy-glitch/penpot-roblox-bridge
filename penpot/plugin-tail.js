penpot.ui.open('Penpot Bridge', 'http://127.0.0.1:43129/ui.html', {width:420,height:620});
let storageRoots=[],lastBundle,lastRequestId;
penpot.ui.onMessage(async message => {
  const requestId=message?.requestId;
  const send=value=>penpot.ui.sendMessage({...value,requestId});
  try {
    if(message?.type==='cancel'){if(requestId===lastRequestId)lastBundle=undefined;return}
    if(message?.type==='locate'){
      const {fileId,pageId,id}=message.options;
      const shape=penpot.currentPage.getShapeById(id);
      if(!shape||fileId!==penpot.currentFile.id||pageId!==penpot.currentPage.id)return send({type:'notice',message:'Different file or page, or the layer no longer exists.'});
      penpot.viewport.zoomIntoView([shape]);return;
    }
    if(message?.type==='queue'){storageRoots=[...penpot.selection];return send({type:'roots',roots:storageRoots.map(n=>n.name)})}
    if(message?.type==='layers') {
      send({type:'layer-list',...P2R.describeSelection(penpot)});
    } else if(message?.type === 'export') {
      lastBundle=undefined;lastRequestId=requestId;
      lastBundle=P2R.exportSelection(penpot,message.options?.queueIndex!=null?[storageRoots[message.options.queueIndex]]:[...penpot.selection],message.options||{});
      lastBundle.queued=message.options?.queueIndex!=null;
      lastBundle.selection=penpot.selection.map(s=>s.id).join(',');
      send({type:'document',document:lastBundle.document,hidden:lastBundle.hidden});
    } else if(message?.type === 'assets') {
      if(!lastBundle) throw Error('Export the selection first.');
      if(requestId!==lastRequestId)throw Error('Selection changed. Prepare the selection again.');
      const active=lastBundle,metrics={};
      const current=()=>active===lastBundle&&lastRequestId===requestId&&penpot.currentFile.id===active.document.source.fileId&&penpot.currentPage.id===active.document.source.pageId&&penpot.selection.map(s=>s.id).join(',')===active.selection;
      const assets=await P2R.exportAssets(active,{metrics,current,onProgress:message=>send({type:'progress',message})});
      if(!current())throw Error('Selection changed. Prepare again.');
      send({type:'assets',assets,metrics});
    }
  } catch(e) { send({type:'error',message:String(e.message || e)}); }
});
