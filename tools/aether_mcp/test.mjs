import assert from 'node:assert/strict';
import {Client} from '@modelcontextprotocol/sdk/client/index.js';
import {StdioClientTransport} from '@modelcontextprotocol/sdk/client/stdio.js';
import {fileURLToPath} from 'node:url';
import {join, resolve} from 'node:path';
import {chmod, mkdir, mkdtemp, readFile, readdir, rm, symlink, writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {execFileSync} from 'node:child_process';
import {discoverSessions, studioHomes} from './studio.mjs';

async function testPosixSecurity() {
  // Verify per-user root selection matches storage.dart across platforms.
  const linuxHomes = studioHomes({
    env: {XDG_RUNTIME_DIR: '/run/user/1001', XDG_STATE_HOME: '/home/alice/.state', HOME: '/home/alice'},
    platform: 'linux',
    tempDir: '/tmp',
    uid: 1001,
  });
  assert.deepEqual(linuxHomes, [
    join(resolve('/run/user/1001'), 'AetherStudio'),
    join(resolve('/home/alice/.state'), 'AetherStudio'),
    join(resolve('/home/alice'), '.local', 'state', 'AetherStudio'),
    join(resolve('/tmp'), 'AetherStudio-1001'),
  ]);
  assert.ok(!linuxHomes.includes(join(resolve('/tmp'), 'AetherStudio')));

  const macHomes = studioHomes({
    env: {HOME: '/Users/alice'},
    platform: 'darwin',
    tempDir: '/tmp',
    uid: 501,
  });
  assert.deepEqual(macHomes, [
    join(resolve('/Users/alice'), 'Library', 'Application Support', 'AetherStudio'),
    join(resolve('/tmp'), 'AetherStudio-501'),
  ]);

  const winHomes = studioHomes({
    env: {LOCALAPPDATA: '/win/local', APPDATA: '/win/roaming'},
    platform: 'win32',
    tempDir: '/win/temp',
  });
  assert.deepEqual(winHomes, [
    join(resolve('/win/local'), 'AetherStudio'),
    join(resolve('/win/roaming'), 'AetherStudio'),
    join(resolve('/win/temp'), 'AetherStudio'),
  ]);

  const validKey = 'a'.repeat(72);
  const descriptor = JSON.stringify({pid: process.pid, port: 43210, key: validKey});

  // Verify foreign-owned directory and foreign-owned descriptor are skipped on POSIX.
  const makeStat = ({dir = false, file = false, link = false, uid = 1001, mode = 0o700}) => ({
    isDirectory: () => dir,
    isFile: () => file,
    isSymbolicLink: () => link,
    uid,
    mode,
    mtimeMs: 1000,
  });
  // Exercise both checks even on Windows, and ensure rejection precedes reading the key.
  async function checkSession(dir, file, expected) {
    let reads = 0;
    const sessions = await discoverSessions(['/fake/home'], {
      platform: 'linux',
      uid: 1001,
      lstatFn: async p => p === '/fake/home'
        ? makeStat({dir: true, ...dir})
        : makeStat({file: true, mode: 0o600, ...file}),
      readdirFn: async () => [`bridge-${process.pid}.json`],
      readFileFn: async () => { reads++; return descriptor; },
      isAliveFn: () => {},
    });
    assert.equal(reads, expected);
    assert.equal(sessions.length, expected);
  }
  await checkSession({}, {}, 1);
  for (const unsafe of [{uid: 0}, {link: true}, {mode: 0o770}, {mode: 0o707}]) {
    await checkSession(unsafe, {}, 0);
    await checkSession({}, unsafe, 0);
  }

  // Real filesystem POSIX checks: symlinks and group/world-writable directories.
  if (process.platform !== 'win32') {
    const scratch = await mkdtemp(join(tmpdir(), 'aether-mcp-posix-'));
    try {
      const safeDir = join(scratch, 'safe');
      await mkdir(safeDir, {mode: 0o700});
      const safeDesc = join(safeDir, `bridge-${process.pid}.json`);
      await writeFile(safeDesc, descriptor, {mode: 0o600});
      await chmod(safeDir, 0o700);
      await chmod(safeDesc, 0o600);

      // Symlinked directory must be ignored.
      const linkedDir = join(scratch, 'linked-dir');
      await symlink(safeDir, linkedDir);
      assert.equal((await discoverSessions([linkedDir])).length, 0);

      // Symlinked descriptor file must be ignored.
      const dirWithLinkedFile = join(scratch, 'dir-with-linked-file');
      await mkdir(dirWithLinkedFile, {mode: 0o700});
      await chmod(dirWithLinkedFile, 0o700);
      await symlink(safeDesc, join(dirWithLinkedFile, `bridge-${process.pid}.json`));
      assert.equal((await discoverSessions([dirWithLinkedFile])).length, 0);

      // Group-writable and world-writable directories must be ignored.
      const groupWritable = join(scratch, 'group-writable');
      await mkdir(groupWritable, {mode: 0o770});
      await chmod(groupWritable, 0o770);
      await writeFile(join(groupWritable, `bridge-${process.pid}.json`), descriptor, {mode: 0o600});
      assert.equal((await discoverSessions([groupWritable])).length, 0);

      const worldWritable = join(scratch, 'world-writable');
      await mkdir(worldWritable, {mode: 0o777});
      await chmod(worldWritable, 0o777);
      await writeFile(join(worldWritable, `bridge-${process.pid}.json`), descriptor, {mode: 0o600});
      assert.equal((await discoverSessions([worldWritable])).length, 0);

      // Safe 0700 directory with 0600 descriptor owned by current user must be discovered.
      const found = await discoverSessions([safeDir]);
      assert.equal(found.length, 1);
      assert.equal(found[0].pid, process.pid);
      assert.equal(found[0].port, 43210);
    } finally {
      await rm(scratch, {recursive: true, force: true});
    }
  }
}

await testPosixSecurity();
if (process.argv[2] === '--security-only') {
  console.log('Studio roots and session security OK');
  process.exit(0);
}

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
 assert.equal(c.getServerVersion().version,'0.2.1');
 const list=await c.listTools();
 assert.equal(list.tools.length,14);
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
 }else if(process.env.STUDIO_MULTIPAGE_TEST==='1'){
   assert.equal(state.review,false);
   assert.equal(state.pages.length,2);
   const firstPage=state.pages[0].id;
   const secondPage=state.pages[1].id;
   assert.equal(state.pageId,firstPage);
   // Validate and preview non-active page via pageId without switching active page.
   const page2Issues=await call('validate_layout',{pageId:secondPage});
   assert.equal(page2Issues.pageId,firstPage);
   assert.equal(page2Issues.targetPageId,secondPage);
   assert.ok(Array.isArray(page2Issues.issues));
   const page2Preview=await call('get_canvas_preview',{pageId:secondPage});
   assert.equal(page2Preview.pageId,firstPage);
   assert.equal(page2Preview.targetPageId,secondPage);
   // Edit non-active page via pageId shortcut (committed directly when reviewAI is false).
   const added=await call('create_component',{
     revision:state.revision,
     label:'跨页添加标签页',
     pageId:secondPage,
     type:'tabBar',
     props:{x:40,y:40,text:'概览|详情|日志'},
   });
   assert.equal(added.status,'committed');
   assert.equal(added.pageId,firstPage);
   const afterAdd=await call('get_document');
   assert.ok(afterAdd.pages[1].layers.some(l=>l.type==='tabBar'));
   // Switch active page via switch_page.
   const switched=await call('switch_page',{pageId:secondPage});
   assert.equal(switched.pageId,secondPage);
   const switchedBack=await call('switch_page',{pageId:firstPage});
   assert.equal(switchedBack.pageId,firstPage);
   // Review-gated theme edit must require review even when reviewAI is false.
   const themeReply=await call('apply_edits',{
     revision:switchedBack.revision,
     label:'提案 · 深色主题',
     edits:[{op:'theme',seed:'#099573',dark:true}],
   });
   assert.equal(themeReply.status,'waiting_for_user_review');
   const pendingDoc=await call('get_document');
   assert.equal(pendingDoc.seed,'#099573');
   assert.equal(pendingDoc.dark,true);
   console.log('multipage & theme review OK');
 }else if(process.env.STUDIO_RESIZE_TEST==='1'){
   assert.equal(state.review,false);
   const secondPage=state.pages[1].id;
   const resizeReply=await call('apply_edits',{
     revision:state.revision,
     label:'提案 · 调整页面尺寸',
     pageId:secondPage,
     edits:[{op:'resizePage',width:1440,height:900,background:'#17243C'}],
   });
   assert.equal(resizeReply.status,'waiting_for_user_review');
   const pendingDoc=await call('get_document');
   assert.equal(pendingDoc.pages[1].width,1440);
   assert.equal(pendingDoc.pages[1].height,900);
   assert.equal(pendingDoc.pages[1].background,'#17243C');
   console.log('resizePage review OK');
 }else{
 assert.equal(state.review,true);
 assert.equal(state.scope,'selection');
 assert.equal(state.selectedIds.length,1);
 const revision=state.revision;
 const selection=await call('get_selection');
 const cli=JSON.parse(execFileSync(process.execPath,[studio,'cli','get_selection','{}'],{encoding:'utf8'}));
 assert.equal(cli.revision,revision);
 const components=(await call('list_components')).components;
 assert.equal(Object.keys(components).length,36);
 assert.ok(components.ring && components.combo && components.number);
 for(const k of ['topBar','navRail','tabBar','breadcrumb','dataTable','treeView','listItem','settingRow','floatingBar','emptyState','radio','rangeSlider']){
   assert.ok(components[k],'Missing component '+k);
 }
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
 console.log('14 tools, CLI, preview, authorization, scope, stale writes, review OK');
 }
} finally {await c.close();}

