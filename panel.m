#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <ServiceManagement/ServiceManagement.h>
extern void add(size_t, bool, const char *);
extern size_t count(size_t);
extern const char *read_item(size_t, size_t, bool *);
extern void erase(size_t, size_t);
static BOOL english;
static NSString *L(NSString *ru, NSString *en) { return english ? en : ru; }
@interface Canvas : NSView
@end
@implementation Canvas
- (BOOL)isFlipped {
  return YES;
}
@end
#import "Preview.h"
@interface HoverButton : NSButton
@property NSTrackingArea *area;
@property BOOL selectedTab;
@end
@implementation HoverButton
- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  if (_area)
    [self removeTrackingArea:_area];
  _area = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                       options:NSTrackingActiveAlways | NSTrackingInVisibleRect |
                                               NSTrackingMouseEnteredAndExited
                                         owner:self
                                      userInfo:nil];
  [self addTrackingArea:_area];
}
- (void)highlightHover:(BOOL)inside {
  if (_selectedTab || !self.enabled)
    return;
  [NSAnimationContext
      runAnimationGroup:^(NSAnimationContext *ctx) {
        ctx.duration = .14;
        ctx.allowsImplicitAnimation = YES;
        self.layer.backgroundColor = rgb(0xffffff, inside ? .19 : 0).CGColor;
      }
      completionHandler:nil];
}
- (void)mouseEntered:(NSEvent *)e {
  [self highlightHover:YES];
}
- (void)mouseExited:(NSEvent *)e {
  [self highlightHover:NO];
}
@end
@interface HintText : Canvas
@property NSArray<NSString *> *lines;
@property NSDictionary *attrs;
@property CGFloat step;
@end
@implementation HintText
- (NSString *)ending:(NSString *)line {
  NSString *tail = [line
      stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" .…\t"]];
  while (tail.length && [[tail stringByAppendingString:@"..."] sizeWithAttributes:_attrs].width >
                            self.bounds.size.width) {
    NSRange space = [tail rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet
                                          options:NSBackwardsSearch];
    NSUInteger cut = space.location == NSNotFound
                         ? [tail rangeOfComposedCharacterSequenceAtIndex:tail.length - 1].location
                         : space.location;
    tail = [tail substringToIndex:cut];
  }
  return [tail stringByAppendingString:@"..."];
}
- (void)drawRect:(NSRect)dirty {
  NSRect r = self.visibleRect;
  NSInteger last = MIN((NSInteger)_lines.count, (NSInteger)floor((NSMaxY(r) + .01) / _step)) - 1;
  BOOL more = last + 1 < _lines.count;
  if (more)
    while (last > 0 && !_lines[last].length)
      last--;
  for (NSInteger i = MAX(0, floor(NSMinY(r) / _step)); i <= last; i++) {
    NSString *line = (more && i == last) ? [self ending:_lines[i]] : _lines[i];
    [line drawAtPoint:NSMakePoint(0, i * _step) withAttributes:_attrs];
  }
}
@end
@interface Row : Canvas <NSDraggingSource>
@property id<NSPasteboardWriting> value;
@property(copy) NSString *fullText;
@property NSTrackingArea *hoverArea;
@property NSPanel *bubble;
@property NSScrollView *reader;

