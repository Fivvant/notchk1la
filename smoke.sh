#!/bin/bash
set -eu
export PATH="$HOME/.cargo/bin:$PATH"
tmp=$(mktemp -d)
cp -R src Cargo.* build.rs Preview.h panel.m "$tmp/"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
python3 - <<'PY'
p='panel.m'
s=open(p).read().replace('@interface KeyPanel','''@interface TestDrag:NSObject
@property NSPasteboard *draggingPasteboard;
@end
@implementation TestDrag
-(id)draggingSource{return nil;}
-(NSDragOperation)draggingSourceOperationMask{return NSDragOperationCopy;}
@end
@interface KeyPanel''').replace(' change = -1;', ''' [self place];
 TestDrag *drag=[TestDrag new];
 NSPasteboard *p=[NSPasteboard pasteboardWithUniqueName];drag.draggingPasteboard=p;
 assert(([p writeObjects:@[[NSURL fileURLWithPath:@"/tmp/a.txt"],[NSURL fileURLWithPath:@"/tmp/b.txt"]]]));
 assert([self draggingEntered:(id)drag]==NSDragOperationCopy);
 assert([self performDragOperation:(id)drag]);assert(count(0)==2);
 erase(0,SIZE_MAX);[self pasteFiles];assert(count(0)==2);
 [self check:nil];assert(count(1)==2);
 for(int j=0;j<11;j++)add(0,true,[NSString stringWithFormat:@"/tmp/File%d.pdf",j].UTF8String);
 [self refresh];assert(!panel.canBecomeKeyWindow);
 NSScrollView *grid=self.subviews.lastObject;
 assert(grid.hasVerticalScroller && grid.frame.size.height==151);
 NSView *doc=grid.documentView;
 assert(NSMaxX(doc.subviews[4].frame)+18<=grid.frame.size.width);
 assert(doc.subviews[10].frame.origin.y==158);
 Row *card=(Row*)doc.subviews[0];assert([card.fullText isEqual:@"File10.pdf"]);
 [card hover:YES];[card hover:NO];[card presentInfo];assert(card.bubble.visible && card.bubble.ignoresMouseEvents);
 [card hideInfo];card.copyAction(card.value);assert(self.alphaValue==.75 && [self viewWithTag:445]);
 assert(files(p).count==1);
 NSString *longText=[@"Строка 1" stringByAppendingFormat:@"%C%@",10,[@"а" stringByPaddingToLength:3000 withString:@"б" startingAtIndex:0]];
 add(1,false,longText.UTF8String);tab=1;[self refresh];
 doc=self.subviews.lastObject;card=(Row*)doc.subviews[0];
 assert([card.fullText isEqual:longText]);[card presentInfo];assert(card.reader.hasVerticalScroller);
 HintText *hint=card.reader.documentView;assert([[hint ending:@"длинный текст"] isEqual:@"длинный текст..."]);assert([[hint ending:@"Пример."] isEqual:@"Пример..."]);
 [card.reader.documentView scrollPoint:NSMakePoint(0,NSHeight(card.reader.documentView.bounds))];
 assert(NSMaxY(card.reader.documentVisibleRect)==NSHeight(hint.bounds));
 [card.reader.documentView scrollPoint:NSZeroPoint];assert(NSMinY(card.reader.documentVisibleRect)==0);
 [self refresh];assert(!card.bubble);
 for(tab=0;tab<2;tab++){
 erase(tab,SIZE_MAX);
 for(int j=0;j<=11;j++){
 if(j)add(tab,tab==0,[NSString stringWithFormat:@"/tmp/%d.pdf",j].UTF8String);
 [self refresh];NSView *v=self.subviews.lastObject;
 assert([v isKindOfClass:NSScrollView.class]==(j>10));
 if(j<=10)for(NSView *child in v.subviews)assert(NSContainsRect(v.bounds,child.frame));
 }
 erase(tab,0);[self refresh];assert([self.subviews.lastObject isKindOfClass:Canvas.class]);
 }
 for(int lang=0;lang<2;lang++){
 english=lang;[self buildMenu];
 for(int step=0;step<3;step++){
 [self showGuide:step];assert(guide.visible && !guide.canBecomeKeyWindow);
 for(NSView *view in guide.contentView.subviews)assert(NSContainsRect(guide.contentView.bounds,view.frame));
 }
 [self nextGuide];assert(!guide);
tab=0;[self refresh];
 assert([[[status.menu itemAtIndex:1] title] containsString:lang?@"Русский":@"English"]);
 assert([[(NSButton*)self.subviews[2] title] isEqual:lang?@"Files":@"Файлы"]);
 }
 [p releaseGlobally];fprintf(stderr,"drop, paste, history OK");exit(0);
 change = -1;''').replace('if (!AXIsProcessTrusted()) {','if(YES){').replace('- (void)access {','- (void)access {self.alphaValue=.75;return;').replace('NSPasteboard.generalPasteboard','testBoard').replace('#import <ServiceManagement/ServiceManagement.h>','#import <ServiceManagement/ServiceManagement.h>\nstatic NSPasteboard *testBoard;').replace('drag.draggingPasteboard=p;', 'testBoard=p;drag.draggingPasteboard=p;change=-1;')
open(p,'w').write(s)
PY
cargo run
