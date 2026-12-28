import 'dart:io';


import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/templates.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'studio_test.dart' show capture,fonts,screenshot,settle,start;

Future<void> ctrl(WidgetTester t,LogicalKeyboardKey k,{bool shift=false})async{
 await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
 if(shift)await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
 await t.sendKeyEvent(k);
 if(shift)await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
 await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
 await settle(t);
}

Offset canvasPoint(WidgetTester t,Offset page){
 final finder=find.byType(Artboard);
 final a=t.state<ArtboardState>(finder);
 return t.getTopLeft(finder)+a.origin+page*(a.fit*a.zoom);
}
Editor squares(){
 final page=Sheet('等距演示',width:800,height:450,layers:[
   for(final x in [100,320,570])Layer('panel',props:{'x':x,'y':180,'w':100,'h':90,'color':'#5266E1','name':'方块 $x'}),
 ]);
 return Editor(Design(pages:[page]));
}

void main(){
 if(capture)setUpAll(fonts);
 testWidgets('Combination palette and WOD layout with key, spacing and preview', (t)async{
  final e=Editor(telemetryExample());
  await start(t,e);
  await t.tap(find.text('组合块'));await settle(t);
  await screenshot(t,'blocks');
  final meters=e.page.layers.where((l)=>l.type=='ring').map((l)=>l.id).toList();
  e.select(meters.take(3));await settle(t);
  expect(find.text('快速排列'),findsOneWidget);
  await screenshot(t,'arrange');
  await t.tap(find.text('基准').first);await settle(t);
  expect(find.text('基准对象'),findsOneWidget);
  await screenshot(t,'key');
  await t.tap(find.text('选区').first);await settle(t);
  await t.tap(find.text('排网格'));await settle(t);
  expect(layoutUnits(e.selected).last.rect.left,48);
  e.undo();await settle(t);
  await t.sendKeyEvent(LogicalKeyboardKey.f5);await settle(t);
  await screenshot(t,'telemetry');
  await t.sendKeyEvent(LogicalKeyboardKey.escape);await settle(t);
  await t.tap(find.byKey(const ValueKey('block:meter')));await settle(t);
  expect(e.selected.length,4);
  expect(layoutUnits(e.selected).length,1);
  if(capture)File('build/Telemetry.aether').writeAsStringSync(telemetryExample().encode());
 });
 testWidgets('Drag shows live equal spacing, escape cancels and a release commits once',(t)async{
  final e=squares();
  await start(t,e);
  final first=canvasPoint(t,const Offset(620,225));
  final g=await t.startGesture(first,kind:PointerDeviceKind.mouse);
  await g.moveTo(canvasPoint(t,const Offset(591,226)));await settle(t);
  final a=t.state<ArtboardState>(find.byType(Artboard));
  expect(a.measurements,hasLength(2));
  expect(a.measurements.first.value,120);
  await screenshot(t,'measurement');
  await t.sendKeyEvent(LogicalKeyboardKey.escape);await g.up();await settle(t);
  expect(e.busy,false);expect(e.page.layers.last.rect.left,570);expect(e.past,isEmpty);
  await t.dragFrom(first,canvasPoint(t,const Offset(591,226))-first);
  await settle(t);expect(e.past,hasLength(1));expect(e.selected.single.rect.left,540);
 });
 testWidgets('Ctrl drag keeps original and Ctrl+D repeats vector; paste, in-place and Tab', (t)async{
  final e=squares();
  await start(t,e);
  final from=canvasPoint(t,const Offset(150,225));
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  final gesture=await t.startGesture(from,kind:PointerDeviceKind.mouse);
  await gesture.moveTo(canvasPoint(t,const Offset(150,355)));await settle(t);
  expect(find.byType(Component),findsNWidgets(4));
  await gesture.up();await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settle(t);
  expect(e.page.layers.length,4);
  expect(e.selected.single.rect.top,closeTo(310,.001));
  await ctrl(t,LogicalKeyboardKey.keyD);
  expect(e.selected.single.rect.top,closeTo(440,.001));
  e.select([e.page.layers.first.id]);await settle(t);
  await ctrl(t,LogicalKeyboardKey.keyC);
  await ctrl(t,LogicalKeyboardKey.keyV);
  expect(e.selected.single.rect.left,116);
  await ctrl(t,LogicalKeyboardKey.keyV);
  expect(e.selected.single.rect.left,132);
  await ctrl(t,LogicalKeyboardKey.keyV,shift:true);
  expect(e.selected.single.rect.left,100);
  await t.sendKeyEvent(LogicalKeyboardKey.tab);await settle(t);
  expect(e.selected.single.id,e.page.layers.first.id);
 });
 testWidgets('All inspector types fit compact desktop and support small bounds',(t)async{
   final e=Editor(Design());
   await start(t,e,size:const Size(960,590));
   for(final key in catalog.keys){
    e.apply([{'op':'add','type':key,'props':{'w':24,'h':22}}]);
    await settle(t);
    expect(t.takeException(),isNull,reason:key);
   }
   e.select(e.page.layers.map((l)=>l.id));await settle(t);
   expect(t.takeException(),isNull);
   final finder=find.byType(Artboard);
   final key=t.widget<Artboard>(finder).captureKey;
   await t.runAsync(()async{
    final b=key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img=await b.toImage();
    expect(img.width,1280);expect(img.height,720);img.dispose();
   });
 });
}

