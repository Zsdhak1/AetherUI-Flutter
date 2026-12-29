import assert from 'node:assert/strict';
import {Client} from '@modelcontextprotocol/sdk/client/index.js';
import {StdioClientTransport} from '@modelcontextprotocol/sdk/client/stdio.js';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import {readFile,readdir} from 'node:fs/promises';
import {execFileSync} from 'node:child_process';

// Only run inside the isolated temporary directory supplied by the Flutter test.
const home=process.env.LOCALAPPDATA;
assert.ok(home?.includes('aether-mcp-fixture'));
const studio=fileURLToPath(new URL('studio.mjs',import.meta.url));
const transport=new StdioClientTransport({command:process.execPath,args:[studio],env:{...process.env,LOCALAPPDATA:home}});
const c=new Client({name:'studio-test-client',version:'1.0.0'});
await c.connect(transport);
async function call(name,args={},error=false){
 const r=await c.callTool({name,arguments:args});
 assert.equal(Boolean(r.isError),error,r.content[0].text);
 if(error)return r.content[0].text;
 if(name==='get_canvas_preview'){
   assert.equal(r.content[1].type,'image');
   assert.equal(Buffer.from(r.content[1].data,'base64').readUInt32BE(0),0x89504e47);
 }
 return JSON.parse(r.content[0].text);
}
try{
 const list=await c.listTools();
 assert.equal(list.tools.length,13);
 const state=await call('get_document');
 if(process.env.STUDIO_FLOW_TEST==='1'){
   assert.equal(state.flowRequiresReview,true);
   assert.equal(state.review,false);
   assert.equal(state.selectedIds.length,2);
   const request={op:'flow',action:'set',axis:'row',gap:24,cross:'center',members:state.selectedIds};
   const reply=await call('apply_edits',{revision:state.revision,label:'提案 · 横向自动布局',edits:[request]});
   assert.equal(reply.status,'waiting_for_user_review');
   const proposal=await call('get_selection');
   const flow=Object.values(proposal.flows)[0];
   assert.equal(flow.gap,24);assert.deepEqual(flow.members,state.selectedIds);
   assert.equal(proposal.layers[1].props.x,proposal.layers[0].props.x+proposal.layers[0].props.w+24);
   console.log('flow review OK');
 }else{
 assert.equal(state.review,true);
 assert.equal(state.scope,'selection');
 assert.equal(state.selectedIds.length,1);
 const revision=state.revision;
 const selection=await call('get_selection');
 const cli=JSON.parse(execFileSync(process.execPath,[studio,'cli','get_selection','{}'],{encoding:'utf8'}));
 assert.equal(cli.revision,revision);
 const components=(await call('list_components')).components;
 assert.equal(Object.keys(components).length,24);
 assert.ok(components.ring && components.combo && components.number);
 assert.ok((await call('export_flutter')).dart.includes('DesignPlayer'));
 await call('get_canvas_preview');
 await call('validate_layout');
 const fixture=process.env.FIXTURE_HOME;
 assert.ok(fixture.startsWith(process.env.FIXTURE_DIR));
 const file=(await readdir(fixture)).find(f=>f.startsWith('bridge-'));
 const {port}=JSON.parse(await readFile(join(fixture,file)));
 const unauthorized=await fetch('http://127.0.0.1:'+port+'/v1',{method:'POST',body:'{}'});
 assert.equal(unauthorized.status,403);
 const denied=state.pages[0].layers[0].id;
 await call('apply_edits',{revision,label:'out of scope',edits:[{op:'move',dx:1,dy:2},{op:'patch',ids:[denied],props:{x:550}}]},true);
 await call('align_distribute',{revision,label:'scope',mode:'sameWidth',ids:[selection.layers[0].id,denied]},true);
 await call('create_component',{revision,label:'no insert',type:'text'},true);
 await call('update_properties',{revision,label:'unlock',props:{aiLocked:false}},true);
 await call('move_resize',{revision:'expired',label:'old',x:500},true);
 assert.equal((await call('get_selection')).revision,revision);
 const reply=await call('apply_edits',{revision,label:'统一连接按钮',edits:[{op:'align',mode:'bounds',x:selection.layers[0].props.x+6,y:selection.layers[0].props.y+4},{op:'patch',props:{text:'设备参数'}}]});
 assert.equal(reply.status,'waiting_for_user_review');
 const pending=await call('get_selection');
 assert.equal(pending.layers[0].props.text,'设备参数');
 assert.equal(pending.layers[0].props.x,selection.layers[0].props.x+6);
 await call('undo_transaction',{revision:pending.revision},true);
 console.log('13 tools, CLI, preview, authorization, scope, stale writes, review OK');
 }
} finally {await c.close();}