@property(copy) void (^copyAction)(id);
@end
@implementation Row
- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  if (_hoverArea)
    [self removeTrackingArea:_hoverArea];
  _hoverArea =
      [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                   options:NSTrackingActiveAlways | NSTrackingInVisibleRect |
                                           NSTrackingMouseEnteredAndExited
                                     owner:self
                                  userInfo:nil];
  [self addTrackingArea:_hoverArea];
}
- (void)hideInfo {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(showInfo) object:nil];
  if (_reader)
    [NSNotificationCenter.defaultCenter removeObserver:self
                                                  name:NSViewBoundsDidChangeNotification
                                                object:_reader.contentView];

  [_bubble orderOut:nil];
  _bubble = nil;
  _reader = nil;
}
- (void)viewWillMoveToWindow:(NSWindow *)window {
  [self hideInfo];
  [super viewWillMoveToWindow:window];
}
- (void)hover:(BOOL)inside {
  BOOL reduce = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
  [NSAnimationContext
      runAnimationGroup:^(NSAnimationContext *ctx) {
        ctx.duration = inside ? .16 : .20;
        ctx.allowsImplicitAnimation = YES;
        self.layer.backgroundColor = rgb(0xffffff, inside ? .23 : .11).CGColor;
        self.layer.borderColor = rgb(0xffffff, inside ? .52 : .14).CGColor;
        for (NSView *v in self.subviews) {
          if ([v isKindOfClass:Preview.class] && !reduce)
            v.animator.frame = inside ? NSMakeRect(26, 6, 30, 36) : NSMakeRect(26, 9, 30, 36);
          if ([v isKindOfClass:NSButton.class])
            v.animator.alphaValue = inside ? 1 : .48;
        }
      }
      completionHandler:nil];
}
- (void)mouseExited:(NSEvent *)e {
  [self hover:NO];
  [self hideInfo];
}
- (void)mouseEntered:(NSEvent *)e {
  [self hideInfo];
  [self hover:YES];
  [self performSelector:@selector(showInfo) withObject:nil afterDelay:.32];
}
- (void)showInfo {
  if (!self.window || NSEvent.pressedMouseButtons ||
      !NSPointInRect([self convertPoint:self.window.mouseLocationOutsideOfEventStream fromView:nil],
                     self.visibleRect))
    return;
  [self presentInfo];
}
- (void)presentInfo {
  NSRect anchor = self.window.frame;
  NSFont *font = [NSFont systemFontOfSize:13];
  NSDictionary *attrs =
      @{NSFontAttributeName : font, NSForegroundColorAttributeName : NSColor.whiteColor};
  CGFloat w = MIN(400, MAX(110, ceil([_fullText sizeWithAttributes:attrs].width) + 6));
  NSTextStorage *storage = [[NSTextStorage alloc] initWithString:_fullText attributes:attrs];
  NSLayoutManager *layout = [NSLayoutManager new];
  NSTextContainer *box = [[NSTextContainer alloc] initWithSize:NSMakeSize(w, CGFLOAT_MAX)];
  box.lineFragmentPadding = 0;
  [layout addTextContainer:box];
  [storage addLayoutManager:layout];
  [layout ensureLayoutForTextContainer:box];
  NSMutableArray *lines = [NSMutableArray array];
  for (NSUInteger i = 0; i < layout.numberOfGlyphs;) {
    NSRange range;
    [layout lineFragmentRectForGlyphAtIndex:i effectiveRange:&range];
    NSString *line = [_fullText substringWithRange:[layout characterRangeForGlyphRange:range
                                                                      actualGlyphRange:NULL]];
    [lines addObject:[line stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet]];
    i = NSMaxRange(range);
  }
  CGFloat step = ceil([layout defaultLineHeightForFont:font]);
  CGFloat h = step * lines.count, visible = MIN(h, step * 14);
  NSRect frame =
      NSMakeRect(NSMidX(anchor) - w / 2 - 14, NSMinY(anchor) - visible - 28, w + 28, visible + 20);
  _bubble = [[NSPanel alloc]
      initWithContentRect:frame
                styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                  backing:NSBackingStoreBuffered
                    defer:NO];
  _bubble.opaque = NO;
  _bubble.backgroundColor = NSColor.clearColor;
  _bubble.ignoresMouseEvents = YES;
  _bubble.level = self.window.level + 1;
  _bubble.hidesOnDeactivate = NO;
  _bubble.collectionBehavior = self.window.collectionBehavior;
  NSView *base = _bubble.contentView;
  base.wantsLayer = YES;
  base.layer.cornerRadius = 13;
  base.layer.backgroundColor = rgb(0x17243b, .97).CGColor;
  base.layer.borderWidth = 1;
  base.layer.borderColor = rgb(0xffffff, .25).CGColor;
  _reader = [[NSScrollView alloc] initWithFrame:NSMakeRect(14, 10, w, visible)];
  _reader.drawsBackground = NO;
  _reader.scrollerStyle = NSScrollerStyleOverlay;
  _reader.hasVerticalScroller = h > visible;
  HintText *doc = [[HintText alloc] initWithFrame:NSMakeRect(0, 0, w, h)];
  doc.lines = lines;
  doc.attrs = attrs;
  doc.step = step;
  _reader.documentView = doc;
  [base addSubview:_reader];
  if (h > visible) {
    _reader.contentView.postsBoundsChangedNotifications = YES;
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(updateEllipsis:)
                                               name:NSViewBoundsDidChangeNotification
                                             object:_reader.contentView];
    [self updateEllipsis:nil];
  }
  [_bubble orderFrontRegardless];
}
- (void)updateEllipsis:(NSNotification *)note {
  [_reader.documentView setNeedsDisplay:YES];
}
- (void)scrollWheel:(NSEvent *)e {
  if (_reader.hasVerticalScroller && !(e.modifierFlags & NSEventModifierFlagOption)) {
    [_reader scrollWheel:e];
    return;
  }
  [self hideInfo];
  [super scrollWheel:e];
}
- (NSView *)hitTest:(NSPoint)p {
  NSView *v = [super hitTest:p];
  return !v || [v isKindOfClass:NSButton.class] ? v : self;
}
- (BOOL)acceptsFirstMouse:(NSEvent *)e {
  return YES;
}
- (void)mouseDown:(NSEvent *)e {
  [self hideInfo];
  for (;;) {
    NSEvent *n =
        [self.window nextEventMatchingMask:NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp];
    if (n.type == NSEventTypeLeftMouseUp) {
      self.copyAction(self.value);
      return;
    }
    if (hypot(n.locationInWindow.x - e.locationInWindow.x,
              n.locationInWindow.y - e.locationInWindow.y) < 4)
      continue;
    NSDraggingItem *i = [[NSDraggingItem alloc] initWithPasteboardWriter:self.value];
    NSBitmapImageRep *b = [self bitmapImageRepForCachingDisplayInRect:self.bounds];
    [self cacheDisplayInRect:self.bounds toBitmapImageRep:b];
    NSImage *img = [[NSImage alloc] initWithSize:self.bounds.size];
    [img addRepresentation:b];
    [i setDraggingFrame:self.bounds contents:img];
    [self beginDraggingSessionWithItems:@[ i ] event:n source:self];
    return;
  }
}
- (NSDragOperation)draggingSession:(NSDraggingSession *)s
    sourceOperationMaskForDraggingContext:(NSDraggingContext)c {
  return NSDragOperationCopy;
}
@end
static NSTextField *label(NSView *v, NSString *s, NSRect r, int size) {
  NSTextField *l = [NSTextField labelWithString:s];
  l.frame = r;
  l.font = [NSFont systemFontOfSize:size weight:NSFontWeightMedium];
  l.lineBreakMode = NSLineBreakByTruncatingTail;
  l.maximumNumberOfLines = 1;
  [v addSubview:l];
  return l;
}
static NSArray *files(NSPasteboard *p) {
  NSArray *urls = [p readObjectsForClasses:@[ NSURL.class ]
                                   options:@{
                                     NSPasteboardURLReadingFileURLsOnlyKey : @YES
                                   }];
  if (urls.count)
    return urls;
  NSMutableArray *result = [NSMutableArray array];
  if ([p.types containsObject:@"NSFilenamesPboardType"]) {
    for (NSString *path in [p propertyListForType:@"NSFilenamesPboardType"])
      if ([path isKindOfClass:NSString.class] && path.isAbsolutePath)
        [result addObject:[NSURL fileURLWithPath:path]];
  }
  return result;
}
@interface KeyPanel : NSPanel
@end
@implementation KeyPanel
- (BOOL)canBecomeKeyWindow {
  return NO;
}
@end
@interface Shelf : Canvas <NSApplicationDelegate> {
  NSPanel *panel;
  NSStatusItem *status;
  NSTrackingArea *tracking;
  BOOL expanded, holding;
  NSPanel *guide;
  NSInteger guideStep;
  NSInteger change;
  NSUInteger tab;
  CGFloat top;
}
@end
@implementation Shelf
- (void)applicationDidFinishLaunching:(NSNotification *)n {
  panel = [[KeyPanel alloc]
      initWithContentRect:NSMakeRect(0, 0, 180, 34)
                styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                  backing:NSBackingStoreBuffered
                    defer:NO];
  panel.hasShadow = NO;
  panel.opaque = NO;
  panel.backgroundColor = NSColor.clearColor;
  panel.hidesOnDeactivate = NO;
  panel.level = NSMainMenuWindowLevel + 2;
  panel.collectionBehavior =
      NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary;
  panel.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
  panel.contentView = self;
  self.wantsLayer = YES;
  self.layer.masksToBounds = YES;
  self.layer.cornerRadius = 25;
  self.layer.maskedCorners = 12;
  [self registerForDraggedTypes:@[ NSPasteboardTypeFileURL, @"NSFilenamesPboardType" ]];
  [NSEvent
      addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDragged
                                    handler:^(NSEvent *e) {
                                      if (!self->expanded &&
                                          NSPointInRect(NSEvent.mouseLocation,
                                                        NSInsetRect(self->panel.frame, -65, -46)))
                                        [self show];
                                    }];
  status = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
  status.button.image = [NSImage imageWithSystemSymbolName:@"tray"
                                  accessibilityDescription:@"notchk1la"];
  NSString *language = [NSUserDefaults.standardUserDefaults stringForKey:@"UILanguage"]
                           ?: NSLocale.preferredLanguages.firstObject;
  english = ![language hasPrefix:@"ru"];
  [self buildMenu];
  change = -1;
  [self check:nil];
  NSTimer *timer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                    target:self
                                                  selector:@selector(check:)
                                                  userInfo:nil
                                                   repeats:YES];
  timer.tolerance = .1;
  [self place];
  [panel orderFrontRegardless];
  [self show];
}
- (void)changeLanguage:(NSMenuItem *)item {
  english = !english;
  [NSUserDefaults.standardUserDefaults setObject:english ? @"en" : @"ru" forKey:@"UILanguage"];
  [self buildMenu];
  if (guide)
    [self showGuide:guideStep];
  [self refresh];
}
- (void)buildMenu {
  NSMenu *m = [NSMenu new];
  status.menu = m;
  if (@available(macOS 26.0, *)) {
    NSMenuItem *style = [m addItemWithTitle:L(@"Более прозрачное стекло", @"More transparent glass")
                                     action:@selector(toggleGlass:)
                              keyEquivalent:@""];
    style.target = self;
    style.state = [NSUserDefaults.standardUserDefaults boolForKey:@"clearGlass"];
  }
  for (NSArray *pair in @[
         @[ L(@"Открыть notchk1la", @"Open notchk1la"), @"show" ],
         @[ L(@"Настроить вставку по клику…", @"Set up click to paste…"), @"access" ],
         @[ L(@"Запускать при входе", @"Launch at login"), @"login:" ],
         @[ L(@"Очистить историю", @"Clear history"), @"clearHistory" ],
         @[ L(@"Выйти", @"Quit"), @"quit" ]
       ]) {
    NSMenuItem *i = [m addItemWithTitle:pair[0]
                                 action:NSSelectorFromString(pair[1])
                          keyEquivalent:@""];
    i.target = self;
    if (i.action == @selector(login:))
      i.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
  }
  NSMenuItem *lang = [m insertItemWithTitle:L(@"Language · English", @"Язык · Русский")
                                     action:@selector(changeLanguage:)
                              keyEquivalent:@""
                                    atIndex:1];
  lang.target = self;
}
- (void)toggleGlass:(NSMenuItem *)item {
  item.state = !item.state;
  [NSUserDefaults.standardUserDefaults setBool:item.state forKey:@"clearGlass"];
  [self show];
  [self refresh];
}
- (void)login:(NSMenuItem *)i {
  NSError *err = nil;
  SMAppService *s = SMAppService.mainAppService;
  if (i.state)
    [s unregisterAndReturnError:&err];
  else
    [s registerAndReturnError:&err];
  i.state = s.status == SMAppServiceStatusEnabled;
  if (err)
    [[NSAlert alertWithError:err] runModal];
  if (s.status == SMAppServiceStatusRequiresApproval)
    [SMAppService openSystemSettingsLoginItems];
}
- (void)quit {
  [NSApp terminate:nil];
}
- (void)clearHistory {
  erase(1, SIZE_MAX);
  [self refresh];
}
- (void)applicationDidChangeScreenParameters:(NSNotification *)n {
  if (panel)
    [self place];
}
- (void)place {
  NSScreen *screen = NSScreen.screens.firstObject;
  for (NSScreen *s in NSScreen.screens)
    if (s.safeAreaInsets.top > 0)
      screen = s;
  top = MAX(24, screen.safeAreaInsets.top);
  CGFloat w = expanded ? 462 : 180, h = expanded ? top + 216 : top + 4;
  [panel setFrame:NSMakeRect(NSMidX(screen.frame) - w / 2, NSMaxY(screen.frame) - h, w, h)
          display:YES];
  self.layer.backgroundColor =
      (expanded ? NSColor.clearColor : [NSColor colorWithWhite:0 alpha:.02]).CGColor;
  [self refresh];
}
- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  if (tracking)
    [self removeTrackingArea:tracking];
  tracking = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                          options:NSTrackingMouseEnteredAndExited |
                                                  NSTrackingActiveAlways | NSTrackingInVisibleRect
                                            owner:self
                                         userInfo:nil];
  [self addTrackingArea:tracking];
}
- (void)show {
  if (!expanded) {
    expanded = YES;
    [self place];
    panel.alphaValue = .3;
    [NSAnimationContext
        runAnimationGroup:^(NSAnimationContext *c) {
          c.duration = .14;
          panel.animator.alphaValue = 1;
        }
        completionHandler:nil];
  }
  [self performSelector:@selector(closeIfOutside) withObject:nil afterDelay:2];
}
- (void)closeIfOutside {
  if (expanded && !holding && !NSPointInRect(NSEvent.mouseLocation, panel.frame)) {
    [panel resignKeyWindow];
    expanded = NO;
    [self place];
  }
}
- (void)mouseEntered:(NSEvent *)e {
  if (!expanded)
    [self show];
}
- (void)mouseExited:(NSEvent *)e {
  [self performSelector:@selector(closeIfOutside) withObject:nil afterDelay:.4];
}
- (void)mouseDown:(NSEvent *)e {
  [self show];
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)d {
  if ([d.draggingSource isKindOfClass:Row.class] && tab == 0)
    return NSDragOperationNone;
  holding = YES;
  [self show];
  self.layer.borderWidth = 2;
  self.layer.borderColor = NSColor.systemCyanColor.CGColor;
  return [self draggingUpdated:d];
}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)d {
  NSDragOperation mask = d.draggingSourceOperationMask;
  return mask & NSDragOperationCopy ? NSDragOperationCopy : mask & NSDragOperationGeneric;
}
- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)d {
  return YES;
}
- (void)draggingExited:(id<NSDraggingInfo>)d {
  holding = NO;
  self.layer.borderWidth = 0;
  [self mouseExited:nil];
}
- (void)draggingEnded:(id<NSDraggingInfo>)d {
  [self draggingExited:d];
}
- (BOOL)importFiles:(NSPasteboard *)p {
  NSArray *a = files(p);
  if (!a.count)
    return NO;
  for (NSURL *u in a)
    add(0, true, u.path.UTF8String);
  tab = 0;
  [self refresh];
  return YES;
}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)d {
  [self draggingExited:d];
  return [self importFiles:d.draggingPasteboard];
}
- (void)pasteFiles {
  if (![self importFiles:NSPasteboard.generalPasteboard]) {
    NSBeep();
    [self performSelector:@selector(refresh) withObject:nil afterDelay:1.3];
  }
}
- (void)check:(NSTimer *)timer {
  if (guide && guideStep != 2 && AXIsProcessTrusted()) {
    [self showGuide:2];
    [self refresh];
  }
  NSPasteboard *p = NSPasteboard.generalPasteboard;
  if (p.changeCount == change)
    return;
  change = p.changeCount;
  for (NSString *t in p.types)
    if ([t containsString:@"ConcealedType"] || [t containsString:@"TransientType"] ||
        [t containsString:@"1password"])
      return;
  NSArray *a = files(p);
  if (a.count) {
    for (NSURL *u in a)
      add(1, true, u.path.UTF8String);
  } else if ([p.types containsObject:NSPasteboardTypeString]) {
    NSString *s = [p stringForType:NSPasteboardTypeString];
    if (s.length <= 65536)
      add(1, false, s.UTF8String);
  }
  if (tab)
    [self refresh];
}
- (NSButton *)button:(NSString *)title in:(NSView *)v rect:(NSRect)r action:(SEL)action {
  NSButton *b = [[HoverButton alloc] initWithFrame:r];
  b.title = title;
  b.target = self;
  b.action = action;
  b.wantsLayer = YES;
  b.layer.cornerRadius = MIN(12, r.size.height / 2);
  b.bordered = NO;
  b.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
  [v addSubview:b];
  return b;
}
- (void)selectTab:(NSButton *)b {
  tab = b.tag;
  [self refresh];
}
- (void)remove:(NSButton *)b {
  erase(tab, b.tag);
  [self refresh];
}
- (void)access {
  [self openPrivacy];
  [self showGuide:AXIsProcessTrusted() ? 2 : 0];
}
- (void)openPrivacy {
  [NSWorkspace.sharedWorkspace
      openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?"
                                   @"Privacy_Accessibility"]];
}
- (void)closeGuide {
  [guide orderOut:nil];
  guide = nil;
}
- (void)nextGuide {
  if (guideStep == 2) {
    [self closeGuide];
    return;
  }
  if (AXIsProcessTrusted()) {
    [self showGuide:2];
    return;
  }
  if (!guideStep) {
    [self showGuide:1];
    return;
  }
  [self openPrivacy];
}
- (void)guideHelp {
  if (guideStep == 0) {
    [NSWorkspace.sharedWorkspace
        activateFileViewerSelectingURLs:@[ NSBundle.mainBundle.bundleURL ]];
    [self showGuide:1];
  } else
    [self showGuide:0];
}
- (void)showGuide:(NSInteger)step {
  guideStep = step;
  if (!guide) {
    NSScreen *screen = panel.screen ?: NSScreen.mainScreen;
    NSRect area = screen.visibleFrame;
    guide = [[KeyPanel alloc]
        initWithContentRect:NSMakeRect(NSMaxX(area) - 372, NSMaxY(area) - 336, 352, 310)
                  styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                    backing:NSBackingStoreBuffered
                      defer:NO];
    guide.level = NSFloatingWindowLevel;
    guide.collectionBehavior =
        NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary;
    guide.hidesOnDeactivate = NO;
    guide.movableByWindowBackground = YES;
    guide.opaque = NO;
    guide.backgroundColor = NSColor.clearColor;
    guide.hasShadow = YES;
    guide.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
  }
  Canvas *v = [[Canvas alloc] initWithFrame:NSMakeRect(0, 0, 352, 310)];
  guide.contentView = v;
  v.wantsLayer = YES;
  v.layer.cornerRadius = 22;
  v.layer.backgroundColor = rgb(0x162139, .98).CGColor;
  v.layer.borderColor = rgb(0xffffff, .2).CGColor;
  v.layer.borderWidth = 1;
  BOOL done = step == 2;
  NSColor *accent = rgb(done ? 0x83efc0 : 0x99dbff, 1);
  label(v, L(@"ВСТАВКА ПО КЛИКУ", @"CLICK TO PASTE"), NSMakeRect(20, 19, 230, 18), 11).textColor =
      accent;
  [self button:@"×" in:v rect:NSMakeRect(309, 10, 32, 31) action:@selector(closeGuide)];
  for (int i = 0; i < 3; i++) {
    NSView *bar = [[NSView alloc] initWithFrame:NSMakeRect(20 + i * 106, 46, 100, 3)];
    bar.wantsLayer = YES;
    bar.layer.cornerRadius = 1.5;
    bar.layer.backgroundColor = (i <= step ? accent : rgb(0xffffff, .15)).CGColor;
    [v addSubview:bar];
  }
  NSArray *titles = @[
    L(@"Найди notchk1la", @"Find notchk1la"), L(@"Включи доступ", @"Enable access"),
    L(@"Вставка настроена", @"Ready to paste")
  ];
  NSArray *tips = @[
    L(@"В разделе «Универсальный доступ» найди приложение. Если его нет, открой Finder кнопкой "
      @"ниже и перетащи приложение в список.",
      @"Find the app in Accessibility. If it’s missing, use the button below to reveal it in "
      @"Finder and drag it into the list."),
    L(@"Включи переключатель рядом с notchk1la. Если macOS попросит подтверждение, используй Touch "
      @"ID или пароль Mac. Здесь появится подтверждение.",
      @"Turn on the switch next to notchk1la. Confirm with Touch ID or your Mac password if "
      @"prompted. This window will update automatically."),
    L(@"Поставь курсор в поле ввода. Открой «Буфер» у чёлки и нажми на карточку. Если поле не "
      @"поддерживает вставку, нажми ⌘V.",
      @"Focus a text field, open Clips at the notch and click a card. If the field doesn’t support "
      @"automatic paste, press ⌘V.")
  ];
  label(v, titles[step], NSMakeRect(20, 63, 312, 28), 20).textColor = NSColor.whiteColor;
  NSTextField *body = [NSTextField wrappingLabelWithString:tips[step]];
  body.font = [NSFont systemFontOfSize:13];
  body.textColor = rgb(0xdce7fb, 1);
  body.frame = NSMakeRect(20, 99, 312, 78);
  [v addSubview:body];
  Canvas *sample = [[Canvas alloc] initWithFrame:NSMakeRect(20, 180, 312, 52)];
  sample.wantsLayer = YES;
  sample.layer.backgroundColor = rgb(0xffffff, .09).CGColor;
  sample.layer.cornerRadius = 13;
  [v addSubview:sample];
  NSImageView *icon = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
  icon.frame = NSMakeRect(8, 5, 42, 42);
  [sample addSubview:icon];
  label(sample, @"notchk1la", NSMakeRect(57, 16, 148, 22), 15);
  if (done)
    label(sample, L(@"✓ Доступ есть", @"✓ Enabled"), NSMakeRect(201, 17, 109, 20), 13).textColor =
        accent;
  else {
    NSSwitch *toggle = [[NSSwitch alloc] initWithFrame:NSMakeRect(256, 10, 45, 32)];
    toggle.enabled = NO;
    toggle.state = step == 1;
    [sample addSubview:toggle];
    label(sample, step ? L(@"Включить →", @"Turn on →") : L(@"Найти →", @"Find →"),
          NSMakeRect(169, 17, 86, 20), 12)
        .textColor = accent;
  }
  if (!done)
    [self button:step ? L(@"← Назад", @"← Back") : L(@"Показать в Finder", @"Show in Finder")
              in:v
            rect:NSMakeRect(15, 252, 144, 36)
          action:@selector(guideHelp)];
  NSButton *next = [self button:done   ? L(@"Готово", @"Done")
                                : step ? L(@"К настройкам ↗", @"Open Settings ↗")
                                       : L(@"Нашёл →", @"Found it →")
                             in:v
                           rect:NSMakeRect(done ? 20 : 164, 252, done ? 312 : 168, 36)
                         action:@selector(nextGuide)];
  next.layer.backgroundColor = accent.CGColor;
  next.contentTintColor = rgb(0x13233a, 1);
  ((HoverButton *)next).selectedTab = YES;
  [guide orderFrontRegardless];
}
static id attribute(AXUIElementRef element, NSString *name) {
  CFTypeRef value = NULL;
  AXUIElementCopyAttributeValue(element, (__bridge CFStringRef)name, &value);
  return CFBridgingRelease(value);
}
static BOOL editable(AXUIElementRef field) {
  NSString *role = attribute(field, @"AXRole");
  if ([attribute(field, @"AXSubrole") isEqual:@"AXSecureTextField"] ||
      [attribute(field, @"AXEnabled") isEqual:@NO])
    return NO;
  if ([attribute(field, @"AXEditable") boolValue])
    return YES;
  if (![@[ @"AXTextField", @"AXTextArea", @"AXComboBox", @"AXSearchField" ] containsObject:role])
    return NO;
  Boolean writable = false;
  return AXUIElementIsAttributeSettable(field, kAXValueAttribute, &writable) != kAXErrorSuccess ||
         writable;
}
- (void)deliver:(id)value {
  NSPasteboard *p = NSPasteboard.generalPasteboard;
  [p clearContents];
  if (![p writeObjects:@[ value ]]) {
    NSBeep();
    return;
  }
  change = p.changeCount;
  NSTextField *hint = [self viewWithTag:444];
  [[self viewWithTag:445] removeFromSuperview];
  hint.stringValue = L(@"Скопировано", @"Copied");
  if (!AXIsProcessTrusted()) {
    hint.stringValue = @"";
    NSButton *link = [self button:L(@"Универсальный доступ ↗", @"Accessibility ↗")
                               in:self
                             rect:NSMakeRect(194, top + 7, 215, 29)
                           action:@selector(access)];
    link.tag = 445;
    link.toolTip =
        L(@"Скопировано. Для вставки включите notchk1la в настройках универсального доступа.",
          @"Copied. Enable notchk1la in Accessibility settings to paste.");
    [self access];
    return;
  }
  pid_t pid = NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
  if (pid <= 0 || pid == getpid())
    return;
  AXUIElementRef app = AXUIElementCreateApplication(pid);
  AXUIElementSetMessagingTimeout(app, .3);
  id target = attribute(app, @"AXFocusedUIElement");
  if (target && editable((__bridge AXUIElementRef)target) && change == p.changeCount &&
      pid == NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier &&
      [target isEqual:attribute(app, @"AXFocusedUIElement")]) {
    for (int down = 1; down >= 0; down--) {
      CGEventRef key = CGEventCreateKeyboardEvent(NULL, 9, down);
      CGEventSetFlags(key, kCGEventFlagMaskCommand);
      CGEventPostToPid(pid, key);
      CFRelease(key);
    }
    hint.stringValue = L(@"Отправлено ⌘V", @"Sent ⌘V");
  }
  CFRelease(app);
}
- (void)refresh {
  self.subviews = @[];
  if (!expanded)
    return;
  BOOL clear = NO;
  if (@available(macOS 26.0, *)) {
    clear = [NSUserDefaults.standardUserDefaults boolForKey:@"clearGlass"];
    NSRect frame = self.bounds;
    frame.origin.y -= 26;
    frame.size.height += 26;
    NSGlassEffectView *surface = [[NSGlassEffectView alloc] initWithFrame:frame];
    surface.cornerRadius = 25;
    surface.style = clear ? NSGlassEffectViewStyleClear : NSGlassEffectViewStyleRegular;
    [self addSubview:surface];
  } else {
    NSVisualEffectView *glass = [[NSVisualEffectView alloc] initWithFrame:self.bounds];
    glass.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    glass.material = NSVisualEffectMaterialPopover;
    glass.state = NSVisualEffectStateActive;
    [self addSubview:glass];
  }
  Glaze *tint = [[Glaze alloc] initWithFrame:self.bounds];
  tint.alphaValue = clear ? .73 : .32;
  [self addSubview:tint];
  for (int k = 0; k < 2; k++) {
    NSButton *b = [self button:k ? L(@"Буфер", @"Clips") : L(@"Файлы", @"Files")
                            in:self
                          rect:NSMakeRect(14 + 86 * k, top + 7, 82, 29)
                        action:@selector(selectTab:)];
    ((HoverButton *)b).selectedTab = tab == k;
    b.tag = k;
    b.wantsLayer = YES;
    b.layer.cornerRadius = 14.5;
    b.layer.backgroundColor = (tab == k ? NSColor.whiteColor : NSColor.clearColor).CGColor;
    b.contentTintColor = tab == k ? NSColor.blackColor : NSColor.whiteColor;
  }
  NSUInteger n = count(tab);
  NSTextField *hint =
      label(self, [NSString stringWithFormat:@"%lu%@", (unsigned long)n, n > 10 ? @"  ↓" : @""],
            NSMakeRect(186, top + 14, 222, 19), 12);
  hint.alignment = NSTextAlignmentRight;
  hint.tag = 444;
  NSButton *clearButton = [self button:@""
                                    in:self
                                  rect:NSMakeRect(412, top + 6, 36, 32)
                                action:@selector(remove:)];
  clearButton.tag = -1;
  clearButton.enabled = n > 0;
  clearButton.toolTip = L(@"Очистить вкладку", @"Clear tab");
  clearButton.image = [NSImage imageWithSystemSymbolName:@"trash"
                                accessibilityDescription:clearButton.toolTip];
  clearButton.imagePosition = NSImageOnly;
  clearButton.symbolConfiguration =
      [NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightMedium];
  NSRect viewport = NSMakeRect(14, top + 49, 434, 151);
  Canvas *doc = [[Canvas alloc] initWithFrame:viewport];
  if (n <= 10) {
    [self addSubview:doc];
  } else {
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:viewport];
    scroll.drawsBackground = NO;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.hasVerticalScroller = YES;
    scroll.horizontalScrollElasticity = NSScrollElasticityNone;
    doc.frame = NSMakeRect(0, 0, 434, ((n + 4) / 5) * 79 - 7);
    scroll.documentView = doc;
    [self addSubview:scroll];
  }
  if (!n) {
    doc.wantsLayer = YES;
    doc.layer.cornerRadius = 13;
    doc.layer.backgroundColor = [NSColor colorWithWhite:1 alpha:.09].CGColor;
    label(doc,
          tab ? L(@"Скопируйте текст или файл", @"Copy text or a file")
              : L(@"＋   Перетащите файлы сюда", @"＋   Drop files here"),
          NSMakeRect(0, 65, 434, 22), 14)
        .alignment = NSTextAlignmentCenter;
  }
  __weak Shelf *weakSelf = self;
  for (NSUInteger i = 0; i < n; i++) {
    bool file;
    NSString *s = @(read_item(tab, i, &file));
    Row *row =
        [[Row alloc] initWithFrame:NSMakeRect((i % 5) * (n > 10 ? 83 : 88), (i / 5) * 79, 81, 72)];
    [doc addSubview:row];
    row.wantsLayer = YES;
    row.layer.cornerRadius = 13;
    row.layer.backgroundColor = [NSColor colorWithWhite:1 alpha:.11].CGColor;
    row.layer.borderWidth = .5;
    row.layer.borderColor = [NSColor colorWithWhite:1 alpha:.14].CGColor;
    row.value = file ? (id)[NSURL fileURLWithPath:s isDirectory:NO] : s;
    row.copyAction = ^(id value) {
      [weakSelf deliver:value];
    };
    NSString *name =
        file ? s.lastPathComponent
             : [[s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
                   stringByReplacingOccurrencesOfString:@"\n"
                                             withString:@" "];
    row.fullText = file ? s.lastPathComponent : s;
    Preview *preview = [[Preview alloc] initWithFrame:NSMakeRect(26, 9, 30, 36)];
    NSString *ext = s.pathExtension.uppercaseString;
    preview.bounds = NSMakeRect(0, 0, 30, 36);
    preview.kind = file ? (ext.length && ext.length <= 5 ? ext : @"FILE")
                        : ([s.lowercaseString hasPrefix:@"http"] ? @"↗" : @"Aa");
    [row addSubview:preview];
    NSTextField *title = label(row, name, NSMakeRect(4, 50, 73, 17), 11);
    title.font = [NSFont systemFontOfSize:11];
    title.textColor = NSColor.whiteColor;
    title.alignment = NSTextAlignmentCenter;
    if (file)
      title.lineBreakMode = NSLineBreakByTruncatingMiddle;
    NSButton *x = [self button:@"×"
                            in:row
                          rect:NSMakeRect(62, 0, 19, 19)
                        action:@selector(remove:)];
    x.tag = i;
    x.alphaValue = .58;
  }
}
@end
void run_panel(void) {
  @autoreleasepool {
    NSApplication *app = NSApplication.sharedApplication;
    Shelf *s = [Shelf new];
    app.delegate = s;
    [app run];
    (void)s;
  }
}
