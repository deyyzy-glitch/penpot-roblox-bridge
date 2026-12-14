return function(plugin,Importer,Assets,presentation)
 local View=require(script.Parent.View)
 local Http=game:GetService('HttpService');local Selection=game:GetService('Selection')
 local function rgb(r,g,b)return Color3.fromRGB(r,g,b)end
 local palettes={dark={bg=rgb(21,21,23),sidebar=rgb(17,17,19),card=rgb(30,30,34),button=rgb(41,41,46),line=rgb(43,43,48),text=rgb(237,237,240),muted=rgb(161,161,171),dim=rgb(120,120,130),accent=rgb(226,226,232),ink=rgb(25,25,28),green=rgb(131,189,148),amber=rgb(215,189,133),disabled=rgb(37,37,42)},light={bg=rgb(246,246,248),sidebar=rgb(237,237,240),card=rgb(234,234,238),button=rgb(250,250,253),line=rgb(213,213,220),text=rgb(37,37,43),muted=rgb(97,97,108),dim=rgb(120,120,130),accent=rgb(48,48,56),ink=rgb(250,250,250),green=rgb(50,103,71),amber=rgb(117,89,29),disabled=rgb(222,222,228)}}
 presentation=presentation or {};local hostMode=presentation.preview and presentation.host~=nil
 local theme=plugin:GetSetting('BridgeAppearance')=='light' and 'light' or 'dark'
 local toolbar,toggle,widget,event
 local title=presentation.development and 'Penpot Bridge Dev' or 'Penpot Bridge'
 local dockId=presentation.development and 'PenpotBridge.Dev.Compact' or 'PenpotRobloxImporter.v2'
 if presentation.preview then event=Instance.new('BindableEvent');toolbar={Destroy=function()event:Destroy()end};toggle={Click=event.Event}
 else toolbar=plugin:CreateToolbar(title);toggle=toolbar:CreateButton(title,'Open '..title,'',title)end
 if hostMode then widget=presentation.host else
  widget=plugin:CreateDockWidgetPluginGuiAsync(presentation.preview and 'PenpotBridge.CompactPreview' or dockId,DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float,presentation.development==true,false,presentation.width or 420,presentation.height or 564,320,420))
  widget.Title=title
 end
 local model=View.create(widget,palettes[theme]);local root,body=model.root,model.body
 local options={fonts={},responsive=false,hideRemoved=false,force=false,allowClassChanges=false,nativeGrids=false,generateRefs=false}
 local inspect,clearPreview,revision,reportButton
 -- extra start
 local Extra=require(script.Parent.Extras)
 local original,flags=nil,{}
 options.decorate=function(d,items,add,warnings,gradient,destination)Extra.decorate(original,d,flags,destination,items,add,warnings,gradient)end
 -- extra end
 local document,previewPlan,token,lastImported,lastVerification;local target=game.StarterGui;local pendingImages=0;local busy=false;local destroyed=false;local currentTab='Design';local unknownUpload=false
 local controls={optionButtons={}};local pageErrors={};local statuses={};local nav={};local failedPlan;local helperBadge;local setTheme,showTab,refreshAction,previewClick,applyClick,verifyClick,loadDocument,checkConnection
 local function order(i,n)i.LayoutOrder=n;return i end
 local function label(parent,text,size,role)return model:label(parent,text,size,role)end
 local function button(parent,text,primary,quiet)return model:button(parent,text,primary,quiet)end
 local function page(name,title,description)
  local p,a=model:page(name,title,description);local e=order(label(p,'',11,'amber'),-18);e.Name='Error details';e.Visible=false;pageErrors[name]=e
  local s=order(label(a,'',11,'muted'),90);s.Name='Status';statuses[name]=s;return p,a
 end
 local importPage,importActions=page('Design','Import','Bring your prepared design into Studio.')
 local reviewPage,reviewActions=page('Review','Review','Check the changes before importing.')
 local verifyPage,verifyActions=page('Verify','Verify','Check the imported UI against your design.')
 local templatesPage,templateActions=page('Templates','Templates','Reuse your existing Studio components.')
 local setupPage=page('Setup','Settings','The helper links Penpot and Studio.')
 local progressPage=page('Progress','Importing','Your design is being applied to Studio.')
 local completePage,completeActions=page('Complete','Import complete','Your design is ready in Studio.')
 local failurePage,failureActions=page('Failure','Import needs attention','Your source design remains available.')
 local function show(message,isError)
  statuses[currentTab].Text=isError and 'Something needs attention. See the details above.' or message
  if isError then pageErrors[currentTab].Text=message;pageErrors[currentTab].Visible=true;body.CanvasPosition=Vector2.zero end
 end
 local function setConnection(text,role)
  model.footer.Text=(role=='green'and '●  'or '○  ')..text;model.footer:SetAttribute('TextRole',role or 'muted');model:style(model.footer,{TextColor3=role or 'muted'})
  if helperBadge then helperBadge.Text=text;model:style(helperBadge,{TextColor3=role or 'muted'})end
 end
 local Front=require(script.Parent.ImportView)
 local function invalidate()failedPlan=nil;previewPlan=nil;options.allowClassChanges=false;refreshAction()end
 local front,review=Front.build(model,Importer,options,controls,function()
  invalidate();show(document and 'Import options changed. Review again.' or 'Options saved for the next design.')
 end,function()
  if previewPlan then previewPlan.options.allowClassChanges=options.allowClassChanges end
  refreshAction()
 end)
 local sourceTitle,sourceMeta,receive=front.design.name,front.design.meta,front.design.receive
 local targetLabel,targetButton=front.destination.target,front.destination.choose
 local advancedFrame,json,useJSON,open=front.advanced.frame,front.advanced.json,front.advanced.useJSON,front.advanced.openButton
 local designPrimary,reviewPrimary,backReview=front.actions.caption,review.actions.caption,review.actions.back
 statuses.Design=front.actions.status;statuses.Review=review.actions.status
 local reviewSummary,reviewTarget,preserved=review.summary.name,review.summary.destination,review.summary.preserved
 local metrics={}
 for _,key in {'added','updated','unchanged','removed'}do metrics[key]=review.summary[key]end
 local uploadSummary,imageSummary=review.images.uploads,review.images.description
 local qualityText,changeList,warningList=review.quality.details,review.changes.details,review.warnings.details
 local replacementCard,replacementDetail,repaintReplacement=review.approval.frame,review.approval.detail,review.approval.repaint
 local layout=model.workflow
 local semibold=Font.new(Font.fromEnum(Enum.Font.BuilderSans).Family,Enum.FontWeight.SemiBold)
 local function wrapped(parent,value)
  local item=label(parent,value,11,'muted')
  item.LineHeight=1.5
  model:new('UISizeConstraint',item,{MinSize=Vector2.new(0,layout.findingLine)})
  return item
 end
 local verifyIntro=order(model:card(verifyPage,'Imported design'),1);local verifySummary=wrapped(verifyIntro,'Receive the same design before checking its imported objects.')
 model:cardAction(verifyIntro,label(verifyIntro,'Read-only',11,'muted'),60)
 local verifyList=order(model:stack(verifyPage,'Verification findings',layout.gap),2)
 local verifyHelp,verifyHelpFrame=model:disclosure(verifyPage,'What verification checks',true);verifyHelpFrame.LayoutOrder=3
 label(verifyHelp,'Objects, classes, parenting, properties, fonts, image references, text overflow and unexpected overlaps. Verification is read-only and does not compare screenshots.',11,'muted')
 statuses.Verify.Text='Verification is read-only. Visual review is still needed.'
 local verifyButton=order(button(verifyActions,'Verify import',true),100)
 local templateCard=order(model:card(templatesPage,'Map a component'),1);label(templateCard,'Select an archivable UI object in Explorer. Its appearance, children and scripts become the reusable template.',11,'muted')
 label(templateCard,'Template key',11);local templateKey=model:textbox(templateCard,'e.g. PrimaryButton');templateKey.Size=UDim2.new(1,0,0,layout.input)
 local templateStatus=wrapped(templateCard,'')
 local mappingsArea,mappingsFrame=model:disclosure(templatesPage,'Mapped in this place');mappingsFrame.LayoutOrder=2;local templateMappings=wrapped(mappingsArea,'No templates mapped yet.')
 local remapNotice=order(label(templatesPage,'Mapping updated. Existing clones stay unchanged until you review and approve their replacement.',11,'amber'),3);remapNotice.Visible=false;remapNotice.Name='Remap notice'
 local mapTemplate=order(button(templateActions,'Map selected component',true),100);statuses.Templates.Text='Use this template key on a layer in Penpot.'
 local helperCard=order(model:card(setupPage,'Local helper'),1);local helperState=wrapped(helperCard,'Not checked. Start the helper on this computer.');local checkHelper=button(helperCard,'Check local connection')
 checkHelper.Size=UDim2.new(1,0,0,layout.checkButton);checkHelper.FontFace=semibold;checkHelper.TextSize=14
 helperBadge=label(helperCard,'Not checked',11,'muted');model:cardAction(helperCard,helperBadge,95)
 local uploadCard=order(model:card(setupPage,'Image uploads'),2)
 local uploadBadge=label(uploadCard,'Optional',11,'muted');model:cardAction(uploadCard,uploadBadge,65)
 local uploadInfo=wrapped(uploadCard,'Configure uploads only when new image assets need a key.')
 local setupButton=button(uploadCard,'Helper status & setup')
 local setupHelp,setupHelpFrame=model:disclosure(setupPage,'Setup help');setupHelpFrame.LayoutOrder=3
 wrapped(setupHelp,layout.instructions)
 local helperDownload=button(setupHelp,'Download helper')
 local progressDesign=progressPage.Introduction.Description;local progressCard=order(model:card(progressPage),2)
 local progressHeading=order(model:new('Frame',progressCard,{Name='Progress heading',Size=UDim2.new(1,0,0,20),BackgroundTransparency=1}),1)
 local progressCaption=label(progressHeading,'Validating design',12);progressCaption.TextYAlignment=Enum.TextYAlignment.Center;progressCaption.AutomaticSize=Enum.AutomaticSize.None;progressCaption.Size=UDim2.new(1,-42,1,0)
 local progressValue=label(progressHeading,'',11,'muted');progressValue.TextYAlignment=Enum.TextYAlignment.Center;progressValue.AutomaticSize=Enum.AutomaticSize.None;progressValue.Position=UDim2.new(1,-40,0,0);progressValue.Size=UDim2.new(0,40,1,0);progressValue.TextXAlignment=Enum.TextXAlignment.Right
 local track=order(model:new('Frame',progressCard,{Name='Progress track',Size=UDim2.new(1,0,0,layout.track),BorderSizePixel=0}),2);model:style(track,{BackgroundColor3='button'});model:round(track,3)
 local progressFill=model:new('Frame',track,{Name='Progress fill',Size=UDim2.fromScale(0,1),BorderSizePixel=0});model:style(progressFill,{BackgroundColor3='accent'});model:round(progressFill,3)
 local steps=order(model:stack(progressCard,'Import steps',layout.stepPitch-layout.findingLine),3)
 local stageRows={}
 for i,caption in layout.steps do
  local row=order(wrapped(steps,caption),i)
  row.TextYAlignment=Enum.TextYAlignment.Center
  model:new('UIPadding',row,{PaddingLeft=UDim.new(0,layout.stepIndent)})
  local dot=model:new('Frame',row,{Name='Stage',BorderSizePixel=0,Position=UDim2.new(0,-layout.stepIndent,.5,-3),Size=UDim2.fromOffset(6,6)})
  model:round(dot,3);model:style(dot,{BackgroundColor3='dim'})
  stageRows[i]=row
 end
 local progressDetail=order(wrapped(progressCard,''),4)
 progressDetail.Name='Progress detail';progressDetail.RichText=true
 order(wrapped(progressPage,'Import runs as one Studio undo operation.'),6)
 local success=order(model:card(completePage),1)
 local resultRow=order(model:new('Frame',success,{Name='Imported design',Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1}),1)
 local check=model:icon(resultRow,'workflowCheck',layout.check)
 if check then check.Position=UDim2.new(0,layout.check/2,.5,0);model:style(check,{ImageColor3='muted'})end
 local resultInfo=model:stack(resultRow,'Result',layout.mappingGap)
 resultInfo.Position=UDim2.fromOffset(layout.resultIndent,0);resultInfo.Size=UDim2.new(1,-layout.resultIndent,0,0)
 local successTitle=label(resultInfo,'',13)
 local successTarget=wrapped(resultInfo,'')
 local successSummary=order(wrapped(success,''),2)
 local resultMetrics={}
 for _,key in {'added','updated','images','conflicts'}do local n=label(success,'0',11,'muted');n.Name=key;n.Visible=false;resultMetrics[key]=n end
 local completionCard=order(model:card(completePage,'Local edits'),2);local completionEdits=label(completionCard,'',11,'muted');local backToImport=order(button(completeActions,'Back to import',false,true),80);local completeVerify=order(button(completeActions,'Verify import',true),100)
 local failureCard=order(model:card(failurePage),1);local failureText=label(failureCard,'',12,'amber');local failureHelp=label(failureCard,'',11,'muted');local failureSetup=order(button(failurePage,'Helper status & setup'),3)
 local failureBack=order(button(failureActions,'Back to review',false,true),80);local retryReview=order(button(failureActions,'Review import again',true),100)
 local function selectionHint()
  local picked=Selection:Get()[1]
  templateStatus.Text=picked and 'Explorer selection · '..picked.Name or 'Select a UI object in Explorer to map it.'
 end
 model:connect(Selection.SelectionChanged,function()if currentTab=='Templates' or currentTab=='Mapping' then selectionHint()end end)
 local function refreshTemplates()
  local lines={}
  for key,value in Importer.getTemplates()do
   table.insert(lines,key..' · revision '..tostring(value.revision):sub(1,8)..'\n'..value.instance:GetFullName())
  end
  table.sort(lines);templateMappings.Text=#lines>0 and table.concat(lines,'\n\n')or 'No templates mapped yet.'
 end
 local captionTask
 local function stopCaptions()
  if captionTask then task.cancel(captionTask);captionTask=nil end
 end
 showTab=function(name)
  if name~='Review' and clearPreview then clearPreview()end
  if name~='Progress'then stopCaptions()end
  if name=='Options'then return end
  assert(model.pages[name],'Unknown page');currentTab=name;model:show(name)
  if name=='Templates'then refreshTemplates();selectionHint()end;refreshAction()
 end
 refreshAction=function()
  local active=({Review=not model.arrange and 'Design' or nil,Progress='Design',Complete='Design',Failure='Design'})[currentTab]or currentTab
  for key,b in nav do b.BackgroundTransparency=key==active and 0 or 1;model:style(b,{BackgroundColor3=key==active and 'button' or 'sidebar',TextColor3=key==active and 'text' or 'muted'});local icon=b:FindFirstChild('Icon');if icon then model:style(icon,{ImageColor3=key==active and 'text'or'muted'})end;local marker=b:FindFirstChild('Active indicator');if marker then marker.Visible=key==active end end
  designPrimary.Text=document and 'Review import' or 'Receive from Penpot'
  designPrimary.Interactable=not busy
  receive.Visible=document~=nil
  receive.Text='Receive again'
  reviewPrimary.Interactable=not busy and previewPlan~=nil and not unknownUpload and (previewPlan.stats.classChanges==0 or options.allowClassChanges)
  reviewPrimary.Text=pendingImages>0 and 'Upload images & import' or 'Import design';verifyButton.Interactable=not busy and document~=nil
  retryReview.Interactable=not busy and document~=nil and not unknownUpload;repaintReplacement()
  -- extra start
  if model.refresh then model.refresh(currentTab,document,flags,busy)end
  -- extra end
  controls.primary=currentTab=='Review'and reviewPrimary or designPrimary;controls.status=statuses[currentTab]
 end
 local currentStep
 local function guard(fn)
  if busy then return end;busy=true;pageErrors[currentTab].Visible=false;for _,b in model.buttons do if b.Parent then b.Interactable=false end end
  for _,i in root:GetDescendants()do if i:IsA('TextBox')then i.TextEditable=false end end
  local ok,value=pcall(fn);busy=false
  for _,b in model.buttons do if b.Parent then b.Interactable=true end end
  for _,i in root:GetDescendants()do if i:IsA('TextBox')then i.TextEditable=true end end
  refreshAction()
  if not ok then
   local message=tostring(value):gsub('^.-:%d+: ','')
   if currentTab=='Progress'then
    unknownUpload=message:lower():find('unknown',1,true)~=nil
    local imageFailure=currentStep==2
    failedPlan=imageFailure and previewPlan or nil
    failurePage.Introduction['Page title'].Text=imageFailure and layout.failedTitle or 'Import needs attention'
    failurePage.Introduction.Description.Text='Your design and settings are still available.'
    failureSetup.Visible=imageFailure
    failureBack.Text=unknownUpload and 'Back to import' or 'Back to review'
    retryReview.Text=imageFailure and 'Retry image upload' or 'Review import again'
    statuses.Failure.Text=unknownUpload and 'Check the upload outcome before sending again.' or 'Your source design remains available.'
    failureText.Text=message;failureHelp.Text=unknownUpload and 'Roblox may already have accepted the upload. Check Creator Dashboard before retrying. No duplicate create request will be sent.' or 'Your design is still available. Resolve the error, then review the current scene again. An upload may exist even if a Studio import was cancelled.'
    previewPlan=nil;options.allowClassChanges=false;retryReview.Visible=not unknownUpload;showTab('Failure')
   else show(message,true)end
   warn('[Penpot Bridge] '..message)
  end
  return ok and value or nil
 end
 local findings={};verifyList.Visible=false
 local function clearVerification()
  statuses.Verify.Text='Verification is read-only. Visual review is still needed.'
  verifyList.Visible=false
  for _,row in findings do row.Visible=false end;lastVerification=nil;if reportButton then reportButton.Visible=false end;verifySummary.Text=document and 'Ready to check the matching imported design.'or 'Receive the same design before checking its imported objects.'
 end
 loadDocument=function(value)
  local d=type(value)=='string'and Http:JSONDecode(value)or value
  -- extra start
  d=Extra.unpack(d)
  -- extra end
  Importer.validate(d)
  -- extra start
  local adjusted=Extra.adjust(d,flags)
  Importer.validate(adjusted);original=d;d=adjusted
  -- extra end
  if Assets then Assets.pending(d,plugin,Importer)end
  revision=nil;options.fonts={};if inspect then inspect(nil)end
  document=d;previewPlan=nil;failedPlan=nil;options.allowClassChanges=false;lastImported=nil;unknownUpload=false;clearVerification()
  local count=0;local function walk(n)count+=1;for _,child in n.children do walk(child)end end;walk(d.design)
  sourceTitle.Text=d.design.name;sourceMeta.Text=string.format('%d layers · %d × %d · %d images',count,d.design.width,d.design.height,#(d.assets or {}));json.Text=Http:JSONEncode(original or d)
  for _,e in pageErrors do e.Visible=false end;showTab('Design');show('Design received. Ready to review.')
 end
 local changeRows={}
 local function selectChange(ix)
  if busy or not previewPlan then return end
  local row=changeRows[ix]
  if not row or not row.button.Visible or not row.id then return end
  local id=row.id
  local obj=id and previewPlan.index[id]
  if obj and obj:IsDescendantOf(game) and obj:IsDescendantOf(previewPlan.wrapper) and obj:GetAttribute('P2R_Id')==id and obj:GetAttribute('P2R_Source')==previewPlan.key and not obj:GetAttribute('P2R_Retired') then
   Selection:Set({obj});show('Selected '..obj:GetFullName())
  else show('The object is no longer available. Review again.',true)end
 end
 local function renderChanges(plan)
  local count=0
  for _,row in changeRows do row.button.Visible=false end
  for _,replacement in {true,false}do
   for _,c in plan.changes do
    if count>=100 then break end
    if (c.action=='class')~=replacement then continue end
    count+=1
    local ix=count
    local row=changeRows[ix]
    if not row then
     local b=button(changeList.Parent,'',false,true)
     b.AutomaticSize=Enum.AutomaticSize.Y;b.LayoutOrder=ix;b.TextXAlignment=Enum.TextXAlignment.Left
     model:connect(b.MouseButton1Click,function()selectChange(ix)end)
     row={button=b};changeRows[ix]=row
    end
    row.id=plan.index[c.id] and c.id or (c.parent and plan.index[c.parent] and c.parent)
    local b=row.button;b.Visible=true;b.Interactable=not not row.id
    b.Text=(replacement and 'Replace' or c.action)..' · '..c.name..(row.id and (row.id==c.id and '  ↗ Select' or '  ↗ Select parent') or '')
   end
  end
  changeList.LayoutOrder=101;changeList.Visible=count==0 or #plan.changes>count
  changeList.Text=count==0 and 'No layer changes.' or 'Additional changes omitted from this list.'
 end
 previewClick=function()
  assert(document,'Receive a design first.');options.allowClassChanges=false
  previewPlan=nil;refreshAction()
  if Assets then Assets.pending(document,plugin,Importer)end

  previewPlan=Importer.prepare(document,target,table.clone(options));local s,q=previewPlan.stats,previewPlan.quality
  pendingImages=Assets and #Assets.pending(document,plugin,Importer)or 0
  reviewSummary.Text=document.design.name;reviewTarget.Text=target:GetFullName()
  for key,i in metrics do i.Text=tostring(s[key])end
  preserved.Text=string.format('%d local %s protected · %d %s',s.conflicts,s.conflicts==1 and 'property' or 'properties',s.classChanges,s.classChanges==1 and 'replacement' or 'replacements')
  uploadSummary.Text=pendingImages==0 and 'No new uploads' or pendingImages==1 and '1 new upload' or string.format('%d new uploads',pendingImages)
  imageSummary.Text=pendingImages>0 and 'New image assets are resolved before Studio objects are changed.'or 'Existing image mappings will be reused.'
  local lines={string.format('%d native layers\n%d image surfaces\n%d smoothed surfaces\n%d covered by ancestor images\n%d substituted fonts\n%d native layouts',q.native,q.images,q.smoothed,q.covered,q.fonts,q.layouts)}
  if document.options then table.insert(lines,'Text mode: '..tostring(document.options.textMode or 'legacy'));table.insert(lines,document.options.behaviors and 'Panel actions enabled by the design.'or 'Optional panel actions are off.')end
  if document.tokens then table.insert(lines,string.format('%d token sets · %d themes retained',#document.tokens.sets,#document.tokens.themes))end
  for index,item in q.items do if index<=150 then table.insert(lines,item.name..' — '..item.detail)end end
  if #q.items>150 then table.insert(lines,'Additional quality entries omitted. Use a smaller selection for the complete list.')end;qualityText.Text=table.concat(lines,'\n')
  renderChanges(previewPlan)
  inspect(previewPlan,token)
  local warnings=table.clone(previewPlan.warnings)
  if options.force then table.insert(warnings,'Design values overwrite unlocked local appearance edits. Explicit locks remain protected.')end
  if options.hideRemoved then table.insert(warnings,'Removed layers will be hidden and retained.')end
  warningList.Text=#warnings>0 and table.concat(warnings,'\n')or 'No additional warnings.'
  review.warnings.toggle.Text='Warnings & local edits · '..#warnings
  replacementCard.Visible=s.classChanges>0;local replacements={}
  for _,item in previewPlan.items do if item.kind=='class'then table.insert(replacements,item.props.Name..': '..item.existing.ClassName..' → '..item.class..(item.template and ' / template revision updated'or ''))end end
  replacementDetail.Text='These objects require replacement:\n'..table.concat(replacements,'\n')
  showTab('Review');show('Nothing has changed in Studio.')
  if revision then
   local ok=pcall(Assets.inbox,token,revision.."/report")
   if not ok then show("Newer version available or expired. Reviewing your received copy.")end
  end
 end
 local captions={
  {'Validating design','Checking the import plan','Comparing Studio objects','Checking for changes','Reviewing the destination'},
  {'Resolving image assets','Preparing images','Working through images','Matching image assets','Getting images ready'},
  {'Creating and updating UI','Building the interface','Applying layer changes','Updating Studio objects','Putting the UI together'},
  {'Finalizing import','Finishing up','Wrapping up the import','Getting ready to verify','Almost done'},
 }
 local nextCaption={1,1,1,1}
 local function rotateCaption()
  local choices=captions[currentStep]
  local index=nextCaption[currentStep]
  progressCaption.Text=choices[index]
  nextCaption[currentStep]=index%#choices+1
  captionTask=task.delay(3,rotateCaption)
 end
 local function progress(step,fraction,detail)
  if currentTab~='Progress'then showTab('Progress')end
  if currentStep~=step or not captionTask then
   stopCaptions();currentStep=step;rotateCaption()
  end
  local portion=math.clamp((step-1+(fraction or 0))/#stageRows,0,1)
  progressFill.Size=UDim2.fromScale(portion,1)
  progressValue.Text=string.format('%d%%',math.floor(portion*100+.5))
  for i,row in stageRows do
   model:style(row,{TextColor3=i==step and 'text' or 'muted'})
   model:style(row.Stage,{BackgroundColor3=i<step and 'green' or i==step and 'accent' or 'dim'})
  end
  progressDetail.Text=detail or '';task.wait()
 end
 local function imageProgress(index,total,name)
  local safeName=tostring(name):gsub('&','&amp;'):gsub('<','&lt;'):gsub('>','&gt;')
  progress(2,(index-1)/math.max(1,total),string.format('<b>Image %d of %d:</b> %s',index,total,safeName))
 end
 applyClick=function()
  assert(document and previewPlan,'Review the import first.');assert(not unknownUpload,'Resolve the unknown upload outcome before another import.')
  assert(previewPlan.stats.classChanges==0 or options.allowClassChanges,'Approve the replacements in this reviewed import first.')
  progressDesign.Text=document.design.name..' → '..target:GetFullName();progress(1,nil,'Checking the scene against the reviewed plan.')
  local latest=Importer.prepare(document,target,table.clone(options))
  local function checkTargets()
   Importer.checkRows(previewPlan,latest)
   assert(Importer.sameReplacements(previewPlan,latest),'Replacement targets changed. Review the import again.')
  end
  checkTargets()
  for key,value in latest.stats do assert(value==previewPlan.stats[key],'The scene changed. Review the import again.')end
  progress(2,nil,pendingImages>0 and 'Resolving new image assets.'or 'Reusing existing image mappings.')
  if Assets then Assets.upload(document,plugin,token,imageProgress,Importer)end
  progress(3,0,'Creating native UI and retaining compatible existing objects.');latest=Importer.prepare(document,target,table.clone(options))
  checkTargets()
  local imported=Importer.apply(latest,function(done,total)progress(3,total>0 and done/total or nil,string.format('%d of %d objects processed.',done,total))end)
  progress(4,1,'The Studio undo operation is complete.');lastImported=imported;clearVerification();Selection:Set({imported})
  local s,q=latest.stats,latest.quality
  successTitle.Text=document.design.name;successTarget.Text=target:GetFullName()
  successSummary.Text=string.format('%d added · %d updated · %d unchanged · %d images assigned',s.added,s.updated,s.unchanged,q.images)
  resultMetrics.added.Text=tostring(s.added);resultMetrics.updated.Text=tostring(s.updated);resultMetrics.images.Text=tostring(q.images);resultMetrics.conflicts.Text=tostring(s.conflicts)
  completionEdits.Text=string.format('%d local property overrides were preserved. Explicit locks remain protected.',s.conflicts)
  previewPlan=nil;options.allowClassChanges=false;showTab('Complete');show('Check object properties and layout next.');return imported
 end
 local function selectFinding(finding)
  local i=finding and finding.instance;if i and i.Parent then Selection:Set({i});show('Selected '..i:GetFullName())else show('The object is no longer available. Verify again.',true)end
 end
 verifyClick=function()
  assert(document,'Receive the same design from Penpot or open its bundle before verifying.');clearVerification();showTab('Verify');verifySummary.Text='Checking objects, properties, fonts and layout…';task.wait()
  local key=document.source.fileId..'/'..document.source.rootId;local selected=Selection:Get()[1];local auditTarget
  while selected do if selected:GetAttribute('P2R_Design')==key then auditTarget=selected;break end;selected=selected.Parent end
  auditTarget=auditTarget or(lastImported and lastImported.Parent and lastImported)or target
  local report=Importer.verify(document,auditTarget,table.clone(options));lastVerification=report;reportButton.Visible=revision~=nil
  local function count(n,word)return tostring(n)..' '..word..(n==1 and '' or 's')end
  verifySummary.Text=table.concat({count(report.errors,'issue'),count(report.warnings,'warning'),count(report.notes,'note'),count(report.checks,'check')},' · ')
  verifyList.Visible=true
  local function findingRow(ix,title,message,selectable)
   local row=findings[ix]
   if not row then
    row=order(model:card(verifyList),ix);findings[ix]=row
    local pick=order(button(row,'Finding',false,true),1)
    pick.AutomaticSize=Enum.AutomaticSize.Y;pick.Size=UDim2.new(1,0,0,layout.findingHeading)
    pick.TextXAlignment=Enum.TextXAlignment.Left;pick.FontFace=semibold;pick.TextSize=14
    pick:SetAttribute('TextRole','text');model:style(pick,{TextColor3='text'})
    order(wrapped(row,''),2).Name='Description'
    model:connect(pick.MouseButton1Click,function()
     if not busy then selectFinding(lastVerification and lastVerification.issues[ix])end
    end)
   end
   local pad=row:FindFirstChildOfClass('UIPadding')
   local inset=UDim.new(0,selectable and layout.inset or 8)
   pad.PaddingTop=inset;pad.PaddingBottom=inset
   row.Description.TextYAlignment=selectable and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
   row.Visible=true;row.Finding.Visible=selectable;row.Finding.Text=title;row.Description.Text=message
  end
  if #report.issues==0 then findingRow(1,'','No object-property findings. Visual review is still needed.',false)end
  for ix,finding in report.issues do if ix>150 then break end
   local level=({error='Issue',warning='Warning',note='Note'})[finding.level] or finding.level
   findingRow(ix,level..' · '..finding.name..(finding.instance and ' ↗' or ''),finding.message,true)
  end
  if #report.issues>150 or report.omitted>0 then findingRow(math.min(#report.issues,150)+1,'','Some findings were omitted. Resolve these and verify again.',false)end
  show('Verification is read-only. Visual review is still needed.');return report
 end
 checkConnection=function()
  setConnection('Checking…');helperState.Text='Checking the local helper…';task.wait()
  local ok,value=pcall(function()return Assets.connect()end)
  if not ok then
   token=nil;setConnection('Not connected','amber');if model.inboxCount then model.inboxCount(nil)end
   helperState.Text='Start the helper and check Studio’s HTTP permission.'
   uploadBadge.Text='Optional';uploadInfo.Text='Connect the helper to check image uploads.'
   return false
  end
  token=value;setConnection('Connected','green')
  -- extra start
  if model.inboxCount and Assets.inbox then
   local fetched,result=pcall(Assets.inbox,token,'')
   model.inboxCount(fetched and result and result.items and #result.items or nil)
  end
  -- extra end
  helperState.Text='127.0.0.1 · This computer'
  local checked,status=pcall(Assets.status,token)
  local ready=checked and status and status.configured
  uploadBadge.Text=ready and 'Ready' or 'Optional'
  uploadInfo.Text=ready and 'Image uploads are enabled for this helper session.' or checked and 'Configure uploads only when new image assets need a key.' or 'Upload status unavailable. Design transfer is connected.'
  pcall(function()plugin:SetSetting('SetupSeen_v2',true)end);return true
 end
 local function openHelperPage(route)
  local connected,session=pcall(Assets.connect)
  if not connected then
   showTab('Setup');checkConnection();setupHelp.Visible=true
   show('Start the local helper to open this page.')
   return
  end
  token=session
  local response=Http:RequestAsync({Url='http://127.0.0.1:43129/'..route,Method='POST',Headers={Authorization='Bearer '..token}})
  assert(response.Success,'Update and restart the helper to open this page.')
  show(route=='open-github' and 'Opened GitHub.' or route=='open-download' and 'Opened the helper download page.' or route=='open-tools' and 'Send a board in your browser, then click Receive from Penpot.' or 'Opened helper setup in your browser.')
 end
 local function openSetup()openHelperPage('open-setup')end
 local function bind(b,fn)model:connect(b.MouseButton1Click,function()guard(fn)end)end
 bind(helperDownload,function()openHelperPage('open-download')end)
 local function receiveDesign()
  assert(Assets,'Assets module is missing')
  show('Receiving design…')
  token=Assets.connect();setConnection('Connected','green')
  loadDocument(Assets.receive(token))
 end
 local function designAction()
  if document then return previewClick()end
  return receiveDesign()
 end
 inspect,clearPreview=require(script.Parent.Inspector)(model,reviewPage,Assets,bind,previewClick)
 -- extra start
 local toolsPage=page('Tools','Tools','Game UI')
 local meter=page('Meter','Meter template','Create a reusable health or progress bar.')
 local focus=page('Focus','Controller focus','Check panel navigation and restore focus.')
 local preview=page('Viewport','3D preview','Fit a collectible to a viewport.')
 require(script.Parent.GameTools).mount(model,meter,bind,button,label,focus,preview)
 local experiments=page("Rendering","Advanced rendering","Only compatible layers are affected.")
 local expCard=experiments
 expCard.LayoutOrder=4
 local switches={}
 for _,v in {{"clip","Clip rounded cards"},{"labels","Live gradient counters"},{"outlines","Live gradient outlines"},{"spans","Flexible grid spans"},{"grow","Grow column labels"}}do
  local key,name=v[1],v[2]
  local b=button(experiments,name.." · Off")
  switches[key]=b
  bind(b,function()
   local nextFlags=table.clone(flags);nextFlags[key]=not flags[key]
   if original then
    local nextDoc=Extra.adjust(original,nextFlags);Importer.validate(nextDoc)
    document=nextDoc;clearVerification();invalidate()
   end
   flags=nextFlags;show("Options changed. Review again.")
  end)
 end
 -- extra end
 local inbox=model:stack(advancedFrame["More options"],"Board inbox",6);inbox.LayoutOrder=5
 wrapped(inbox,"Saved .penpot file · Recommended")
 bind(button(inbox,"Open in helper"),function()openHelperPage("open-tools")end)
 -- archive start
 local Archive=require(script.Parent.Archive)
 local saved
 wrapped(inbox,"Studio only · Experimental. Basic shapes and text only.")
 local openArchive=button(inbox,"Try direct .penpot import")
 local names=model:label(inbox,"",11,"muted");names.Visible=false
 local numberBox=model:textbox(inbox,"Board number");numberBox.Visible=false
 local startBox=model:textbox(inbox,"Optional starting screen name");startBox.Visible=false
 local useBoard=button(inbox,"Load saved board");useBoard.Visible=false
 bind(openArchive,function()
  local file=game:GetService("StudioService"):PromptImportFileAsync({"penpot"})
  if not file then return end
  saved=nil;names.Visible=false;numberBox.Visible=false;useBoard.Visible=false;startBox.Visible=false
  show("Reading saved boards…");saved=Archive.read(file:GetBinaryContents())
  local lines={}
  for ix,v in saved do table.insert(lines,ix.." · "..v.name.." · "..v.map[v.id].selrect.width.." × "..v.map[v.id].selrect.height)end
  names.Text=table.concat(lines,"\n");names.Visible=true;numberBox.Text="1";numberBox.Visible=true;startBox.Text="";startBox.Visible=true;useBoard.Visible=true
  show("Choose a board. Leave the starting screen blank for a static design.")
 end)
 bind(useBoard,function()
  local board=assert(saved[tonumber(numberBox.Text)],"Enter a board number")
  local start
  if startBox.Text~="" then
   for _,id in board.map[board.id].shapes or {}do
    local s=board.map[id]
    if s and s.type=="frame" and s.name==startBox.Text then assert(not start,"Ambiguous starting screen");start=id end
   end
   assert(start,"Choose a direct child screen by name")
  end
  loadDocument(Archive.convert(board,start))
 end)
 -- archive end
 local list=model:label(inbox,"",11,"muted");list.Visible=false
 local choice=model:textbox(inbox,"Board number");choice.Visible=false
 local pick=button(inbox,"Receive selected revision");pick.Visible=false
 local boards
 local browse=button(inbox,"Browse board inbox")
 local function browseInbox()
  token=Assets.connect();boards=Assets.inbox(token,"").items
  local lines={}
  for ix,v in boards do table.insert(lines,ix.." · "..v.name.." · r"..v.revision)end
  list.Text=#lines>0 and table.concat(lines,"\n") or "Inbox empty";list.Visible=true;choice.Visible=#lines>0;pick.Visible=choice.Visible
  -- extra start
  if model.boardList then model.boardList(boards,function(ix)
   local v=boards[ix];local path="/"..v.session.."/"..v.revision
   loadDocument(Assets.inbox(token,path));revision=path;show("Received revision "..v.revision)
  end)end
  -- extra end
 end
 bind(browse,browseInbox)
 bind(pick,function()
  local v=assert(boards[tonumber(choice.Text)],"Enter a board number")
  local path="/"..v.session.."/"..v.revision
  loadDocument(Assets.inbox(token,path));revision=path;show("Received revision "..v.revision)
 end)
 reportButton=button(verifyPage,"Send findings to Penpot")
 reportButton.LayoutOrder=60;reportButton.Visible=false
 bind(reportButton,function()
  assert(lastVerification and revision,"Receive a board from the inbox and verify first")
  local issues={}
  for _,v in lastVerification.issues do
   local id=v.instance and v.instance:GetAttribute("P2R_Id")
   if id and #issues<100 then table.insert(issues,{id=id:match("^(.-)::") or id,code=v.code})end
  end
  Assets.inbox(token,revision.."/report",{issues=issues});show("Refresh the Penpot inbox to view findings.")
 end)
 bind(receive,receiveDesign)
 bind(open,function()local file=game:GetService('StudioService'):PromptImportFileAsync({'json'});if file then local data=file:GetBinaryContents();assert(#data<=64000000,'Bundle exceeds 64 MB');loadDocument(data)end end)
 bind(useJSON,function()loadDocument(json.Text)end)
 bind(targetButton,function()local selected=Selection:Get()[1];assert(not selected or selected==game.StarterGui or selected:IsA('ScreenGui')or Extra and selected:IsA('SurfaceGui')or selected:IsA('GuiObject'),'Select StarterGui, a ScreenGui, or a UI container.');target=selected or game.StarterGui;targetLabel.Text=target:GetFullName();invalidate();show(document and 'Destination changed. Review again.' or 'Destination selected.')end)
 bind(designPrimary,designAction);bind(reviewPrimary,applyClick);bind(verifyButton,verifyClick);bind(completeVerify,verifyClick)
 local function retryUpload()
  if unknownUpload then return end
  local previous=failedPlan
  previewClick()
  -- A retry may only resume the reviewed upload, never silently accept a changed plan.
  if not previous or unknownUpload or previewPlan.stats.classChanges>0 then return end
  if previous.target~=target or previous.document~=document then return end
  for key,value in previewPlan.stats do if previous.stats[key]~=value then return end end
  progress(2,0,'Retrying unresolved images.')
  if token then token=Assets.connect()end
  Assets.upload(document,plugin,token,imageProgress,Importer)
  failedPlan=nil;showTab('Design');previewClick()
  show('Image mappings updated. Review before importing.')
 end
 bind(retryReview,retryUpload);bind(checkHelper,checkConnection);bind(setupButton,openSetup);bind(failureSetup,function()showTab('Setup');checkConnection()end)
 local function saveTemplate()
  local key=templateKey.Text;local before=Importer.getTemplates()[key];Importer.mapTemplate(key,Selection:Get()[1]);invalidate();refreshTemplates();mappingsArea.Visible=true;remapNotice.Visible=before~=nil;templateStatus.Text=before and 'Mapping revision updated. Existing clones are unchanged.'or 'Template mapping saved.';mapTemplate.Text='Update template mapping'
 end
 bind(mapTemplate,saveTemplate)
 local fields,fieldCard=model:disclosure(templatesPage,"Mark a template field");fieldCard.LayoutOrder=4
 label(fields,"Select a plain TextLabel or ImageLabel in your template. Choose its matching Penpot field.",11,"muted")
 for _,name in {"Title","Price","Icon","Clear field"}do
  bind(button(fields,name),function()
   local i=Selection:Get()[1]
   assert(i and (name=="Clear field" and i:GetAttribute("BridgeSlot") or name=="Icon" and i:IsA("ImageLabel") or (name=="Title" or name=="Price") and i:IsA("TextLabel") and not i.RichText),"Select the matching template label")
   local history=game:GetService("ChangeHistoryService")
   local id=assert(history:TryBeginRecording("BridgeSlot","Mark template field"))
   if name=="Clear field" then i:SetAttribute("BridgeSlot",nil)else i:SetAttribute("BridgeSlot",name)end
   history:FinishRecording(id,Enum.FinishRecordingOperation.Commit);invalidate();show("Template field updated")
  end)
 end
 model:connect(templateKey:GetPropertyChangedSignal('Text'),function()
  local mapped=Importer.getTemplates()[templateKey.Text]
  mapTemplate.Text=mapped and 'Update template mapping'or 'Map selected component'
  remapNotice.Visible=false
  if mapped then templateStatus.Text='Mapped revision '..tostring(mapped.revision):sub(1,8)..'. Map again to capture the selected component.' else selectionHint()end
 end)
 for _,b in {backReview,backToImport}do model:connect(b.MouseButton1Click,function()if not busy then showTab('Design')end end)end
 bind(failureBack,function()if unknownUpload then showTab('Design')else previewClick()end end)
 -- extra start
 local panel=require(script.Parent.Hierarchy)
 panel(model,{refreshInbox=function()guard(browseInbox)end,page=page,nav=nav,show=showTab,bind=bind,go=function(name)
  if busy then return end
  if name=='Review' then
   if not document then showTab('NoReview');return end
   if unknownUpload then showTab('Failure');return end
   guard(previewClick)
  elseif name=='Verify' and not document then showTab('NoVerify')
  else showTab(name)end
 end,selection=Selection,selectedTarget=function()return target end,
 chooseTarget=function(selected)
  assert(selected and selected:IsDescendantOf(game) and (selected:IsA('ScreenGui') or selected:IsA('SurfaceGui') or selected:IsA('GuiObject')),'Select a ScreenGui, SurfaceGui or UI object in Explorer.')
  target=selected;targetLabel.Text=target:GetFullName();invalidate();showTab('Design')
 end,
 archive=openArchive,applyJSON=useJSON,templateKey=templateKey,mapped=mappingsArea,
 mapping=mapTemplate,remap=remapNotice,verifyIntro=verifyIntro,verifyButton=verifyButton,
 front=front,review=review,options=options,switches=switches,controls=controls,invalidate=invalidate,
 inbox=inbox,browse=browse,pick=pick,list=list,choice=choice,openHelper=openHelperPage,
 helper=helperCard,check=checkHelper,badge=helperBadge,upload=uploadCard,uploadBadge=uploadBadge,setup=setupButton,
 download=helperDownload,help=setupHelpFrame,fields=fieldCard,template=templateCard,
 starter=function()target=game.StarterGui;targetLabel.Text='StarterGui';invalidate();showTab('Design')end})
 -- extra end
 local navDefinitions={{'Design','Import','↓','compactDownload'},{'Verify','Verify','✓','compactScan'},{'Templates','Templates','▦','compactComponent'},{'Setup','Connection','⌁','compactPlug'}}
 if not model.arrange then for index,d in navDefinitions do
  local b=button(model.rail,d[3],false,true);b.Name=d[2];b.Size=UDim2.fromOffset(37,37);b.Position=index==4 and UDim2.new(0,8,1,-98)or UDim2.fromOffset(8,14+(index-1)*47);nav[d[1]]=b
  local icon=model:icon(b,d[4],22);if icon then b.Text=''end
  local marker=model:new('Frame',b,{Name='Active indicator',Position=UDim2.new(0,-8,.5,-9),Size=UDim2.fromOffset(2,18),BorderSizePixel=0,Visible=false});model:style(marker,{BackgroundColor3='text'});model:round(marker,2)
  model:connect(b.MouseButton1Click,function()if not busy then showTab(d[1])end end)
 end
 end
 local themeButton=button(model.rail,'☀',false,true);themeButton.Name='Switch appearance';themeButton.Position=UDim2.new(0,8,1,-51);themeButton.Size=UDim2.fromOffset(37,37)
 local sun=model:icon(themeButton,'compactSun',22);local moon=model:icon(themeButton,'compactMoon',18);if sun and moon then themeButton.Text='';sun.Visible=theme=='dark';moon.Visible=theme=='light'end
 setTheme=function(value)if not palettes[value]then return end;theme=value;model:theme(palettes[value]);if sun and moon then sun.Visible=value=='dark';moon.Visible=value=='light'else themeButton.Text=value=='dark'and'☀'or'☾'end;pcall(function()plugin:SetSetting('BridgeAppearance',value)end);refreshAction()end
 model:connect(themeButton.MouseButton1Click,function()if not busy then setTheme(theme=='dark'and'light'or'dark')end end)
 model:connect(model.footer.MouseButton1Click,function()if not busy then showTab('Setup')end end)
 local function destroy()if destroyed then return end;destroyed=true;clearPreview();stopCaptions();model:destroy();toolbar:Destroy();if not hostMode then widget:Destroy()end end
 model:connect(toggle.Click,function()if hostMode then root.Visible=not root.Visible else widget.Enabled=not widget.Enabled end end);model:connect(plugin.Unloading,destroy)
 controls.document=json;controls.helperState=helperState;controls.connection=model.footer;controls.verify=verifyButton;controls.verifySummary=verifySummary;controls.verifyList=verifyList;controls.receive=receive;controls.open=open;controls.target=targetButton;controls.advanced=advancedFrame;controls.theme=themeButton;controls.completeVerify=completeVerify;controls.backToImport=backToImport;controls.progressFill=progressFill;controls.progressValue=progressValue;controls.progressCaption=progressCaption;controls.results=resultMetrics;controls.replacement=replacementCard
 setConnection('Not checked');showTab('Design');statuses.Design.Text='Receive the latest design sent from Penpot.'
 Front.style(model,{
  primaryButtons={verifyButton,completeVerify,mapTemplate,retryReview},
  workflowCards={verifyIntro,templateCard,helperCard,uploadCard,completionCard},
  workflowLabels={progressCaption,successTitle},
  externalButtons={setupButton,failureSetup,helperDownload},
 })
 return {widget=widget,root=root,retry=function()return guard(retryUpload)end,mapTemplate=function()return guard(saveTemplate)end,destroy=destroy,controls=controls,loadDocument=loadDocument,checkConnection=checkConnection,setTheme=setTheme,getTheme=function()return theme end,navigate=showTab,getCurrentTab=function()return currentTab end,getOptions=function()return table.clone(options)end,getTarget=function()return target end,getDocument=function()return document end,getVerification=function()return lastVerification end,selectChange=selectChange,selectFinding=function(index)selectFinding(lastVerification and lastVerification.issues[index])end,preview=function()return guard(previewClick)end,apply=function()return guard(applyClick)end,verify=function()return guard(verifyClick)end,receive=function()return guard(receiveDesign)end,designAction=function()return guard(designAction)end}
end
