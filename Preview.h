static NSColor *rgb(unsigned c, CGFloat a) {
  return [NSColor colorWithSRGBRed:(c >> 16) / 255.
                             green:((c >> 8) & 255) / 255.
                              blue:(c & 255) / 255.
                             alpha:a];
}
@interface Glaze : Canvas
@end
@implementation Glaze
- (void)drawRect:(NSRect)dirty {
  NSGradient *g = [[NSGradient alloc] initWithStartingColor:rgb(0x263957, .69)
                                                endingColor:rgb(0x12192b, .67)];
  [g drawFromPoint:NSZeroPoint
           toPoint:NSMakePoint(self.bounds.size.width, self.bounds.size.height)
           options:0];
  NSRect edge = NSInsetRect(self.bounds, .5, .5);
  edge.origin.y -= 26;
  edge.size.height += 26;
  [rgb(0xffffff, .26) setStroke];
  [[NSBezierPath bezierPathWithRoundedRect:edge xRadius:24.5 yRadius:24.5] stroke];
}
@end
@interface Preview : Canvas
@property(copy) NSString *kind;
@end
@implementation Preview
- (void)drawRect:(NSRect)dirty {
  NSString *k = self.kind;
  BOOL text = [k isEqual:@"Aa"] || [k isEqual:@"↗"];
  unsigned start = 0xdde8fa, end = 0x9cadcf, ink = 0x203253;
  BOOL photo = [@[ @"JPG", @"JPEG", @"PNG", @"HEIC", @"WEBP", @"GIF", @"TIFF" ] containsObject:k];
  if ([k isEqual:@"PDF"]) {
    start = 0xffffff;
    end = 0xff958d;
    ink = 0x88272b;
  }
  if ([@[ @"ZIP", @"RAR", @"7Z", @"DOC", @"DOCX" ] containsObject:k]) {
    start = 0xadf1fe;
    end = 0x5a95fc;
    ink = 0x102552;
  }
  if ([@[ @"XLS", @"XLSX", @"CSV" ] containsObject:k]) {
    start = 0xddfff1;
    end = 0x70dfae;
    ink = 0x185540;
  }
  if (photo) {
    start = 0xffdab0;
    end = 0xfb987e;
    ink = 0xffffff;
  }
  if (text) {
    start = end = [k isEqual:@"Aa"] ? 0xd7eaff : 0xdecfff;
    ink = 0x314165;
  }
  [NSGraphicsContext saveGraphicsState];
  [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:text ? 7 : 4
                                   yRadius:text ? 7 : 4] addClip];
  if (!text) {
    NSBezierPath *cut = [NSBezierPath bezierPath];
    [cut moveToPoint:NSZeroPoint];
    for (NSValue *v in @[
           [NSValue valueWithPoint:NSMakePoint(20, 0)], [NSValue valueWithPoint:NSMakePoint(30, 9)],
           [NSValue valueWithPoint:NSMakePoint(30, 36)], [NSValue valueWithPoint:NSMakePoint(0, 36)]
         ])
      [cut lineToPoint:v.pointValue];
    [cut closePath];
    [cut addClip];
  }
  NSGradient *g = [[NSGradient alloc] initWithStartingColor:rgb(start, 1) endingColor:rgb(end, 1)];
  [g drawFromPoint:NSZeroPoint
           toPoint:NSMakePoint(30, photo ? 15 : 36)
           options:NSGradientDrawsAfterEndingLocation];
  if (photo) {
    NSBezierPath *land = [NSBezierPath bezierPath];
    [land moveToPoint:NSMakePoint(0, 25)];
    [land lineToPoint:NSMakePoint(30, 8)];
    [land lineToPoint:NSMakePoint(30, 36)];
    [land lineToPoint:NSMakePoint(0, 36)];
    [land closePath];
    [land addClip];
    [[[NSGradient alloc] initWithStartingColor:rgb(0x6f6093, 1)
                                   endingColor:rgb(0x362660, 1)] drawInRect:self.bounds angle:90];
  }
  NSDictionary *attrs = @{
    NSFontAttributeName : [NSFont boldSystemFontOfSize:text           ? 15
                                                       : k.length > 4 ? 6
                                                                      : 8],
    NSForegroundColorAttributeName : rgb(ink, 1)
  };
  NSSize size = [k sizeWithAttributes:attrs];
  [k drawAtPoint:NSMakePoint(round((30 - size.width) / 2),
                             text ? round((36 - size.height) / 2) : 31 - size.height)
      withAttributes:attrs];
  [NSGraphicsContext restoreGraphicsState];
}
@end
