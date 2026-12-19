#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <MediaPlayer/MediaPlayer.h>
#import <Accelerate/Accelerate.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <AudioToolbox/AudioToolbox.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ============================================================================
// Music18 v2.3.3 — iOS 18 Apple Music Dark Mode + 60 FPS Fluid Morph + Full UI
// - Instant-response, graceful 0.36s/0.35s 60 FPS GPU-rasterized Mini <-> Now Playing
// - Global artwork & vImage blur pre-warm cache (0ms pop-in when opening player)
// - Complete Dark Mode UI: UIToolbar, UISegmentedControl, tableFooterView,
//   Search scope/no-results, Thêm sub-screens, grouped cells & modern chevrons.
// ============================================================================

static const NSInteger kGlassOverlayTag     = 260601;
static const NSInteger kGlassMiniTag        = 260602;
static const NSInteger kGlassSongRowTag     = 260603;
static const NSInteger kGlassPlayShuffleTag = 260604;
static const NSInteger kGlassHeaderBgTag    = 260605;
static const NSInteger kGlassSelBgTag       = 260606;
static const NSInteger kGlassSimpleRowTag   = 260607;
static const NSInteger kGlassOverscrollTag  = 260608;
static const NSInteger kGlassEdgeMaskTopTag = 260609;
static const NSInteger kGlassEdgeMaskBotTag = 260610;
static const NSInteger kGlassSearchTopMask  = 260612;
static const NSInteger kGlassAlbumTrackTag  = 260613;
static const NSInteger kGlassAlbumHdrInfo   = 260614;
static const NSInteger kGlassAlbumHdrBgTag  = 260615;
static const NSInteger kGlassCustomizeBgTag = 260616;
static const NSInteger kGlassScrollbarTag   = 260617;
static const NSInteger kGlassChevronTag     = 260618;
static const NSInteger kGlassBtnStripTag    = 260619;
static const NSInteger kGlassPlaylistHdrTag = 260620;
static const NSInteger kGlassAZOverlayTag   = 260621;

@class GlassMarqueeLabel;

// Shared Now Playing artwork & blur cache (pre-warmed by Mini Player for 0ms expand!)
static void *gCachedNPItemPtr = NULL;
static UIImage *gCachedNPArtwork = nil;
static UIImage *gCachedNPBlur = nil;

static void GMFluidAnimate(NSTimeInterval duration,
                           void (^animations)(void),
                           void (^completion)(BOOL finished)) {
    [CATransaction begin];
    [CATransaction setAnimationTimingFunction:
        [CAMediaTimingFunction functionWithControlPoints:0.25f :0.90f :0.35f :1.0f]];
    [UIView animateWithDuration:duration
                          delay:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:animations
                     completion:completion];
    [CATransaction commit];
}

static UIImage *GMModernChevronImage(void) {
    static UIImage *sChev = nil;
    if (sChev) return sChev;
    CGSize sz = CGSizeMake(10.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(2.0f, 2.5f)];
    [p addLineToPoint:CGPointMake(7.5f, 8.0f)];
    [p addLineToPoint:CGPointMake(2.0f, 13.5f)];
    p.lineWidth = 1.8f;
    p.lineCapStyle = kCGLineCapRound;
    p.lineJoinStyle = kCGLineJoinRound;
    [[UIColor colorWithWhite:0.46f alpha:1.0f] setStroke];
    [p stroke];
    sChev = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sChev;
}

@interface GlassMiniPlayerView : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, assign) UITabBarController *ownerTabBarVC;
@property (nonatomic, strong) UIView *pillView;
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) GlassMarqueeLabel *titleLabel;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIImage *miniPlayIcon;
@property (nonatomic, strong) UIImage *miniPauseIcon;
@property (nonatomic, strong) UITapGestureRecognizer *tapGesture;
@property (nonatomic, strong) UIPanGestureRecognizer *panUpGesture;
@property (nonatomic, strong) UISwipeGestureRecognizer *swipeLeftGesture;
@property (nonatomic, strong) UISwipeGestureRecognizer *swipeRightGesture;
@property (nonatomic, assign) void *lastAVItemPtr;
@property (nonatomic, assign) CGSize lastShadowSize;
- (id)initWithTabBarController:(UITabBarController *)tbc;
- (void)refreshContent;
- (void)layoutAndUpdateVisibility;
@end

@interface MPAVItem : NSObject
- (MPMediaItem *)mediaItem;
- (NSString *)mainTitle;
- (NSString *)artist;
- (NSString *)lyrics;
- (NSData *)artworkImageData;
- (double)durationFromExternalMetadata;
- (double)duration;
@end

@interface MPAVController : NSObject
+ (id)sharedInstance;
- (MPAVItem *)currentItem;
- (BOOL)isPlaying;
- (void)play;
- (void)pause;
- (void)togglePlayback;
- (double)currentTime;
- (void)setCurrentTime:(double)time;
- (BOOL)changePlaybackIndexBy:(NSInteger)delta;
- (NSUInteger)repeatType;
- (void)setRepeatType:(NSUInteger)type;
- (NSUInteger)shuffleType;
- (void)setShuffleType:(NSUInteger)type;
@end

@interface IUNowPlayingPortraitViewController : UIViewController
- (MPAVController *)player;
- (void)backButtonAction:(id)sender;
@end

@interface IUTableCellConfiguration : NSObject
- (id)entity;
- (id)mediaItem;
- (id)item;
- (id)representedObject;
- (unsigned)numberOfLabels;
- (NSString *)stringForLabelAtIndex:(unsigned)index;
- (id)backgroundColor;
- (id)colorForLabelAtIndex:(unsigned)index withModifiers:(unsigned)modifiers;
- (id)shadowColorForLabelAtIndex:(unsigned)index withModifiers:(unsigned)modifiers;
- (id)fontForLabelAtIndex:(unsigned)index;
- (id)imageAtIndex:(unsigned)index withModifiers:(unsigned)modifiers;
- (void)drawBackgroundInRect:(CGRect)rect;
@end

@interface UITabBarButtonLabel : UILabel
@end

@interface UINavigationItemButtonView : UIView
- (NSString *)title;
- (BOOL)pressed;
@end

@interface IUAlbumHeaderView : UIView
@end

@interface UITableViewIndex : UIControl
@end

@interface UITabBarCustomizeView : UIView
@end

@interface IUMediaEntityCellConfiguration : IUTableCellConfiguration
@end

@interface IUSongCellConfiguration : IUMediaEntityCellConfiguration
+ (CGFloat)rowHeightForGlobalContext:(id)ctx;
@end

@interface IUMediaTableCell : UITableViewCell
- (id)configuration;
@end

@interface UINavigationButton : UIButton
@end

@interface UINavigationTransitionView : UIView
- (BOOL)transition:(int)transition fromView:(UIView *)fromView toView:(UIView *)toView;
@end

@interface UITransitionView : UIView
- (BOOL)transition:(int)transition fromView:(UIView *)fromView toView:(UIView *)toView;
@end

@interface UISectionHeaderCell : UIView
@end

@interface IUNowPlayingNavigationButton : UIButton
@end

static BOOL gNowPlayingVisible = NO;
static void GMSetNowPlayingVisible(BOOL visible) {
    BOOL changed = (gNowPlayingVisible != visible);
    gNowPlayingVisible = visible;
    if (changed || visible) {
        CFStringRef name = visible ? CFSTR("com.music18.nowplaying.show") : CFSTR("com.music18.nowplaying.hide");
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, NULL, NULL, true);
    }
}
static BOOL gPendingSheetPresent = NO;
static BOOL gOpeningNowPlayingFromMini = NO;
static CFAbsoluteTime gLastBackdropCaptureTime = 0.0;
static CGRect gLastMiniBarRect = {{0.0f, 0.0f}, {0.0f, 0.0f}};
static __weak MPAVController *gCachedPlayer = nil;
static __weak UIViewController *gLastNowPlayingVC = nil;
static __weak GlassMiniPlayerView *gMiniPlayer = nil;
static UIImage *gLibraryBackdropImage = nil;
static NSCache *gSongThumbCache = nil;
static dispatch_queue_t gThumbQueue = NULL;

static UIColor *GMAppleMusicRed(void) {
    static UIColor *c = nil;
    if (!c) c = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:1.0f];
    return c;
}

static UIColor *GMDarkSurfaceColor(void) {
    static UIColor *c = nil;
    if (!c) c = [UIColor colorWithRed:0.11f green:0.11f blue:0.12f alpha:1.0f];
    return c;
}

static UIColor *GMSecondaryGrayColor(void) {
    static UIColor *c = nil;
    if (!c) c = [UIColor colorWithWhite:0.56f alpha:1.0f];
    return c;
}

static UIImage *GMSolidBarImage(UIColor *bgColor, CGFloat height, UIColor *hairlineColor, BOOL hairlineAtTop) {
    CGSize sz = CGSizeMake(4.0f, height);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    [bgColor setFill];
    UIRectFill(CGRectMake(0.0f, 0.0f, sz.width, sz.height));
    if (hairlineColor) {
        [hairlineColor setFill];
        CGFloat y = hairlineAtTop ? 0.0f : (height - 0.5f);
        UIRectFill(CGRectMake(0.0f, y, sz.width, 0.5f));
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 1.0f, 0.0f, 1.0f)];
}

static UIImage *GMClearPixelImage(void) {
    static UIImage *sClear = nil;
    if (sClear) return sClear;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(2.0f, 2.0f), NO, 0.0f);
    sClear = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sClear;
}

static UIImage *GMRoundedFieldImage(UIColor *fillColor, CGFloat height, CGFloat radius) {
    CGSize sz = CGSizeMake(radius * 2.0f + 8.0f, height);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0f, 0.0f, sz.width, sz.height)
                                                    cornerRadius:radius];
    [fillColor setFill];
    [path fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(radius, radius + 1.0f, radius, radius + 1.0f)];
}

static UIImage *GMNavBackChevronButtonImage(void) {
    CGSize sz = CGSizeMake(20.0f, 30.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [GMAppleMusicRed() setStroke];
    CGContextSetLineWidth(c, 2.2f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextMoveToPoint(c, 11.5f, 8.0f);
    CGContextAddLineToPoint(c, 4.5f, 15.0f);
    CGContextAddLineToPoint(c, 11.5f, 22.0f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 16.0f, 0.0f, 2.0f)];
}

static UIImage *GMPlayIconTinted(CGFloat size, UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setFill];
    [color setStroke];
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextSetLineWidth(c, MAX(1.2f, size * 0.08f));
    CGFloat pad = size * 0.14f;
    CGFloat xOff = size * 0.08f;
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, pad + xOff, pad);
    CGContextAddLineToPoint(c, size - pad, size * 0.5f);
    CGContextAddLineToPoint(c, pad + xOff, size - pad);
    CGContextClosePath(c);
    CGContextDrawPath(c, kCGPathFillStroke);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Pre-renders rounded album art onto pure black opaque bitmap (ZERO masksToBounds GPU cost on scroll!)
static UIImage *GMPreRoundedSongThumb(UIImage *source, CGFloat size, CGFloat radius) {
    if (!source) return nil;
    CGSize sz = CGSizeMake(size, size);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0f);
    [[UIColor blackColor] setFill];
    UIRectFill(CGRectMake(0.0f, 0.0f, size, size));

    CGRect rect = CGRectMake(0.0f, 0.0f, size, size);
    UIBezierPath *clip = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    [clip addClip];

    // Aspect-fill draw
    CGSize imgSz = source.size;
    if (imgSz.width > 0.0f && imgSz.height > 0.0f) {
        CGFloat scale = MAX(size / imgSz.width, size / imgSz.height);
        CGFloat dw = imgSz.width * scale;
        CGFloat dh = imgSz.height * scale;
        [source drawInRect:CGRectMake((size - dw) * 0.5f, (size - dh) * 0.5f, dw, dh)];
    } else {
        [source drawInRect:rect];
    }

    // Subtle 0.5pt rim so dark covers stand out cleanly against #000000
    [[UIColor colorWithWhite:1.0f alpha:0.14f] setStroke];
    clip.lineWidth = 0.8f;
    [clip stroke];

    UIImage *outImg = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return outImg;
}

static UIImage *GMFallbackSongThumb(void) {
    static UIImage *sThumb = nil;
    if (sThumb) return sThumb;
    CGFloat size = 42.0f;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), YES, 0.0f);
    [[UIColor blackColor] setFill];
    UIRectFill(CGRectMake(0.0f, 0.0f, size, size));

    UIBezierPath *bg = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0f, 0.0f, size, size) cornerRadius:5.5f];
    [[UIColor colorWithRed:0.14f green:0.14f blue:0.16f alpha:1.0f] setFill];
    [bg fill];

    [[UIColor colorWithWhite:1.0f alpha:0.28f] setFill];
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextFillEllipseInRect(c, CGRectMake(12.0f, 25.0f, 6.5f, 5.0f));
    CGContextFillEllipseInRect(c, CGRectMake(23.0f, 22.5f, 6.5f, 5.0f));
    CGContextFillRect(c, CGRectMake(17.0f, 13.0f, 1.8f, 14.0f));
    CGContextFillRect(c, CGRectMake(28.0f, 10.5f, 1.8f, 14.0f));
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 17.0f, 13.0f);
    CGContextAddLineToPoint(c, 29.8f, 10.2f);
    CGContextAddLineToPoint(c, 29.8f, 13.5f);
    CGContextAddLineToPoint(c, 17.0f, 16.3f);
    CGContextClosePath(c);
    CGContextFillPath(c);

    sThumb = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sThumb;
}

static void GMInitThumbPipelineOnce(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        gSongThumbCache = [[NSCache alloc] init];
        gSongThumbCache.countLimit = 45;
        gThumbQueue = dispatch_queue_create("com.solidglass.music18.thumbs", DISPATCH_QUEUE_SERIAL);
        dispatch_set_target_queue(gThumbQueue, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0));
    });
}

static UIImage *GMBlackNavBgImage(void) {
    static UIImage *img = nil;
    if (!img) img = GMSolidBarImage([UIColor blackColor], 44.0f, [UIColor colorWithWhite:0.16f alpha:1.0f], NO);
    return img;
}

static UIImage *GMBlackTabBgImage(void) {
    static UIImage *img = nil;
    if (!img) img = GMSolidBarImage([UIColor blackColor], 49.0f, [UIColor colorWithWhite:0.16f alpha:1.0f], YES);
    return img;
}

static NSDictionary *GMNavTitleAttrs(void) {
    static NSDictionary *d = nil;
    if (!d) {
        d = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue-Bold" size:17.5f], UITextAttributeFont,
            [UIColor whiteColor], UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
    }
    return d;
}

// ============================================================================
// Crisp SF-Symbols-Style Tab Bar Vector Icons (24x24pt @2x, Gray & Red)
// ============================================================================
static UIImage *GMTabIconPlaylists(UIColor *col) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setStroke];
    [col setFill];
    CGContextSetLineWidth(c, 1.8f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextMoveToPoint(c, 3.0f, 6.0f);  CGContextAddLineToPoint(c, 18.0f, 6.0f);
    CGContextMoveToPoint(c, 3.0f, 11.0f); CGContextAddLineToPoint(c, 14.0f, 11.0f);
    CGContextMoveToPoint(c, 3.0f, 16.0f); CGContextAddLineToPoint(c, 12.0f, 16.0f);
    CGContextStrokePath(c);
    // Small music note at bottom-right
    CGContextFillEllipseInRect(c, CGRectMake(14.0f, 16.0f, 4.8f, 3.6f));
    CGContextFillRect(c, CGRectMake(17.4f, 10.0f, 1.5f, 8.0f));
    CGContextMoveToPoint(c, 18.0f, 10.5f); CGContextAddLineToPoint(c, 21.5f, 11.8f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMTabIconArtists(UIColor *col) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setStroke];
    [col setFill];
    // Clean microphone silhouette (Apple Music Artists)
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(8.5f, 3.5f, 7.0f, 11.0f) cornerRadius:3.5f] fill];
    CGContextSetLineWidth(c, 1.8f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextAddArc(c, 12.0f, 11.5f, 6.2f, 0.15f, (CGFloat)M_PI - 0.15f, 0);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 12.0f, 17.7f); CGContextAddLineToPoint(c, 12.0f, 21.0f);
    CGContextMoveToPoint(c, 8.5f, 21.0f);  CGContextAddLineToPoint(c, 15.5f, 21.0f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMTabIconSongs(UIColor *col) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setFill];
    CGContextFillEllipseInRect(c, CGRectMake(4.0f, 16.0f, 5.5f, 4.2f));
    CGContextFillEllipseInRect(c, CGRectMake(14.0f, 14.0f, 5.5f, 4.2f));
    CGContextFillRect(c, CGRectMake(8.0f, 6.0f, 1.8f, 12.0f));
    CGContextFillRect(c, CGRectMake(18.0f, 4.0f, 1.8f, 12.0f));
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 8.0f, 6.0f);
    CGContextAddLineToPoint(c, 19.8f, 3.8f);
    CGContextAddLineToPoint(c, 19.8f, 6.8f);
    CGContextAddLineToPoint(c, 8.0f, 9.0f);
    CGContextClosePath(c);
    CGContextFillPath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMTabIconAlbums(UIColor *col) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setFill];
    [col setStroke];
    // Top stacked library bar
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6.5f, 3.5f, 11.0f, 2.0f) cornerRadius:1.0f] fill];
    // Main album square with center note/circle
    UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.5f, 7.0f, 15.0f, 14.0f) cornerRadius:2.8f];
    [box fill];
    [[UIColor blackColor] setFill];
    CGContextFillEllipseInRect(c, CGRectMake(9.5f, 11.5f, 5.0f, 5.0f));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMTabIconMore(UIColor *col) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setFill];
    CGContextFillEllipseInRect(c, CGRectMake(3.5f, 10.0f, 4.0f, 4.0f));
    CGContextFillEllipseInRect(c, CGRectMake(10.0f, 10.0f, 4.0f, 4.0f));
    CGContextFillEllipseInRect(c, CGRectMake(16.5f, 10.0f, 4.0f, 4.0f));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static void GMUpdateTabBarButtonLabels(UITabBar *tabBar) {
    if (!tabBar) return;
    static UIFont *sTabFont = nil;
    if (!sTabFont) {
        sTabFont = [UIFont fontWithName:@"HelveticaNeue-Medium" size:10.0f];
        if (!sTabFont) sTabFont = [UIFont systemFontOfSize:10.0f];
    }
    NSString *selTitle = (tabBar.selectedItem && tabBar.selectedItem.title) ? tabBar.selectedItem.title : nil;
    UIColor *red = GMAppleMusicRed();
    UIColor *gray = GMSecondaryGrayColor();
    UIColor *clear = [UIColor clearColor];
    for (UIView *sub in tabBar.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"TabBarButton"].location != NSNotFound) {
            for (UIView *s2 in sub.subviews) {
                if ([s2 isKindOfClass:[UILabel class]]) {
                    UILabel *lbl = (UILabel *)s2;
                    BOOL isSel = (selTitle && lbl.text && [lbl.text isEqualToString:selTitle]);
                    UIColor *targetCol = isSel ? red : gray;
                    if (lbl.shadowColor != clear) lbl.shadowColor = clear;
                    if (!CGSizeEqualToSize(lbl.shadowOffset, CGSizeZero)) lbl.shadowOffset = CGSizeZero;
                    if (lbl.font != sTabFont) lbl.font = sTabFont;
                    if (lbl.textColor != targetCol) lbl.textColor = targetCol;
                }
            }
        }
    }
}

static void GMStyleTabBarItems(UITabBar *tabBar) {
    if (!tabBar || tabBar.items.count == 0) return;
    static NSArray *sNormIcons = nil;
    static NSArray *sSelIcons  = nil;
    static NSDictionary *sNormTitleAttrs = nil;
    static NSDictionary *sSelTitleAttrs  = nil;
    if (!sNormIcons) {
        UIColor *gray = GMSecondaryGrayColor();
        UIColor *red  = GMAppleMusicRed();
        sNormIcons = [NSArray arrayWithObjects:
            GMTabIconPlaylists(gray), GMTabIconArtists(gray), GMTabIconSongs(gray),
            GMTabIconAlbums(gray), GMTabIconMore(gray), nil];
        sSelIcons = [NSArray arrayWithObjects:
            GMTabIconPlaylists(red), GMTabIconArtists(red), GMTabIconSongs(red),
            GMTabIconAlbums(red), GMTabIconMore(red), nil];
        sNormTitleAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue-Medium" size:10.0f], UITextAttributeFont,
            gray, UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        sSelTitleAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue-Medium" size:10.0f], UITextAttributeFont,
            red, UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
    }

    NSUInteger count = tabBar.items.count;
    for (NSUInteger i = 0; i < count; i++) {
        UITabBarItem *item = [tabBar.items objectAtIndex:i];
        NSString *t = item.title ? item.title : @"";
        NSUInteger iconIdx = (i < 5) ? i : 4;
        if ([t rangeOfString:@"DS" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [t rangeOfString:@"Danh" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [t rangeOfString:@"Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            iconIdx = 0;
        } else if ([t rangeOfString:@"Ngh" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                   [t rangeOfString:@"Artist" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            iconIdx = 1;
        } else if ([t rangeOfString:@"Bài" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                   [t rangeOfString:@"Song" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            iconIdx = 2;
        } else if ([t rangeOfString:@"Album" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            iconIdx = 3;
        } else if ([t rangeOfString:@"Thêm" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                   [t rangeOfString:@"More" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            iconIdx = 4;
        }
        UIImage *selImg = [sSelIcons objectAtIndex:iconIdx];
        UIImage *normImg = [sNormIcons objectAtIndex:iconIdx];
        if ([item finishedSelectedImage] != selImg || [item finishedUnselectedImage] != normImg) {
            [item setFinishedSelectedImage:selImg withFinishedUnselectedImage:normImg];
            [item setTitleTextAttributes:sNormTitleAttrs forState:UIControlStateNormal];
            [item setTitleTextAttributes:sSelTitleAttrs forState:UIControlStateSelected];
        }
    }
    GMUpdateTabBarButtonLabels(tabBar);
}

static void GMApplyDarkAppearanceOnce(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        UIImage *blackNavBg = GMBlackNavBgImage();
        UIImage *blackTabBg = GMBlackTabBgImage();
        UIImage *clearBtn   = GMSolidBarImage([UIColor clearColor], 30.0f, nil, NO);
        UIImage *backBtn    = GMNavBackChevronButtonImage();
        UIImage *searchBg   = GMSolidBarImage([UIColor blackColor], 44.0f, nil, NO);
        UIImage *searchFld  = GMRoundedFieldImage(GMDarkSurfaceColor(), 30.0f, 9.0f);

        UINavigationBar *navApp = [UINavigationBar appearance];
        [navApp setBackgroundImage:blackNavBg forBarMetrics:UIBarMetricsDefault];
        if ([navApp respondsToSelector:@selector(setShadowImage:)]) {
            [navApp setShadowImage:GMClearPixelImage()];
        }
        [navApp setTitleTextAttributes:GMNavTitleAttrs()];

        UIBarButtonItem *barItemApp = [UIBarButtonItem appearance];
        [barItemApp setBackgroundImage:clearBtn forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [barItemApp setBackgroundImage:clearBtn forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
        [barItemApp setBackgroundImage:clearBtn forState:UIControlStateDisabled barMetrics:UIBarMetricsDefault];
        [barItemApp setBackButtonBackgroundImage:backBtn forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [barItemApp setBackButtonBackgroundImage:backBtn forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
        NSDictionary *btnAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue" size:15.5f], UITextAttributeFont,
            GMAppleMusicRed(), UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        [barItemApp setTitleTextAttributes:btnAttrs forState:UIControlStateNormal];
        [barItemApp setTitleTextAttributes:btnAttrs forState:UIControlStateHighlighted];
        [barItemApp setTitleTextAttributes:btnAttrs forState:UIControlStateDisabled];

        UITabBar *tabApp = [UITabBar appearance];
        [tabApp setBackgroundImage:blackTabBg];
        [tabApp setSelectionIndicatorImage:GMClearPixelImage()];
        if ([tabApp respondsToSelector:@selector(setSelectedImageTintColor:)]) {
            [tabApp setSelectedImageTintColor:GMAppleMusicRed()];
        }
        if ([tabApp respondsToSelector:@selector(setShadowImage:)]) {
            [tabApp setShadowImage:GMClearPixelImage()];
        }

        UITabBarItem *tabItemApp = [UITabBarItem appearance];
        NSDictionary *tabNormAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            GMSecondaryGrayColor(), UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        NSDictionary *tabSelAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            GMAppleMusicRed(), UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        [tabItemApp setTitleTextAttributes:tabNormAttrs forState:UIControlStateNormal];
        [tabItemApp setTitleTextAttributes:tabSelAttrs forState:UIControlStateSelected];

        UISearchBar *searchApp = [UISearchBar appearance];
        [searchApp setBackgroundImage:searchBg];
        [searchApp setSearchFieldBackgroundImage:searchFld forState:UIControlStateNormal];
        if ([searchApp respondsToSelector:@selector(setScopeBarBackgroundImage:)]) {
            [searchApp setScopeBarBackgroundImage:searchBg];
        }

        UIToolbar *tbApp = [UIToolbar appearance];
        [tbApp setBackgroundImage:blackTabBg forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
        if ([tbApp respondsToSelector:@selector(setShadowImage:forToolbarPosition:)]) {
            [tbApp setShadowImage:GMClearPixelImage() forToolbarPosition:UIToolbarPositionAny];
        }

        UISegmentedControl *segApp = [UISegmentedControl appearance];
        UIImage *segNormBg = GMRoundedFieldImage(GMDarkSurfaceColor(), 28.0f, 7.0f);
        UIImage *segSelBg  = GMRoundedFieldImage(GMAppleMusicRed(), 28.0f, 7.0f);
        [segApp setBackgroundImage:segNormBg forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [segApp setBackgroundImage:segSelBg  forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        [segApp setDividerImage:GMSolidBarImage([UIColor colorWithWhite:0.22f alpha:1.0f], 28.0f, nil, NO)
            forLeftSegmentState:UIControlStateNormal
              rightSegmentState:UIControlStateNormal
                     barMetrics:UIBarMetricsDefault];
        NSDictionary *segNormAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue-Medium" size:13.0f], UITextAttributeFont,
            [UIColor colorWithWhite:0.86f alpha:1.0f], UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        NSDictionary *segSelAttrs = [NSDictionary dictionaryWithObjectsAndKeys:
            [UIFont fontWithName:@"HelveticaNeue-Medium" size:13.0f], UITextAttributeFont,
            [UIColor whiteColor], UITextAttributeTextColor,
            [UIColor clearColor], UITextAttributeTextShadowColor,
            [NSValue valueWithUIOffset:UIOffsetZero], UITextAttributeTextShadowOffset,
            nil];
        [segApp setTitleTextAttributes:segNormAttrs forState:UIControlStateNormal];
        [segApp setTitleTextAttributes:segSelAttrs  forState:UIControlStateSelected];
    });
}

static void GMCaptureLibraryBackdropFromWindow(UIWindow *win) {
    if (gNowPlayingVisible || !win) return;
    if (win.bounds.size.width < 100.0f || win.bounds.size.height < 100.0f) return;

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (gLibraryBackdropImage && (now - gLastBackdropCaptureTime) < 0.25) return;

    CGFloat statusH = [UIApplication sharedApplication].statusBarFrame.size.height;
    if (statusH <= 0.0f || statusH > 40.0f) statusH = 20.0f;

    // Record exact Mini Player pill geometry in sheet coordinates before hiding it
    GlassMiniPlayerView *mini = gMiniPlayer;
    BOOL miniWasHidden = mini ? mini.hidden : YES;
    if (mini && mini.superview && !miniWasHidden) {
        CGRect rInWin = [mini.superview convertRect:mini.frame toView:win];
        rInWin.origin.y -= statusH;
        if (rInWin.size.width > 100.0f && rInWin.size.height >= 40.0f) {
            gLastMiniBarRect = rInWin;
        }
        mini.hidden = YES;
    }

    // Native Retina opaque capture: 100% crisp behind sliding sheet (released immediately in viewDidDisappear)
    CGSize capSize = CGSizeMake(win.bounds.size.width, win.bounds.size.height - statusH);
    UIGraphicsBeginImageContextWithOptions(capSize, YES, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (ctx) {
        CGContextTranslateCTM(ctx, 0.0f, -statusH);
        [win.layer renderInContext:ctx];
        UIImage *snap = UIGraphicsGetImageFromCurrentImageContext();
        if (snap) {
            gLibraryBackdropImage = snap;
            gLastBackdropCaptureTime = now;
        }
    }
    UIGraphicsEndImageContext();

    if (mini && !miniWasHidden) {
        mini.hidden = NO;
    }
}

static MPAVController *GMGetPlayer(UIViewController *vc) {
    if (vc && [vc respondsToSelector:@selector(player)]) {
        MPAVController *p = [(IUNowPlayingPortraitViewController *)vc player];
        if (p) {
            gCachedPlayer = p;
            return p;
        }
    }
    Class cls = NSClassFromString(@"MPAVController");
    if (cls && [cls respondsToSelector:@selector(sharedInstance)]) {
        MPAVController *p = [cls sharedInstance];
        if (p) {
            gCachedPlayer = p;
            return p;
        }
    }
    return gCachedPlayer;
}

// Ultra-fast vImage box-blur on 48x48 downscaled artwork (<1ms on iPhone 4S A5)
static UIImage *GMBlurredBackgroundImage(UIImage *source) {
    if (!source) return nil;

    CGSize smallSize = CGSizeMake(48.0f, 48.0f);
    UIGraphicsBeginImageContextWithOptions(smallSize, YES, 1.0f);
    [source drawInRect:CGRectMake(0, 0, smallSize.width, smallSize.height)];
    UIImage *smallImg = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!smallImg || !smallImg.CGImage) return source;

    CGImageRef imgRef = smallImg.CGImage;
    size_t width = CGImageGetWidth(imgRef);
    size_t height = CGImageGetHeight(imgRef);
    size_t bytesPerRow = width * 4;
    size_t bufSize = bytesPerRow * height;

    void *inBuf = malloc(bufSize);
    void *outBuf = malloc(bufSize);
    if (!inBuf || !outBuf) {
        if (inBuf) free(inBuf);
        if (outBuf) free(outBuf);
        return smallImg;
    }

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), imgRef);
    CGContextRelease(ctx);

    vImage_Buffer src = { inBuf, height, width, bytesPerRow };
    vImage_Buffer dst = { outBuf, height, width, bytesPerRow };

    uint32_t kernel = 13;
    vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    vImageBoxConvolve_ARGB8888(&dst, &src, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);

    CGContextRef outCtx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                                kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGImageRef blurredRef = CGBitmapContextCreateImage(outCtx);
    UIImage *result = [UIImage imageWithCGImage:blurredRef];

    CGImageRelease(blurredRef);
    CGContextRelease(outCtx);
    CGColorSpaceRelease(cs);
    free(inBuf);
    free(outBuf);

    return result;
}

// ============================================================================
// Programmatic SF-Style Vector Icons (Rendered Once & Cached)
// ============================================================================
static UIImage *GMTrackPillImage(CGFloat height, UIColor *color) {
    CGSize sz = CGSizeMake(12.0f, height);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, sz.width, sz.height)
                                                    cornerRadius:height * 0.5f];
    [color setFill];
    [path fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5.0f, 0, 5.0f)];
}

static UIImage *GMThumbDotImageWithOffset(CGFloat diam, UIColor *color, CGFloat yShift) {
    // Positive yShift pushes dot down; negative yShift lifts dot up (compensates MPVolumeSlider +2.5pt offset)
    CGFloat padX = 2.0f;
    CGFloat padTop = 2.0f + (yShift > 0.0f ? yShift * 2.0f : 0.0f);
    CGFloat padBot = 2.0f + (yShift < 0.0f ? (-yShift) * 2.0f : 0.0f);
    CGSize sz = CGSizeMake(diam + padX * 2.0f, diam + padTop + padBot);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetShadowWithColor(c, CGSizeMake(0, 1.0f), 2.0f, [UIColor colorWithWhite:0.0f alpha:0.32f].CGColor);
    [color setFill];
    CGContextFillEllipseInRect(c, CGRectMake(padX, padTop, diam, diam));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMThumbDotImage(CGFloat diam, UIColor *color) {
    return GMThumbDotImageWithOffset(diam, color, 0.0f);
}

static UIImage *GMRepeatIcon(BOOL repeatOne, UIColor *color) {
    CGSize sz = CGSizeMake(18.0f, 18.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineWidth(c, 1.55f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);

    // Top loop (left side up -> rounded corner -> top bar to right)
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 2.6f, 9.2f);
    CGContextAddLineToPoint(c, 2.6f, 6.7f);
    CGContextAddArcToPoint(c, 2.6f, 4.6f, 4.8f, 4.6f, 2.1f);
    CGContextAddLineToPoint(c, 14.2f, 4.6f);
    CGContextStrokePath(c);

    // Top-right arrowhead
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 12.1f, 2.5f);
    CGContextAddLineToPoint(c, 14.5f, 4.6f);
    CGContextAddLineToPoint(c, 12.1f, 6.7f);
    CGContextStrokePath(c);

    // Bottom loop (right side down -> rounded corner -> bottom bar to left)
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 15.4f, 8.8f);
    CGContextAddLineToPoint(c, 15.4f, 11.3f);
    CGContextAddArcToPoint(c, 15.4f, 13.4f, 13.2f, 13.4f, 2.1f);
    CGContextAddLineToPoint(c, 3.8f, 13.4f);
    CGContextStrokePath(c);

    // Bottom-left arrowhead
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 5.9f, 11.3f);
    CGContextAddLineToPoint(c, 3.5f, 13.4f);
    CGContextAddLineToPoint(c, 5.9f, 15.5f);
    CGContextStrokePath(c);

    if (repeatOne) {
        // Crisp centered "1" inside the repeat loop
        CGContextSetLineWidth(c, 1.4f);
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, 7.9f, 8.0f);
        CGContextAddLineToPoint(c, 9.1f, 6.9f);
        CGContextAddLineToPoint(c, 9.1f, 11.1f);
        CGContextStrokePath(c);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMShuffleIcon(UIColor *color) {
    CGSize sz = CGSizeMake(18.0f, 18.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    CGContextSetLineWidth(c, 1.55f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);

    // Bottom-left to top-right crossing curve
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 2.4f, 12.8f);
    CGContextAddLineToPoint(c, 4.9f, 12.8f);
    CGContextAddCurveToPoint(c, 7.8f, 12.8f, 9.2f, 5.2f, 12.1f, 5.2f);
    CGContextAddLineToPoint(c, 14.5f, 5.2f);
    CGContextStrokePath(c);

    // Top-right arrowhead
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 12.4f, 3.1f);
    CGContextAddLineToPoint(c, 14.8f, 5.2f);
    CGContextAddLineToPoint(c, 12.4f, 7.3f);
    CGContextStrokePath(c);

    // Top-left to bottom-right crossing curve
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 2.4f, 5.2f);
    CGContextAddLineToPoint(c, 4.9f, 5.2f);
    CGContextAddCurveToPoint(c, 7.8f, 5.2f, 9.2f, 12.8f, 12.1f, 12.8f);
    CGContextAddLineToPoint(c, 14.5f, 12.8f);
    CGContextStrokePath(c);

    // Bottom-right arrowhead
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 12.4f, 10.7f);
    CGContextAddLineToPoint(c, 14.8f, 12.8f);
    CGContextAddLineToPoint(c, 12.4f, 14.9f);
    CGContextStrokePath(c);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMPlayIcon(CGFloat size) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextSetLineWidth(c, MAX(1.5f, size * 0.072f));
    CGFloat pad = size * 0.16f;
    CGFloat xOff = size * 0.07f;
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, pad + xOff, pad);
    CGContextAddLineToPoint(c, size - pad, size * 0.5f);
    CGContextAddLineToPoint(c, pad + xOff, size - pad);
    CGContextClosePath(c);
    CGContextDrawPath(c, kCGPathFillStroke);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMPauseIcon(CGFloat size) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0.0f);
    [[UIColor whiteColor] setFill];
    CGFloat bw = size * 0.23f;
    CGFloat bh = size * 0.68f;
    CGFloat y = (size - bh) * 0.5f;
    CGFloat gap = size * 0.16f;
    CGFloat x1 = size * 0.5f - gap * 0.5f - bw;
    CGFloat x2 = size * 0.5f + gap * 0.5f;
    CGFloat cr = MAX(1.5f, size * 0.062f);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x1, y, bw, bh) cornerRadius:cr] fill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x2, y, bw, bh) cornerRadius:cr] fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMSkipIcon(CGFloat size, BOOL forward) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextSetLineWidth(c, MAX(1.3f, size * 0.065f));
    CGFloat midY = size * 0.5f;
    CGFloat h = size * 0.44f;
    CGFloat w = size * 0.36f;
    CGFloat cx = size * 0.5f;

    for (int i = 0; i < 2; i++) {
        CGFloat xA, xTip;
        if (forward) {
            xA = (i == 0) ? (cx - w) : cx;
            xTip = xA + w;
        } else {
            xA = (i == 0) ? (cx + w) : cx;
            xTip = xA - w;
        }
        CGContextBeginPath(c);
        CGContextMoveToPoint(c, xA, midY - h * 0.5f);
        CGContextAddLineToPoint(c, xTip, midY);
        CGContextAddLineToPoint(c, xA, midY + h * 0.5f);
        CGContextClosePath(c);
        CGContextDrawPath(c, kCGPathFillStroke);
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMSpeakerIcon(BOOL loud) {
    CGSize sz = CGSizeMake(16.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    UIColor *col = [UIColor colorWithWhite:1.0f alpha:0.55f];
    [col setFill];
    [col setStroke];

    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 2.0f, 6.0f);
    CGContextAddLineToPoint(c, 5.0f, 6.0f);
    CGContextAddLineToPoint(c, 8.5f, 3.0f);
    CGContextAddLineToPoint(c, 8.5f, 13.0f);
    CGContextAddLineToPoint(c, 5.0f, 10.0f);
    CGContextAddLineToPoint(c, 2.0f, 10.0f);
    CGContextClosePath(c);
    CGContextFillPath(c);

    if (loud) {
        CGContextSetLineWidth(c, 1.3f);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextAddArc(c, 8.5f, 8.0f, 3.0f, -0.7f, 0.7f, 0);
        CGContextStrokePath(c);
        CGContextAddArc(c, 8.5f, 8.0f, 5.5f, -0.75f, 0.75f, 0);
        CGContextStrokePath(c);
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMBackChevronIcon(void) {
    CGSize sz = CGSizeMake(24.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [[UIColor colorWithWhite:1.0f alpha:0.82f] setStroke];
    CGContextSetLineWidth(c, 2.2f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    // Subtle downward chevron indicating swipe/tap down to return to music library
    CGContextMoveToPoint(c, 6.0f, 9.0f);
    CGContextAddLineToPoint(c, 12.0f, 15.0f);
    CGContextAddLineToPoint(c, 18.0f, 9.0f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMFallbackArtwork(void) {
    static UIImage *sFallback = nil;
    if (sFallback) return sFallback;
    CGSize sz = CGSizeMake(220.0f, 220.0f);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comps[8] = { 0.22f, 0.24f, 0.28f, 1.0f, 0.12f, 0.13f, 0.16f, 1.0f };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(c, grad, CGPointMake(0, 0), CGPointMake(0, sz.height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    [[UIColor colorWithWhite:1.0f alpha:0.25f] setFill];
    CGContextFillEllipseInRect(c, CGRectMake(64, 130, 32, 24));
    CGContextFillEllipseInRect(c, CGRectMake(120, 118, 32, 24));
    CGContextFillRect(c, CGRectMake(88, 72, 8, 70));
    CGContextFillRect(c, CGRectMake(144, 60, 8, 70));
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 88, 72);
    CGContextAddLineToPoint(c, 152, 58);
    CGContextAddLineToPoint(c, 152, 74);
    CGContextAddLineToPoint(c, 88, 88);
    CGContextClosePath(c);
    CGContextFillPath(c);

    sFallback = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sFallback;
}

static NSString *GMFormatTime(NSTimeInterval seconds, BOOL negative) {
    if (isnan(seconds) || isinf(seconds) || seconds < 0) seconds = 0;
    NSInteger total = (NSInteger)floor(seconds);
    NSInteger mins = total / 60;
    NSInteger secs = total % 60;
    if (negative) {
        return [NSString stringWithFormat:@"-%ld:%02ld", (long)mins, (long)secs];
    }
    return [NSString stringWithFormat:@"%ld:%02ld", (long)mins, (long)secs];
}

// ============================================================================
// Offline Lyrics & Time-Synced LRC Parser ([mm:ss.xx]) + SF Quote-Bubble Icon
// ============================================================================
static UIImage *GMLyricsIcon(UIColor *color) {
    CGSize sz = CGSizeMake(20.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineWidth(c, 1.55f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);

    // Speech bubble outline
    UIBezierPath *bubble = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.5f, 2.5f, 15.0f, 12.0f) cornerRadius:3.2f];
    [bubble setLineWidth:1.55f];
    [bubble stroke];

    // Small pointer tail at bottom-left
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 6.2f, 14.5f);
    CGContextAddLineToPoint(c, 5.0f, 17.5f);
    CGContextAddLineToPoint(c, 9.5f, 14.5f);
    CGContextStrokePath(c);

    // Clean opening double-quote marks inside bubble ("")
    CGContextFillEllipseInRect(c, CGRectMake(6.0f, 7.2f, 2.8f, 2.8f));
    CGContextFillEllipseInRect(c, CGRectMake(11.0f, 7.2f, 2.8f, 2.8f));
    CGContextSetLineWidth(c, 1.35f);
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 8.3f, 8.8f);
    CGContextAddQuadCurveToPoint(c, 8.2f, 11.2f, 6.4f, 11.6f);
    CGContextMoveToPoint(c, 13.3f, 8.8f);
    CGContextAddQuadCurveToPoint(c, 13.2f, 11.2f, 11.4f, 11.6f);
    CGContextStrokePath(c);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@interface GMLyricLine : NSObject
@property (nonatomic, assign) double time;
@property (nonatomic, copy) NSString *text;
@end

@implementation GMLyricLine
@end

static BOOL GMParseLRCTimestamp(NSString *tag, double *outSeconds) {
    // Expects inner content without brackets, e.g. "01:23.45", "1:23.456", "01:23:45", "01:23"
    if (tag.length < 4 || tag.length > 12) return NO;
    NSRange colonRange = [tag rangeOfString:@":"];
    if (colonRange.location == NSNotFound || colonRange.location == 0) return NO;

    NSString *minStr = [tag substringToIndex:colonRange.location];
    for (NSUInteger i = 0; i < minStr.length; i++) {
        unichar ch = [minStr characterAtIndex:i];
        if (ch < '0' || ch > '9') return NO;
    }

    NSString *rest = [tag substringFromIndex:(colonRange.location + 1)];
    if (rest.length < 2) return NO;
    NSCharacterSet *sepSet = [NSCharacterSet characterSetWithCharactersInString:@".:"];
    NSRange fracRange = [rest rangeOfCharacterFromSet:sepSet];

    NSString *secStr = (fracRange.location == NSNotFound) ? rest : [rest substringToIndex:fracRange.location];
    NSString *fracStr = (fracRange.location == NSNotFound) ? @"" : [rest substringFromIndex:(fracRange.location + 1)];
    if (secStr.length == 0) return NO;
    for (NSUInteger i = 0; i < secStr.length; i++) {
        unichar ch = [secStr characterAtIndex:i];
        if (ch < '0' || ch > '9') return NO;
    }
    for (NSUInteger i = 0; i < fracStr.length; i++) {
        unichar ch = [fracStr characterAtIndex:i];
        if (ch < '0' || ch > '9') return NO;
    }

    double mins = [minStr doubleValue];
    double secs = [secStr doubleValue];
    double frac = 0.0;
    if (fracStr.length > 0) {
        double denom = pow(10.0, (double)fracStr.length);
        frac = [fracStr doubleValue] / denom;
    }
    if (outSeconds) *outSeconds = mins * 60.0 + secs + frac;
    return YES;
}

static NSArray *GMParseLyricsString(NSString *raw, BOOL *outIsSynced) {
    if (outIsSynced) *outIsSynced = NO;
    if (!raw || raw.length == 0) return nil;

    NSString *norm = [[raw stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"]
                      stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
    NSArray *rawLines = [norm componentsSeparatedByString:@"\n"];
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];

    double offsetSec = 0.0;
    NSMutableArray *syncedLines = [NSMutableArray array];
    NSMutableArray *plainLines = [NSMutableArray array];

    for (NSString *line in rawLines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:ws];
        if (trimmed.length == 0) continue;

        // Check for [offset:±ms]
        if ([trimmed hasPrefix:@"[offset:"] && [trimmed hasSuffix:@"]"]) {
            NSString *valStr = [trimmed substringWithRange:NSMakeRange(8, trimmed.length - 9)];
            offsetSec = [valStr doubleValue] / 1000.0;
            continue;
        }

        // Parse one or more leading [mm:ss.xx] timestamps
        NSMutableArray *times = [NSMutableArray array];
        NSUInteger pos = 0;
        BOOL isMetaTag = NO;
        while (pos < trimmed.length && [trimmed characterAtIndex:pos] == '[') {
            NSRange closeR = [trimmed rangeOfString:@"]" options:0 range:NSMakeRange(pos + 1, trimmed.length - (pos + 1))];
            if (closeR.location == NSNotFound) break;
            NSString *inner = [trimmed substringWithRange:NSMakeRange(pos + 1, closeR.location - (pos + 1))];
            double t = 0.0;
            if (GMParseLRCTimestamp(inner, &t)) {
                [times addObject:[NSNumber numberWithDouble:t]];
                pos = closeR.location + 1;
            } else {
                // Metadata tag like [ar:...], [ti:...], [al:...], [by:...]
                if (pos == 0 && closeR.location == trimmed.length - 1) {
                    isMetaTag = YES;
                }
                break;
            }
        }
        if (isMetaTag) continue;

        if (times.count > 0) {
            NSString *body = [[trimmed substringFromIndex:pos] stringByTrimmingCharactersInSet:ws];
            if (body.length == 0) continue;
            for (NSNumber *tn in times) {
                GMLyricLine *ll = [[GMLyricLine alloc] init];
                double adjusted = [tn doubleValue] - offsetSec;
                ll.time = (adjusted < 0.0) ? 0.0 : adjusted;
                ll.text = body;
                [syncedLines addObject:ll];
            }
        } else {
            GMLyricLine *ll = [[GMLyricLine alloc] init];
            ll.time = -1.0;
            ll.text = trimmed;
            [plainLines addObject:ll];
        }
    }

    if (syncedLines.count > 0) {
        [syncedLines sortUsingComparator:^NSComparisonResult(GMLyricLine *a, GMLyricLine *b) {
            if (a.time < b.time) return NSOrderedAscending;
            if (a.time > b.time) return NSOrderedDescending;
            return NSOrderedSame;
        }];
        if (outIsSynced) *outIsSynced = YES;
        return syncedLines;
    }

    return (plainLines.count > 0) ? plainLines : nil;
}

// ============================================================================
// Vector Icons (Sleep Timer, More Dots), Duration Summary, GPU Marquee Label,
// Process-Wide Sleep Timer, and Native Album/Artist Navigator
// ============================================================================
static UIImage *GMTimerIcon(UIColor *color) {
    CGSize sz = CGSizeMake(16.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineWidth(c, 1.6f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    // Stopwatch ring + top stem + hands
    CGContextStrokeEllipseInRect(c, CGRectMake(2.2f, 3.4f, 11.6f, 11.6f));
    CGContextMoveToPoint(c, 6.2f, 1.3f);
    CGContextAddLineToPoint(c, 9.8f, 1.3f);
    CGContextMoveToPoint(c, 8.0f, 1.3f);
    CGContextAddLineToPoint(c, 8.0f, 3.2f);
    CGContextMoveToPoint(c, 8.0f, 6.0f);
    CGContextAddLineToPoint(c, 8.0f, 9.3f);
    CGContextAddLineToPoint(c, 10.6f, 10.6f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMMoreDotsIcon(UIColor *color) {
    CGSize sz = CGSizeMake(16.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setFill];
    CGContextFillEllipseInRect(c, CGRectMake(1.5f, 6.6f, 2.8f, 2.8f));
    CGContextFillEllipseInRect(c, CGRectMake(6.6f, 6.6f, 2.8f, 2.8f));
    CGContextFillEllipseInRect(c, CGRectMake(11.7f, 6.6f, 2.8f, 2.8f));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static NSString *GMFormatDurationSummary(double totalSeconds) {
    if (!isfinite(totalSeconds) || totalSeconds < 1.0) return @"";
    NSInteger totalMins = (NSInteger)lround(totalSeconds / 60.0);
    if (totalMins < 1) totalMins = 1;
    NSInteger hrs = totalMins / 60;
    NSInteger mins = totalMins % 60;
    if (hrs > 0 && mins > 0) {
        return [NSString stringWithFormat:@"%ld giờ %ld phút", (long)hrs, (long)mins];
    } else if (hrs > 0) {
        return [NSString stringWithFormat:@"%ld giờ", (long)hrs];
    }
    return [NSString stringWithFormat:@"%ld phút", (long)mins];
}

// GPU-Accelerated CoreAnimation Marquee Label (0% CPU, 60 FPS on iPhone 4S)
@interface GlassMarqueeLabel : UIView
@property (nonatomic, copy) NSString *text;
@property (nonatomic, strong) UIFont *font;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, assign) CGFloat gap;
@property (nonatomic, strong) UIView *scrollContent;
@property (nonatomic, strong) UILabel *primaryLabel;
@property (nonatomic, strong) UILabel *cloneLabel;
@property (nonatomic, assign) CGSize lastLayoutSize;
@property (nonatomic, assign) BOOL isScrolling;
- (void)restartMarqueeIfNeeded;
@end

@implementation GlassMarqueeLabel

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = YES;
        self.gap = 36.0f;

        self.scrollContent = [[UIView alloc] initWithFrame:self.bounds];
        self.scrollContent.backgroundColor = [UIColor clearColor];
        self.scrollContent.userInteractionEnabled = NO;
        [self addSubview:self.scrollContent];

        self.primaryLabel = [[UILabel alloc] initWithFrame:self.bounds];
        self.primaryLabel.backgroundColor = [UIColor clearColor];
        self.primaryLabel.textColor = [UIColor whiteColor];
        self.primaryLabel.lineBreakMode = NSLineBreakByClipping;
        [self.scrollContent addSubview:self.primaryLabel];

        self.cloneLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.cloneLabel.backgroundColor = [UIColor clearColor];
        self.cloneLabel.textColor = [UIColor whiteColor];
        self.cloneLabel.lineBreakMode = NSLineBreakByClipping;
        self.cloneLabel.hidden = YES;
        [self.scrollContent addSubview:self.cloneLabel];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(restartMarqueeIfNeeded)
                                                     name:UIApplicationWillEnterForegroundNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setText:(NSString *)text {
    NSString *next = text ? [text copy] : @"";
    if (_text && [_text isEqualToString:next]) return;
    _text = next;
    self.primaryLabel.text = next;
    self.cloneLabel.text = next;
    [self updateMarquee];
}

- (void)setFont:(UIFont *)font {
    _font = font;
    self.primaryLabel.font = font;
    self.cloneLabel.font = font;
    [self updateMarquee];
}

- (void)setTextColor:(UIColor *)textColor {
    _textColor = textColor;
    self.primaryLabel.textColor = textColor;
    self.cloneLabel.textColor = textColor;
}

- (void)setHidden:(BOOL)hidden {
    BOOL changed = (self.hidden != hidden);
    [super setHidden:hidden];
    if (changed) [self updateMarquee];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateMarquee];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGSizeEqualToSize(self.lastLayoutSize, self.bounds.size)) {
        self.lastLayoutSize = self.bounds.size;
        [self updateMarquee];
    }
}

- (void)restartMarqueeIfNeeded {
    if (self.window && !self.hidden) {
        [self updateMarquee];
    }
}

- (void)updateMarquee {
    [self.scrollContent.layer removeAnimationForKey:@"GMMarquee"];
    self.isScrolling = NO;

    CGFloat availW = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (availW < 10.0f || h < 6.0f) return;

    NSString *txt = self.text;
    UIFont *fnt = self.font ? self.font : self.primaryLabel.font;
    CGSize sz = (txt.length > 0 && fnt) ? [txt sizeWithFont:fnt] : CGSizeZero;

    if (sz.width <= availW + 1.0f) {
        self.scrollContent.frame = CGRectMake(0.0f, 0.0f, availW, h);
        self.primaryLabel.frame = CGRectMake(0.0f, 0.0f, availW, h);
        self.cloneLabel.hidden = YES;
        self.layer.mask = nil;
        return;
    }

    CGFloat textW = ceilf((float)sz.width);
    CGFloat step = textW + self.gap;
    self.scrollContent.frame = CGRectMake(0.0f, 0.0f, textW + step, h);
    self.primaryLabel.frame = CGRectMake(0.0f, 0.0f, textW, h);
    self.cloneLabel.frame = CGRectMake(step, 0.0f, textW, h);
    self.cloneLabel.hidden = NO;

    // Subtle right-edge fade mask matching Apple Music
    CAGradientLayer *fade = [CAGradientLayer layer];
    fade.frame = self.bounds;
    fade.startPoint = CGPointMake(0.0f, 0.5f);
    fade.endPoint = CGPointMake(1.0f, 0.5f);
    CGFloat rightFadeStart = MAX(0.70f, (availW - 14.0f) / availW);
    fade.colors = [NSArray arrayWithObjects:
        (id)[UIColor whiteColor].CGColor,
        (id)[UIColor whiteColor].CGColor,
        (id)[UIColor clearColor].CGColor,
        nil];
    fade.locations = [NSArray arrayWithObjects:
        [NSNumber numberWithFloat:0.0f],
        [NSNumber numberWithFloat:rightFadeStart],
        [NSNumber numberWithFloat:1.0f],
        nil];
    self.layer.mask = fade;

    if (!self.window || self.hidden) return;

    CFTimeInterval pauseLead = 2.0;
    CFTimeInterval scrollDur = MAX(2.5, (double)(step / 28.0));
    CFTimeInterval totalDur = pauseLead + scrollDur + 0.5;

    CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
    move.fromValue = [NSNumber numberWithFloat:0.0f];
    move.toValue = [NSNumber numberWithFloat:(float)(-step)];
    move.beginTime = pauseLead;
    move.duration = scrollDur;
    move.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
    move.fillMode = kCAFillModeForwards;

    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = [NSArray arrayWithObject:move];
    group.duration = totalDur;
    group.repeatCount = HUGE_VALF;
    group.removedOnCompletion = NO;
    [self.scrollContent.layer addAnimation:group forKey:@"GMMarquee"];
    self.isScrolling = YES;
}

@end

// Process-Wide Sleep Timer (Countdown + End-of-Track, survives sheet dismiss!)
typedef NS_ENUM(NSInteger, GMSleepTimerMode) {
    GMSleepTimerOff = 0,
    GMSleepTimerCountdown = 1,
    GMSleepTimerEndOfTrack = 2
};

static NSString *const kGMSleepTimerChangedNotification = @"GMSleepTimerChangedNotification";

@interface GMSleepTimerManager : NSObject
@property (nonatomic, assign) GMSleepTimerMode mode;
@property (nonatomic, assign) CFAbsoluteTime endTime;
@property (nonatomic, assign) void *trackedItemPtr;
@property (nonatomic, strong) NSTimer *tickTimer;
+ (GMSleepTimerManager *)sharedManager;
- (void)startCountdownMinutes:(NSInteger)minutes;
- (void)startEndOfCurrentTrack;
- (void)cancel;
- (BOOL)isActive;
- (NSString *)badgeText;
- (NSString *)statusText;
@end

@implementation GMSleepTimerManager

+ (GMSleepTimerManager *)sharedManager {
    static GMSleepTimerManager *sMgr = nil;
    if (!sMgr) sMgr = [[GMSleepTimerManager alloc] init];
    return sMgr;
}

- (id)init {
    self = [super init];
    if (self) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onItemChanged:)
                                                     name:@"MPAVControllerItemChangedNotification"
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [self.tickTimer invalidate];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)isActive {
    return (self.mode != GMSleepTimerOff);
}

- (void)pausePlaybackAndClear {
    self.mode = GMSleepTimerOff;
    self.endTime = 0.0;
    self.trackedItemPtr = NULL;
    [self.tickTimer invalidate];
    self.tickTimer = nil;

    MPAVController *player = GMGetPlayer(nil);
    if (player && [player respondsToSelector:@selector(pause)]) {
        [player pause];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:kGMSleepTimerChangedNotification object:self];
}

- (void)startCountdownMinutes:(NSInteger)minutes {
    if (minutes <= 0) {
        [self cancel];
        return;
    }
    self.mode = GMSleepTimerCountdown;
    self.endTime = CFAbsoluteTimeGetCurrent() + (double)(minutes * 60);
    self.trackedItemPtr = NULL;
    [self.tickTimer invalidate];
    self.tickTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                      target:self
                                                    selector:@selector(onTick:)
                                                    userInfo:nil
                                                     repeats:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:kGMSleepTimerChangedNotification object:self];
}

- (void)startEndOfCurrentTrack {
    MPAVController *player = GMGetPlayer(nil);
    MPAVItem *cur = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    self.mode = GMSleepTimerEndOfTrack;
    self.endTime = 0.0;
    self.trackedItemPtr = (__bridge void *)cur;
    [self.tickTimer invalidate];
    self.tickTimer = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:kGMSleepTimerChangedNotification object:self];
}

- (void)cancel {
    self.mode = GMSleepTimerOff;
    self.endTime = 0.0;
    self.trackedItemPtr = NULL;
    [self.tickTimer invalidate];
    self.tickTimer = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:kGMSleepTimerChangedNotification object:self];
}

- (void)onTick:(NSTimer *)timer {
    if (self.mode != GMSleepTimerCountdown) {
        [self.tickTimer invalidate];
        self.tickTimer = nil;
        return;
    }
    double rem = self.endTime - CFAbsoluteTimeGetCurrent();
    if (rem <= 0.5) {
        [self pausePlaybackAndClear];
        return;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:kGMSleepTimerChangedNotification object:self];
}

- (void)onItemChanged:(NSNotification *)note {
    if (self.mode != GMSleepTimerEndOfTrack) return;
    MPAVController *player = GMGetPlayer(nil);
    MPAVItem *cur = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    void *curPtr = (__bridge void *)cur;
    if (curPtr != self.trackedItemPtr) {
        [self pausePlaybackAndClear];
    }
}

- (NSString *)badgeText {
    if (self.mode == GMSleepTimerEndOfTrack) return @"Hết bài";
    if (self.mode == GMSleepTimerCountdown) {
        NSInteger rem = MAX(0, (NSInteger)ceil(self.endTime - CFAbsoluteTimeGetCurrent()));
        NSInteger m = rem / 60;
        NSInteger s = rem % 60;
        return [NSString stringWithFormat:@"%ld:%02ld", (long)m, (long)s];
    }
    return nil;
}

- (NSString *)statusText {
    if (self.mode == GMSleepTimerEndOfTrack) return @"Dừng khi hết bài này";
    if (self.mode == GMSleepTimerCountdown) {
        return [NSString stringWithFormat:@"Tự dừng sau %@", [self badgeText]];
    }
    return @"Đang tắt";
}

@end

static UITableView *GMFindFirstTableViewInView(UIView *root) {
    if (!root || root.tag == kGlassAZOverlayTag) return nil;
    if ([root isKindOfClass:[UITableView class]]) return (UITableView *)root;
    for (UIView *sub in root.subviews) {
        UITableView *tv = GMFindFirstTableViewInView(sub);
        if (tv) return tv;
    }
    return nil;
}

static void GMNavigateToLibraryCollection(UITabBarController *tbc, BOOL isAlbum, NSNumber *targetPID, NSString *targetName) {
    if (!tbc || (!targetPID && targetName.length == 0)) return;

    UINavigationController *targetNav = nil;
    for (UIViewController *vc in tbc.viewControllers) {
        UINavigationController *nav = [vc isKindOfClass:[UINavigationController class]] ? (UINavigationController *)vc : nil;
        UIViewController *rootVC = (nav && nav.viewControllers.count > 0) ? [nav.viewControllers objectAtIndex:0] : vc;
        NSString *clsName = NSStringFromClass([rootVC class]);
        NSString *tabTitle = vc.tabBarItem.title ? vc.tabBarItem.title : @"";
        if (isAlbum) {
            if ([clsName rangeOfString:@"Album" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                [tabTitle rangeOfString:@"Album" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                targetNav = nav;
                break;
            }
        } else {
            if ([clsName rangeOfString:@"Artist" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                [tabTitle rangeOfString:@"Nghệ" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                [tabTitle rangeOfString:@"Artist" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                targetNav = nav;
                break;
            }
        }
    }
    if (!targetNav) return;

    if (tbc.selectedViewController != targetNav) {
        tbc.selectedViewController = targetNav;
    }
    if (targetNav.viewControllers.count > 1) {
        [targetNav popToRootViewControllerAnimated:NO];
    }

    NSNumber *pidCopy = [targetPID copy];
    NSString *nameCopy = [targetName copy];
    __weak UINavigationController *weakNav = targetNav;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UINavigationController *sNav = weakNav;
        if (!sNav) return;
        UIViewController *rootVC = sNav.topViewController;
        if (!rootVC || !rootVC.isViewLoaded) return;
        UITableView *tv = GMFindFirstTableViewInView(rootVC.view);
        if (!tv || !tv.window) return;
        [tv layoutIfNeeded];

        // Prefer iPodUI's live dataSource query when available so row indices match 1:1 (including Compilations / Album Artists)
        MPMediaQuery *query = nil;
        @try {
            id ds = [rootVC valueForKey:@"dataSource"];
            id qObj = ds ? [ds valueForKey:@"query"] : nil;
            if ([qObj isKindOfClass:[MPMediaQuery class]]) {
                query = (MPMediaQuery *)qObj;
            }
        } @catch (NSException *e) {}
        if (!query) {
            query = isAlbum ? [MPMediaQuery albumsQuery] : [MPMediaQuery artistsQuery];
        }

        NSArray *collections = query.collections;
        if (collections.count == 0) return;

        NSInteger matchFlatIdx = NSNotFound;
        for (NSUInteger i = 0; i < collections.count; i++) {
            MPMediaItemCollection *col = [collections objectAtIndex:i];
            MPMediaItem *rep = col.representativeItem;
            if (!rep) continue;
            if (pidCopy) {
                NSNumber *p = [rep valueForProperty:(isAlbum ? MPMediaItemPropertyAlbumPersistentID : MPMediaItemPropertyArtistPersistentID)];
                if (p && [p isEqualToNumber:pidCopy]) {
                    matchFlatIdx = (NSInteger)i;
                    break;
                }
            }
            if (matchFlatIdx == NSNotFound && nameCopy.length > 0) {
                NSString *n = [rep valueForProperty:(isAlbum ? MPMediaItemPropertyAlbumTitle : MPMediaItemPropertyArtist)];
                if (n && [n caseInsensitiveCompare:nameCopy] == NSOrderedSame) {
                    matchFlatIdx = (NSInteger)i;
                    break;
                }
            }
        }
        if (matchFlatIdx == NSNotFound) return;

        NSInteger sections = [tv numberOfSections];
        if (sections <= 0) return;
        NSInteger totalRows = 0;
        for (NSInteger s = 0; s < sections; s++) {
            totalRows += [tv numberOfRowsInSection:s];
        }
        if (totalRows <= 0) return;

        NSInteger offset = (totalRows > (NSInteger)collections.count) ? (totalRows - (NSInteger)collections.count) : 0;
        NSInteger targetFlat = matchFlatIdx + offset;
        if (targetFlat < 0 || targetFlat >= totalRows) return;

        NSInteger running = 0;
        NSIndexPath *foundIP = nil;
        for (NSInteger s = 0; s < sections; s++) {
            NSInteger rows = [tv numberOfRowsInSection:s];
            if (targetFlat < running + rows) {
                foundIP = [NSIndexPath indexPathForRow:(targetFlat - running) inSection:s];
                break;
            }
            running += rows;
        }
        if (!foundIP) return;
        if (foundIP.section >= [tv numberOfSections] || foundIP.row >= [tv numberOfRowsInSection:foundIP.section]) return;

        @try {
            [tv scrollToRowAtIndexPath:foundIP atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
        } @catch (NSException *e) {
            return;
        }

        // Wait one runloop tick after scrolling so iPodUI realizes the cell before selection
        __weak UITableView *weakTV = tv;
        __weak UIViewController *weakRoot = rootVC;
        dispatch_async(dispatch_get_main_queue(), ^{
            UITableView *stv = weakTV;
            UINavigationController *sNav2 = weakNav;
            if (!stv || !stv.window || !sNav2 || sNav2.topViewController != weakRoot) return;
            if (foundIP.section >= [stv numberOfSections] || foundIP.row >= [stv numberOfRowsInSection:foundIP.section]) return;
            @try {
                if ([stv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) {
                    [stv.delegate tableView:stv didSelectRowAtIndexPath:foundIP];
                }
            } @catch (NSException *e) {}
        });
    });
}

// ============================================================================
// Main Apple Music Now Playing Overlay View
// ============================================================================
@interface GlassMusic6View : UIView <UIGestureRecognizerDelegate, UIScrollViewDelegate>
@property (nonatomic, assign) UIViewController *ownerVC;
@property (nonatomic, strong) UIImageView *backdropImageView;
@property (nonatomic, strong) UIView *backdropDimView;
@property (nonatomic, strong) UIView *dockPillView;
@property (nonatomic, strong) UIImageView *dockArtView;
@property (nonatomic, strong) UILabel *dockTitleLabel;
@property (nonatomic, strong) UIImageView *dockPlayView;
@property (nonatomic, strong) UIImageView *dockNextView;
@property (nonatomic, strong) UIImage *cachedDockPlayIcon;
@property (nonatomic, strong) UIImage *cachedDockPauseIcon;
@property (nonatomic, strong) UIView *sheetView;
@property (nonatomic, strong) UIImageView *bgImageView;
@property (nonatomic, strong) CAGradientLayer *scrimLayer;
@property (nonatomic, strong) UIView *artworkShadowView;
@property (nonatomic, strong) UIImageView *artworkImageView;
@property (nonatomic, strong) GlassMarqueeLabel *titleLabel;
@property (nonatomic, strong) GlassMarqueeLabel *artistLabel;
@property (nonatomic, strong) UIButton *repeatButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *sleepBadgeButton;
@property (nonatomic, strong) UIButton *timerButton;
@property (nonatomic, strong) UIButton *lyricsButton;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, strong) UIView *modalOverlayView;
@property (nonatomic, strong) UIView *lyricsContainer;
@property (nonatomic, strong) UIScrollView *lyricsScrollView;
@property (nonatomic, strong) UILabel *lyricsEmptyLabel;
@property (nonatomic, strong) NSArray *lyricLines;
@property (nonatomic, strong) NSMutableArray *lyricLabels;
@property (nonatomic, strong) UISlider *scrubSlider;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) UIView *qualityBadgeView;
@property (nonatomic, strong) UIImageView *qualityBadgeIconView;
@property (nonatomic, strong) UILabel *qualityBadgeLabel;
@property (nonatomic, assign) NSUInteger qualityGeneration;
@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIImageView *spkLowView;
@property (nonatomic, strong) UIImageView *spkHighView;
@property (nonatomic, strong) MPVolumeView *volumeView;
@property (nonatomic, strong) UIPanGestureRecognizer *panDownGesture;
@property (nonatomic, strong) UIImage *cachedPlayIcon;
@property (nonatomic, strong) UIImage *cachedPauseIcon;
@property (nonatomic, strong) UIImage *cachedRepeatOffIcon;
@property (nonatomic, strong) UIImage *cachedRepeatAllOnIcon;
@property (nonatomic, strong) UIImage *cachedRepeatOneOnIcon;
@property (nonatomic, strong) UIImage *cachedShuffleOffIcon;
@property (nonatomic, strong) UIImage *cachedShuffleOnIcon;
@property (nonatomic, strong) UIImage *cachedLyricsOffIcon;
@property (nonatomic, strong) UIImage *cachedLyricsOnIcon;
@property (nonatomic, strong) UIImage *cachedTimerOffIcon;
@property (nonatomic, strong) UIImage *cachedTimerOnIcon;
@property (nonatomic, strong) UIImage *cachedMoreIcon;
@property (nonatomic, strong) NSTimer *progressTimer;
@property (nonatomic, assign) NSTimeInterval currentTimerInterval;
@property (nonatomic, assign) BOOL isLyricsMode;
@property (nonatomic, assign) BOOL isSyncedLRC;
@property (nonatomic, assign) BOOL lyricsLoadedForCurrentItem;
@property (nonatomic, assign) NSInteger activeLyricIndex;
@property (nonatomic, assign) CFAbsoluteTime userLyricsScrollUntil;
@property (nonatomic, assign) BOOL isScrubbing;
@property (nonatomic, assign) BOOL isDraggingDown;
@property (nonatomic, assign) BOOL isDismissing;
@property (nonatomic, assign) BOOL isPresenting;
@property (nonatomic, assign) NSUInteger presentGeneration;
@property (nonatomic, assign) BOOL needsPostPresentRefresh;
@property (nonatomic, assign) BOOL needsPostPresentQuality;
@property (nonatomic, strong) UIImage *pendingBlurredBg;
@property (nonatomic, assign) BOOL didStyleVolume;
@property (nonatomic, assign) BOOL isActiveOnScreen;
@property (nonatomic, assign) NSUInteger blurGeneration;
@property (nonatomic, assign) void *lastAVItemPtr;
- (void)startUpdating;
- (void)stopUpdating;
- (void)resetSheetPosition;
- (void)playPresentFromMiniAnimation;
- (void)playPresentAnimationFromMini:(BOOL)fromMini;
- (void)refreshAllAnimated:(BOOL)animated;
@end

@implementation GlassMusic6View

- (id)initWithFrame:(CGRect)frame owner:(UIViewController *)owner {
    if (frame.size.width < 100.0f) {
        frame = CGRectMake(0.0f, 0.0f, 320.0f, 460.0f);
    }
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassOverlayTag;
        self.ownerVC = owner;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.clipsToBounds = YES;

        // Cache all Now Playing vector icons ONCE statically -> eliminates ~20ms CPU stall on expand!
        static UIImage *sPlay42 = nil, *sPause42 = nil, *sPlay21 = nil, *sPause21 = nil;
        static UIImage *sRepOff = nil, *sRepAll = nil, *sRepOne = nil;
        static UIImage *sShufOff = nil, *sShufOn = nil, *sLyrOff = nil, *sLyrOn = nil;
        static UIImage *sTimerOff = nil, *sTimerOn = nil, *sMore = nil;
        if (!sPlay42) {
            UIColor *iconOffCol = [UIColor colorWithWhite:1.0f alpha:0.88f];
            UIColor *iconOnCol  = [UIColor colorWithWhite:0.08f alpha:1.0f];
            sPlay42  = GMPlayIcon(42.0f);
            sPause42 = GMPauseIcon(42.0f);
            sPlay21  = GMPlayIcon(21.0f);
            sPause21 = GMPauseIcon(21.0f);
            sRepOff  = GMRepeatIcon(NO, iconOffCol);
            sRepAll  = GMRepeatIcon(NO, iconOnCol);
            sRepOne  = GMRepeatIcon(YES, iconOnCol);
            sShufOff = GMShuffleIcon(iconOffCol);
            sShufOn  = GMShuffleIcon(iconOnCol);
            sLyrOff  = GMLyricsIcon(iconOffCol);
            sLyrOn   = GMLyricsIcon(iconOnCol);
            sTimerOff = GMTimerIcon(iconOffCol);
            sTimerOn  = GMTimerIcon(iconOnCol);
            sMore     = GMMoreDotsIcon(iconOffCol);
        }
        self.cachedPlayIcon        = sPlay42;
        self.cachedPauseIcon       = sPause42;
        self.cachedDockPlayIcon    = sPlay21;
        self.cachedDockPauseIcon   = sPause21;
        self.cachedRepeatOffIcon   = sRepOff;
        self.cachedRepeatAllOnIcon = sRepAll;
        self.cachedRepeatOneOnIcon = sRepOne;
        self.cachedShuffleOffIcon  = sShufOff;
        self.cachedShuffleOnIcon   = sShufOn;
        self.cachedLyricsOffIcon   = sLyrOff;
        self.cachedLyricsOnIcon    = sLyrOn;
        self.cachedTimerOffIcon    = sTimerOff;
        self.cachedTimerOnIcon     = sTimerOn;
        self.cachedMoreIcon        = sMore;
        self.activeLyricIndex      = -1;
        self.lyricLabels           = [NSMutableArray array];

        // 0. Real previous Music library screen backdrop (revealed smoothly as sheet slides down!)
        self.backdropImageView = [[UIImageView alloc] initWithFrame:self.bounds];
        self.backdropImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.backdropImageView.clipsToBounds = YES;
        self.backdropImageView.image = gLibraryBackdropImage;
        [self addSubview:self.backdropImageView];

        self.backdropDimView = [[UIView alloc] initWithFrame:self.backdropImageView.bounds];
        self.backdropDimView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.backdropDimView.backgroundColor = [UIColor blackColor];
        self.backdropDimView.alpha = 0.42f;
        self.backdropDimView.userInteractionEnabled = NO;
        [self.backdropImageView addSubview:self.backdropDimView];

        // Pixel-identical live Mini Player dock pill underneath the sheet for seamless morph handoff
        CGRect initDock = CGRectMake(8.0f, MAX(200.0f, frame.size.height - 105.0f), frame.size.width - 16.0f, 50.0f);
        self.dockPillView = [[UIView alloc] initWithFrame:initDock];
        self.dockPillView.backgroundColor = [UIColor colorWithRed:0.11f green:0.11f blue:0.13f alpha:0.97f];
        self.dockPillView.layer.cornerRadius = 13.0f;
        self.dockPillView.layer.borderWidth = 0.5f;
        self.dockPillView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.16f].CGColor;
        self.dockPillView.clipsToBounds = YES;
        self.dockPillView.userInteractionEnabled = NO;
        self.dockPillView.hidden = YES;
        self.dockPillView.alpha = 0.0f;
        [self addSubview:self.dockPillView];

        self.dockArtView = [[UIImageView alloc] initWithFrame:CGRectMake(9.0f, 8.0f, 34.0f, 34.0f)];
        self.dockArtView.contentMode = UIViewContentModeScaleAspectFill;
        self.dockArtView.clipsToBounds = YES;
        self.dockArtView.layer.cornerRadius = 6.0f;
        self.dockArtView.image = GMFallbackArtwork();
        [self.dockPillView addSubview:self.dockArtView];

        self.dockTitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(53.0f, 14.0f, initDock.size.width - 144.0f, 22.0f)];
        self.dockTitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.dockTitleLabel.backgroundColor = [UIColor clearColor];
        self.dockTitleLabel.textColor = [UIColor whiteColor];
        self.dockTitleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
        self.dockTitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.dockPillView addSubview:self.dockTitleLabel];

        self.dockPlayView = [[UIImageView alloc] initWithFrame:CGRectMake(initDock.size.width - 86.0f, 3.0f, 38.0f, 44.0f)];
        self.dockPlayView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        self.dockPlayView.contentMode = UIViewContentModeCenter;
        self.dockPlayView.image = self.cachedDockPlayIcon;
        [self.dockPillView addSubview:self.dockPlayView];

        self.dockNextView = [[UIImageView alloc] initWithFrame:CGRectMake(initDock.size.width - 44.0f, 3.0f, 38.0f, 44.0f)];
        self.dockNextView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        self.dockNextView.contentMode = UIViewContentModeCenter;
        self.dockNextView.image = GMSkipIcon(23.0f, YES);
        [self.dockPillView addSubview:self.dockNextView];

        // Interactive sheet container (morphs smoothly to/from Mini Player pill over library backdrop)
        self.sheetView = [[UIView alloc] initWithFrame:self.bounds];
        self.sheetView.backgroundColor = [UIColor colorWithRed:0.09f green:0.10f blue:0.12f alpha:1.0f];
        self.sheetView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.sheetView.clipsToBounds = YES;
        [self addSubview:self.sheetView];

        // 1. Dynamic blurred album background
        self.bgImageView = [[UIImageView alloc] initWithFrame:self.sheetView.bounds];
        self.bgImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.bgImageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.sheetView addSubview:self.bgImageView];

        // Depth & legibility gradient scrim
        self.scrimLayer = [CAGradientLayer layer];
        self.scrimLayer.frame = self.sheetView.bounds;
        self.scrimLayer.colors = [NSArray arrayWithObjects:
            (id)[UIColor colorWithWhite:0.0f alpha:0.26f].CGColor,
            (id)[UIColor colorWithWhite:0.0f alpha:0.38f].CGColor,
            (id)[UIColor colorWithWhite:0.0f alpha:0.62f].CGColor,
            nil];
        self.scrimLayer.locations = [NSArray arrayWithObjects:
            [NSNumber numberWithFloat:0.0f],
            [NSNumber numberWithFloat:0.55f],
            [NSNumber numberWithFloat:1.0f],
            nil];
        [self.sheetView.layer addSublayer:self.scrimLayer];

        // 2. Top grabber pill (tap OR swipe down to dismiss) + subtle down-chevron button
        UIButton *grabberBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        grabberBtn.frame = CGRectMake((frame.size.width - 76.0f) * 0.5f, 0.0f, 76.0f, 26.0f);
        grabberBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
        [grabberBtn addTarget:self action:@selector(onBackTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:grabberBtn];

        UIView *grabber = [[UIView alloc] initWithFrame:CGRectMake((76.0f - 38.0f) * 0.5f, 8.0f, 38.0f, 4.5f)];
        grabber.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.42f];
        grabber.layer.cornerRadius = 2.25f;
        grabber.userInteractionEnabled = NO;
        [grabberBtn addSubview:grabber];

        UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        backBtn.frame = CGRectMake(6.0f, 2.0f, 38.0f, 34.0f);
        [backBtn setImage:GMBackChevronIcon() forState:UIControlStateNormal];
        [backBtn addTarget:self action:@selector(onBackTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:backBtn];

        // Live Sleep Timer countdown pill (visible only while Sleep Timer is active)
        self.sleepBadgeButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.sleepBadgeButton.frame = CGRectMake(44.0f, 8.0f, 68.0f, 22.0f);
        self.sleepBadgeButton.backgroundColor = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.86f];
        self.sleepBadgeButton.layer.cornerRadius = 11.0f;
        self.sleepBadgeButton.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:11.0f];
        [self.sleepBadgeButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [self.sleepBadgeButton addTarget:self action:@selector(onTimerTapped) forControlEvents:UIControlEventTouchUpInside];
        self.sleepBadgeButton.hidden = YES;
        [self.sheetView addSubview:self.sleepBadgeButton];

        // Top-right Apple Music glass buttons: Lyrics (❝❞), More/Info (•••)
        self.lyricsButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.lyricsButton.frame = CGRectMake(frame.size.width - 74.0f, 5.0f, 28.0f, 28.0f);
        self.lyricsButton.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.16f];
        self.lyricsButton.layer.cornerRadius = 8.0f;
        self.lyricsButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [self.lyricsButton setImage:self.cachedLyricsOffIcon forState:UIControlStateNormal];
        [self.lyricsButton addTarget:self action:@selector(onLyricsTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:self.lyricsButton];

        self.moreButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.moreButton.frame = CGRectMake(frame.size.width - 40.0f, 5.0f, 28.0f, 28.0f);
        self.moreButton.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.16f];
        self.moreButton.layer.cornerRadius = 8.0f;
        self.moreButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [self.moreButton setImage:self.cachedMoreIcon forState:UIControlStateNormal];
        [self.moreButton addTarget:self action:@selector(onMoreTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:self.moreButton];

        // Interactive Apple Music swipe/drag-down gesture
        self.panDownGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanDown:)];
        self.panDownGesture.delegate = self;
        self.panDownGesture.cancelsTouchesInView = YES;
        [self addGestureRecognizer:self.panDownGesture];

        // 3. Floating rounded album artwork with GPU-fast shadowPath (+ tap to toggle lyrics)
        CGFloat artSize = 194.0f;
        self.artworkShadowView = [[UIView alloc] initWithFrame:CGRectMake((frame.size.width - artSize) * 0.5f, 44.0f, artSize, artSize)];
        self.artworkShadowView.backgroundColor = [UIColor clearColor];
        self.artworkShadowView.layer.shadowColor = [UIColor blackColor].CGColor;
        self.artworkShadowView.layer.shadowOpacity = 0.45f;
        self.artworkShadowView.layer.shadowRadius = 14.0f;
        self.artworkShadowView.layer.shadowOffset = CGSizeMake(0.0f, 9.0f);
        self.artworkShadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.artworkShadowView.bounds cornerRadius:11.0f].CGPath;
        [self.sheetView addSubview:self.artworkShadowView];

        UITapGestureRecognizer *artTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onLyricsTapped)];
        [self.artworkShadowView addGestureRecognizer:artTap];

        self.artworkImageView = [[UIImageView alloc] initWithFrame:self.artworkShadowView.bounds];
        self.artworkImageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.artworkImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.artworkImageView.clipsToBounds = YES;
        self.artworkImageView.layer.cornerRadius = 11.0f;
        self.artworkImageView.image = GMFallbackArtwork();
        [self.artworkShadowView addSubview:self.artworkImageView];

        // 3b. Apple Music Offline & Time-Synced Lyrics Area (hidden until toggled)
        self.lyricsContainer = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 90.0f, frame.size.width, 236.0f)];
        self.lyricsContainer.backgroundColor = [UIColor clearColor];
        self.lyricsContainer.clipsToBounds = YES;
        self.lyricsContainer.alpha = 0.0f;
        self.lyricsContainer.hidden = YES;
        [self.sheetView addSubview:self.lyricsContainer];

        self.lyricsScrollView = [[UIScrollView alloc] initWithFrame:self.lyricsContainer.bounds];
        self.lyricsScrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.lyricsScrollView.backgroundColor = [UIColor clearColor];
        self.lyricsScrollView.showsVerticalScrollIndicator = NO;
        self.lyricsScrollView.showsHorizontalScrollIndicator = NO;
        self.lyricsScrollView.alwaysBounceVertical = YES;
        self.lyricsScrollView.delegate = self;
        [self.lyricsContainer addSubview:self.lyricsScrollView];

        self.lyricsEmptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(28.0f, 68.0f, frame.size.width - 56.0f, 90.0f)];
        self.lyricsEmptyLabel.backgroundColor = [UIColor clearColor];
        self.lyricsEmptyLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.65f];
        self.lyricsEmptyLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.5f];
        self.lyricsEmptyLabel.textAlignment = NSTextAlignmentCenter;
        self.lyricsEmptyLabel.numberOfLines = 0;
        self.lyricsEmptyLabel.text = @"Không có lời bài hát\n\nHãy nhúng lời (hoặc LRC) vào file nhạc\nbằng iTunes / 3uTools / Mp3tag";
        self.lyricsEmptyLabel.hidden = YES;
        [self.lyricsContainer addSubview:self.lyricsEmptyLabel];

        // 4. Song Title + Artist (Marquee scrolling for long names)
        self.titleLabel = [[GlassMarqueeLabel alloc] initWithFrame:CGRectMake(24.0f, 248.0f, frame.size.width - 116.0f, 23.0f)];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:18.0f];
        [self.sheetView addSubview:self.titleLabel];

        self.artistLabel = [[GlassMarqueeLabel alloc] initWithFrame:CGRectMake(24.0f, 271.0f, frame.size.width - 116.0f, 20.0f)];
        self.artistLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.66f];
        self.artistLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:15.0f];
        self.artistLabel.userInteractionEnabled = NO;
        [self.sheetView addSubview:self.artistLabel];

        self.repeatButton = [self makeCircleBadgeButtonWithFrame:CGRectMake(frame.size.width - 86.0f, 254.0f, 29.0f, 29.0f)
                                                           image:self.cachedRepeatOffIcon
                                                          action:@selector(onRepeatTapped)];
        [self.sheetView addSubview:self.repeatButton];

        self.shuffleButton = [self makeCircleBadgeButtonWithFrame:CGRectMake(frame.size.width - 51.0f, 254.0f, 29.0f, 29.0f)
                                                            image:self.cachedShuffleOffIcon
                                                           action:@selector(onShuffleTapped)];
        [self.sheetView addSubview:self.shuffleButton];

        // 5. Always-visible thin translucent Scrub Bar + Time Labels
        UIImage *minTrack = GMTrackPillImage(4.0f, [UIColor colorWithWhite:1.0f alpha:0.88f]);
        UIImage *maxTrack = GMTrackPillImage(4.0f, [UIColor colorWithWhite:1.0f alpha:0.26f]);
        UIImage *thumbNorm = GMThumbDotImage(9.0f, [UIColor whiteColor]);
        UIImage *thumbHigh = GMThumbDotImage(14.0f, [UIColor whiteColor]);

        self.scrubSlider = [[UISlider alloc] initWithFrame:CGRectMake(24.0f, 299.0f, frame.size.width - 48.0f, 24.0f)];
        [self.scrubSlider setMinimumTrackImage:minTrack forState:UIControlStateNormal];
        [self.scrubSlider setMaximumTrackImage:maxTrack forState:UIControlStateNormal];
        [self.scrubSlider setThumbImage:thumbNorm forState:UIControlStateNormal];
        [self.scrubSlider setThumbImage:thumbHigh forState:UIControlStateHighlighted];
        [self.scrubSlider addTarget:self action:@selector(onScrubDown) forControlEvents:UIControlEventTouchDown];
        [self.scrubSlider addTarget:self action:@selector(onScrubChanged) forControlEvents:UIControlEventValueChanged];
        [self.scrubSlider addTarget:self action:@selector(onScrubUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        [self.sheetView addSubview:self.scrubSlider];

        self.elapsedLabel = [[UILabel alloc] initWithFrame:CGRectMake(24.0f, 321.0f, 56.0f, 15.0f)];
        self.elapsedLabel.backgroundColor = [UIColor clearColor];
        self.elapsedLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.55f];
        self.elapsedLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:11.0f];
        self.elapsedLabel.text = @"0:00";
        [self.sheetView addSubview:self.elapsedLabel];

        self.remainingLabel = [[UILabel alloc] initWithFrame:CGRectMake(frame.size.width - 80.0f, 321.0f, 56.0f, 15.0f)];
        self.remainingLabel.backgroundColor = [UIColor clearColor];
        self.remainingLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.55f];
        self.remainingLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:11.0f];
        self.remainingLabel.textAlignment = NSTextAlignmentRight;
        self.remainingLabel.text = @"-0:00";
        [self.sheetView addSubview:self.remainingLabel];

        // Apple Music iOS 18 Audio Quality Badge (display-only, centered between elapsed & remaining time)
        self.qualityBadgeView = [[UIView alloc] initWithFrame:CGRectMake(floorf((float)((frame.size.width - 88.0f) * 0.5f)), 320.0f, 88.0f, 17.0f)];
        self.qualityBadgeView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.13f];
        self.qualityBadgeView.layer.cornerRadius = 4.0f;
        self.qualityBadgeView.clipsToBounds = YES;
        self.qualityBadgeView.userInteractionEnabled = NO;
        self.qualityBadgeView.hidden = YES;
        [self.sheetView addSubview:self.qualityBadgeView];

        self.qualityBadgeIconView = [[UIImageView alloc] initWithFrame:CGRectMake(6.0f, 3.0f, 11.0f, 11.0f)];
        self.qualityBadgeIconView.contentMode = UIViewContentModeScaleAspectFit;
        [self.qualityBadgeView addSubview:self.qualityBadgeIconView];

        self.qualityBadgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(20.0f, 0.0f, 62.0f, 17.0f)];
        self.qualityBadgeLabel.backgroundColor = [UIColor clearColor];
        self.qualityBadgeLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.86f];
        self.qualityBadgeLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:9.5f];
        if (!self.qualityBadgeLabel.font) self.qualityBadgeLabel.font = [UIFont boldSystemFontOfSize:9.5f];
        self.qualityBadgeLabel.textAlignment = NSTextAlignmentLeft;
        [self.qualityBadgeView addSubview:self.qualityBadgeLabel];

        // 6. Crisp Pure-White Transport Controls (Prev / Play-Pause / Next)
        CGFloat ctrlY = 346.0f;
        CGFloat cx = frame.size.width * 0.5f;

        self.prevButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.prevButton.frame = CGRectMake(cx - 108.0f, ctrlY + 6.0f, 44.0f, 36.0f);
        [self.prevButton setImage:GMSkipIcon(34.0f, NO) forState:UIControlStateNormal];
        [self.prevButton addTarget:self action:@selector(onPrevTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:self.prevButton];

        self.playPauseButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.playPauseButton.frame = CGRectMake(cx - 26.0f, ctrlY, 52.0f, 48.0f);
        [self.playPauseButton setImage:self.cachedPlayIcon forState:UIControlStateNormal];
        [self.playPauseButton addTarget:self action:@selector(onPlayPauseTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:self.playPauseButton];

        self.nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.nextButton.frame = CGRectMake(cx + 64.0f, ctrlY + 6.0f, 44.0f, 36.0f);
        [self.nextButton setImage:GMSkipIcon(34.0f, YES) forState:UIControlStateNormal];
        [self.nextButton addTarget:self action:@selector(onNextTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.sheetView addSubview:self.nextButton];

        // 7. Thin Translucent Hardware Volume Bar + Speaker Icons (pixel-aligned)
        CGFloat volY = 414.0f;
        self.spkLowView = [[UIImageView alloc] initWithFrame:CGRectMake(24.0f, volY + 1.5f, 16.0f, 16.0f)];
        self.spkLowView.image = GMSpeakerIcon(NO);
        [self.sheetView addSubview:self.spkLowView];

        self.spkHighView = [[UIImageView alloc] initWithFrame:CGRectMake(frame.size.width - 40.0f, volY + 1.5f, 16.0f, 16.0f)];
        self.spkHighView.image = GMSpeakerIcon(YES);
        [self.sheetView addSubview:self.spkHighView];

        self.volumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(46.0f, volY + 1.0f, frame.size.width - 92.0f, 24.0f)];
        self.volumeView.showsRouteButton = NO;
        [self styleVolumeSlider];
        [self.sheetView addSubview:self.volumeView];

        // Observe DIRECT IN-PROCESS MPAVController notifications (ZERO IPC deadlock!)
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onMusicNotification:)
                   name:@"MPAVControllerItemChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onMusicNotification:)
                   name:@"MPAVControllerPlaybackStateChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onMusicNotification:)
                   name:@"MPAVControllerRepeatTypeChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onMusicNotification:)
                   name:@"MPAVControllerShuffleTypeChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onAppDidEnterBackground)
                   name:UIApplicationDidEnterBackgroundNotification object:nil];
        [nc addObserver:self selector:@selector(onAppDidEnterBackground)
                   name:UIApplicationWillResignActiveNotification object:nil];
        [nc addObserver:self selector:@selector(onAppWillEnterForeground)
                   name:UIApplicationWillEnterForegroundNotification object:nil];
        [nc addObserver:self selector:@selector(onAppWillEnterForeground)
                   name:UIApplicationDidBecomeActiveNotification object:nil];
        [nc addObserver:self selector:@selector(updateSleepTimerUI)
                   name:kGMSleepTimerChangedNotification object:nil];
        [self updateSleepTimerUI];
    }
    return self;
}

- (UIButton *)makeCircleBadgeButtonWithFrame:(CGRect)rect image:(UIImage *)img action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = rect;
    btn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.16f];
    btn.layer.cornerRadius = rect.size.height * 0.5f;
    [btn setImage:img forState:UIControlStateNormal];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)styleVolumeSlider {
    if (self.didStyleVolume) return;
    for (UIView *sub in self.volumeView.subviews) {
        if ([sub isKindOfClass:[UISlider class]]) {
            UISlider *sl = (UISlider *)sub;
            [sl setMinimumTrackImage:GMTrackPillImage(4.0f, [UIColor colorWithWhite:1.0f alpha:0.88f]) forState:UIControlStateNormal];
            [sl setMaximumTrackImage:GMTrackPillImage(4.0f, [UIColor colorWithWhite:1.0f alpha:0.26f]) forState:UIControlStateNormal];
            // iOS 6 MPVolumeSlider draws thumb +2.5pt lower than track center; -2.5pt shift aligns pixel-perfectly
            [sl setThumbImage:GMThumbDotImageWithOffset(9.0f, [UIColor whiteColor], -2.5f) forState:UIControlStateNormal];
            [sl setThumbImage:GMThumbDotImageWithOffset(13.0f, [UIColor whiteColor], -2.5f) forState:UIControlStateHighlighted];
            self.didStyleVolume = YES;
        }
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGRectEqualToRect(self.backdropImageView.bounds, self.bounds)) {
        self.backdropImageView.bounds = self.bounds;
    }
    CGPoint mid = CGPointMake(self.bounds.size.width * 0.5f, self.bounds.size.height * 0.5f);
    if (!CGPointEqualToPoint(self.backdropImageView.center, mid)) {
        self.backdropImageView.center = mid;
    }
    if (!self.isDraggingDown && !self.isDismissing && !self.isPresenting && CGAffineTransformIsIdentity(self.sheetView.transform)) {
        if (!CGRectEqualToRect(self.sheetView.frame, self.bounds)) {
            self.sheetView.frame = self.bounds;
        }
    }
    if (!CGRectEqualToRect(self.scrimLayer.frame, self.sheetView.bounds)) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        self.scrimLayer.frame = self.sheetView.bounds;
        [CATransaction commit];
    }
    if (!self.didStyleVolume) {
        [self styleVolumeSlider];
    }
}

- (CGRect)resolvedDockPillRect {
    if (gLastMiniBarRect.size.width > 100.0f && gLastMiniBarRect.size.height >= 40.0f) {
        return gLastMiniBarRect;
    }
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 100.0f) w = 320.0f;
    if (h < 100.0f) h = 460.0f;
    return CGRectMake(8.0f, h - 49.0f - 50.0f - 6.0f, w - 16.0f, 50.0f);
}

- (void)syncDockPillWithCurrentSong {
    CGRect df = [self resolvedDockPillRect];
    if (!CGRectEqualToRect(self.dockPillView.frame, df)) {
        self.dockPillView.frame = df;
    }
    self.dockArtView.image = self.artworkImageView.image ? self.artworkImageView.image : GMFallbackArtwork();
    self.dockTitleLabel.text = self.titleLabel.text;
    MPAVController *player = GMGetPlayer(self.ownerVC);
    BOOL playing = (player && [player respondsToSelector:@selector(isPlaying)] && [player isPlaying]);
    self.dockPlayView.image = playing ? self.cachedDockPauseIcon : self.cachedDockPlayIcon;
}

- (void)resetSheetPosition {
    self.isDraggingDown = NO;
    self.isDismissing = NO;
    self.isPresenting = NO;
    self.backgroundColor = [UIColor blackColor];
    self.backdropImageView.image = gLibraryBackdropImage;
    self.backdropImageView.transform = CGAffineTransformMakeScale(0.94f, 0.94f);
    self.backdropImageView.layer.cornerRadius = 0.0f;
    self.backdropDimView.alpha = 0.42f;
    self.dockPillView.hidden = YES;
    self.dockPillView.alpha = 0.0f;
    self.sheetView.layer.shouldRasterize = NO;
    self.sheetView.transform = CGAffineTransformIdentity;
    self.sheetView.alpha = 1.0f;
    self.sheetView.layer.cornerRadius = 0.0f;
}

- (void)playPresentFromMiniAnimation {
    [self playPresentAnimationFromMini:YES];
}

- (void)playPresentAnimationFromMini:(BOOL)fromMini {
    self.isDraggingDown = NO;
    self.isDismissing = NO;
    self.isPresenting = YES;
    self.presentGeneration += 1;
    NSUInteger gen = self.presentGeneration;

    self.backgroundColor = [UIColor blackColor];
    self.backdropImageView.image = gLibraryBackdropImage;
    self.backdropImageView.layer.cornerRadius = 0.0f;
    self.backdropImageView.transform = CGAffineTransformIdentity;
    self.backdropDimView.alpha = 0.0f;

    CGFloat h = (self.bounds.size.height > 100.0f) ? self.bounds.size.height : 460.0f;

    if (fromMini) {
        [self syncDockPillWithCurrentSong];
        self.dockPillView.hidden = NO;
        self.dockPillView.alpha = 1.0f;
    } else {
        self.dockPillView.hidden = YES;
        self.dockPillView.alpha = 0.0f;
    }

    // Bake sheetView ONCE into a 1:1 GPU texture while all subview updates are frozen -> locked 60 FPS!
    self.sheetView.layer.cornerRadius = 18.0f;
    self.sheetView.layer.rasterizationScale = 1.0f;
    self.sheetView.layer.shouldRasterize = YES;
    if (fromMini) {
        self.sheetView.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.96f, 0.96f),
                                                           CGAffineTransformMakeTranslation(0.0f, h * 0.72f));
        self.sheetView.alpha = 0.85f;
    } else {
        self.sheetView.transform = CGAffineTransformMakeTranslation(0.0f, h);
        self.sheetView.alpha = 1.0f;
    }

    // Wait 1 vsync (16ms) so UIKit finishes push/layout & GPU uploads the baked texture BEFORE frame 1!
    __weak GlassMusic6View *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        GlassMusic6View *ss = weakSelf;
        if (!ss || ss.presentGeneration != gen || !ss.isPresenting || ss.isDraggingDown || ss.isDismissing) return;

        BOOL prevEnabled = [UIView areAnimationsEnabled];
        [UIView setAnimationsEnabled:YES];
        [CATransaction begin];
        [CATransaction setAnimationTimingFunction:
            [CAMediaTimingFunction functionWithControlPoints:0.22f :1.00f :0.36f :1.00f]];
        [UIView animateWithDuration:0.42
                              delay:0.0
                            options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                         animations:^{
            ss.sheetView.transform = CGAffineTransformIdentity;
            ss.sheetView.alpha = 1.0f;
            ss.dockPillView.alpha = 0.0f;
            ss.backdropImageView.transform = CGAffineTransformMakeScale(0.94f, 0.94f);
            ss.backdropDimView.alpha = 0.42f;
        } completion:^(BOOL finished) {
            GlassMusic6View *ss2 = weakSelf;
            if (!ss2) return;
            ss2.isPresenting = NO;
            if (!ss2.isDraggingDown && !ss2.isDismissing) {
                ss2.sheetView.layer.shouldRasterize = NO;
                ss2.sheetView.layer.cornerRadius = 0.0f;
                ss2.dockPillView.hidden = YES;
            }
            if (ss2.pendingBlurredBg) {
                UIImage *blurImg = ss2.pendingBlurredBg;
                ss2.pendingBlurredBg = nil;
                [UIView transitionWithView:ss2.bgImageView duration:0.26 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                    ss2.bgImageView.image = blurImg;
                } completion:nil];
            }
            BOOL doRefresh = ss2.needsPostPresentRefresh;
            BOOL doQuality = ss2.needsPostPresentQuality;
            ss2.needsPostPresentRefresh = NO;
            ss2.needsPostPresentQuality = NO;
            if (doRefresh) {
                [ss2 refreshAllAnimated:NO];
            } else if (doQuality) {
                MPAVController *p = GMGetPlayer(ss2.ownerVC);
                MPAVItem *av = (p && [p respondsToSelector:@selector(currentItem)]) ? [p currentItem] : nil;
                MPMediaItem *m = (av && [av respondsToSelector:@selector(mediaItem)]) ? [av mediaItem] : nil;
                [ss2 updateAudioQualityForAVItem:av mediaItem:m];
            }
            [ss2.titleLabel restartMarqueeIfNeeded];
            [ss2.artistLabel restartMarqueeIfNeeded];
            [ss2 startTimerIfPlaying];
        }];
        [CATransaction commit];
        [UIView setAnimationsEnabled:prevEnabled];
    });
}

- (void)willMoveToSuperview:(UIView *)newSuperview {
    [super willMoveToSuperview:newSuperview];
    if (!newSuperview) {
        [self stopUpdating];
    }
}

- (void)dealloc {
    self.panDownGesture.delegate = nil;
    self.lyricsScrollView.delegate = nil;
    [self stopUpdating];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (double)currentDurationForItem:(MPAVItem *)avItem {
    if (!avItem) return 0.0;
    if ([avItem respondsToSelector:@selector(mediaItem)]) {
        MPMediaItem *mi = [avItem mediaItem];
        if (mi) {
            double d = [[mi valueForProperty:MPMediaItemPropertyPlaybackDuration] doubleValue];
            if (d > 0.0) return d;
        }
    }
    if ([avItem respondsToSelector:@selector(durationFromExternalMetadata)]) {
        double d = [avItem durationFromExternalMetadata];
        if (d > 0.0) return d;
    }
    if ([avItem respondsToSelector:@selector(duration)]) {
        double d = [avItem duration];
        if (d > 0.0) return d;
    }
    return 0.0;
}

- (void)startTimerIfPlaying {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    BOOL playing = (player && [player respondsToSelector:@selector(isPlaying)] && [player isPlaying]);
    NSTimeInterval desiredInterval = (self.isLyricsMode && self.isSyncedLRC) ? 0.25 : 1.0;

    if (self.isActiveOnScreen && playing) {
        if (!self.progressTimer || fabs(self.currentTimerInterval - desiredInterval) > 0.05) {
            if (self.progressTimer) {
                [self.progressTimer invalidate];
                self.progressTimer = nil;
            }
            self.currentTimerInterval = desiredInterval;
            self.progressTimer = [NSTimer scheduledTimerWithTimeInterval:desiredInterval
                                                                  target:self
                                                                selector:@selector(updateProgress)
                                                                userInfo:nil
                                                                 repeats:YES];
        }
    } else {
        if (self.progressTimer) {
            [self.progressTimer invalidate];
            self.progressTimer = nil;
        }
        self.currentTimerInterval = 0.0;
    }
}

- (void)startUpdating {
    self.isActiveOnScreen = YES;
    [self refreshAllAnimated:NO];
    [self updateSleepTimerUI];
    if (!self.isPresenting) {
        [self.titleLabel restartMarqueeIfNeeded];
        [self.artistLabel restartMarqueeIfNeeded];
        [self startTimerIfPlaying];
    }
}

- (void)stopUpdating {
    self.isActiveOnScreen = NO;
    if (self.progressTimer) {
        [self.progressTimer invalidate];
        self.progressTimer = nil;
    }
    self.currentTimerInterval = 0.0;
}

- (void)onAppDidEnterBackground {
    GMSetNowPlayingVisible(NO);
    if (self.progressTimer) {
        [self.progressTimer invalidate];
        self.progressTimer = nil;
    }
    self.currentTimerInterval = 0.0;
}

- (void)onAppWillEnterForeground {
    if (self.isActiveOnScreen) {
        GMSetNowPlayingVisible(YES);
        [self refreshAllAnimated:NO];
        [self startTimerIfPlaying];
    }
}

- (void)onMusicNotification:(NSNotification *)note {
    if (!self.isActiveOnScreen) return;
    if (self.isPresenting) {
        self.needsPostPresentRefresh = YES;
        return;
    }
    [self refreshAllAnimated:YES];
    [self startTimerIfPlaying];
}

- (void)refreshAllAnimated:(BOOL)animated {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    MPMediaItem *mi = (avItem && [avItem respondsToSelector:@selector(mediaItem)]) ? [avItem mediaItem] : nil;

    NSString *title = mi ? [mi valueForProperty:MPMediaItemPropertyTitle] : nil;
    if (title.length == 0 && avItem && [avItem respondsToSelector:@selector(mainTitle)]) {
        title = [avItem mainTitle];
    }
    NSString *artist = mi ? [mi valueForProperty:MPMediaItemPropertyArtist] : nil;
    if (artist.length == 0 && avItem && [avItem respondsToSelector:@selector(artist)]) {
        artist = [avItem artist];
    }
    self.titleLabel.text = (title.length > 0) ? title : @"Not Playing";
    self.artistLabel.text = (artist.length > 0) ? artist : @"";

    // Update artwork & compute blurred color background (reuse pre-warmed cache for 0ms expand!)
    void *itemPtr = (__bridge void *)avItem;
    if (itemPtr != self.lastAVItemPtr || self.bgImageView.image == nil) {
        self.lastAVItemPtr = itemPtr;
        [self updateAudioQualityForAVItem:avItem mediaItem:mi];
        self.lyricsLoadedForCurrentItem = NO;
        if (self.isLyricsMode) {
            [self loadLyricsForCurrentItem];
        }

        UIImage *artImg = nil;
        UIImage *prewarmedBlur = nil;
        if (itemPtr != NULL && itemPtr == gCachedNPItemPtr && gCachedNPArtwork != nil) {
            artImg = gCachedNPArtwork;
            prewarmedBlur = gCachedNPBlur;
        } else {
            if (mi) {
                MPMediaItemArtwork *artwork = [mi valueForProperty:MPMediaItemPropertyArtwork];
                artImg = [artwork imageWithSize:CGSizeMake(220.0f, 220.0f)];
            }
            if (!artImg && avItem && [avItem respondsToSelector:@selector(artworkImageData)]) {
                NSData *data = [avItem artworkImageData];
                if (data.length > 0) artImg = [UIImage imageWithData:data];
            }
            if (!artImg) artImg = GMFallbackArtwork();
            gCachedNPItemPtr = itemPtr;
            gCachedNPArtwork = artImg;
            gCachedNPBlur = nil;
        }

        if (animated) {
            [UIView transitionWithView:self.artworkImageView duration:0.28 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                self.artworkImageView.image = artImg;
            } completion:nil];
        } else {
            self.artworkImageView.image = artImg;
        }

        if (prewarmedBlur) {
            // Instant 0ms blurred backdrop ready BEFORE expand animation starts!
            self.pendingBlurredBg = nil;
            self.bgImageView.image = prewarmedBlur;
        } else {
            self.blurGeneration += 1;
            NSUInteger gen = self.blurGeneration;
            __weak GlassMusic6View *weakSelf = self;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                UIImage *blurred = GMBlurredBackgroundImage(artImg);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (gCachedNPItemPtr == itemPtr && blurred) {
                        gCachedNPBlur = blurred;
                    }
                    GlassMusic6View *strongSelf = weakSelf;
                    if (!strongSelf || strongSelf.blurGeneration != gen) return;
                    if (strongSelf.isPresenting) {
                        // Hold until slide-up completes so rasterized sheetView is never re-baked mid-flight!
                        strongSelf.pendingBlurredBg = blurred;
                        return;
                    }
                    if (animated) {
                        [UIView transitionWithView:strongSelf.bgImageView duration:0.40 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                            strongSelf.bgImageView.image = blurred;
                        } completion:nil];
                    } else {
                        strongSelf.bgImageView.image = blurred;
                    }
                });
            });
        }
    }

    // Play/Pause glyph & artwork scale
    BOOL playing = (player && [player respondsToSelector:@selector(isPlaying)] && [player isPlaying]);
    [self.playPauseButton setImage:(playing ? self.cachedPauseIcon : self.cachedPlayIcon) forState:UIControlStateNormal];

    CGAffineTransform targetTransform = (self.isLyricsMode || playing) ? CGAffineTransformIdentity : CGAffineTransformMakeScale(0.90f, 0.90f);
    if (animated) {
        [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            self.artworkShadowView.transform = targetTransform;
        } completion:nil];
    } else {
        self.artworkShadowView.transform = targetTransform;
    }

    // Repeat (0=None, 1=One, 2=All) & Shuffle (0=Off, 1=Songs) — crisp vector icons
    NSUInteger rep = (player && [player respondsToSelector:@selector(repeatType)]) ? [player repeatType] : 0;
    BOOL repOn = (rep == 1 || rep == 2);
    UIImage *repImg = (rep == 1) ? self.cachedRepeatOneOnIcon : (rep == 2 ? self.cachedRepeatAllOnIcon : self.cachedRepeatOffIcon);
    [self.repeatButton setImage:repImg forState:UIControlStateNormal];
    self.repeatButton.backgroundColor = repOn ? [UIColor colorWithWhite:1.0f alpha:0.94f] : [UIColor colorWithWhite:1.0f alpha:0.16f];

    NSUInteger shuf = (player && [player respondsToSelector:@selector(shuffleType)]) ? [player shuffleType] : 0;
    BOOL shufOn = (shuf != 0);
    [self.shuffleButton setImage:(shufOn ? self.cachedShuffleOnIcon : self.cachedShuffleOffIcon) forState:UIControlStateNormal];
    self.shuffleButton.backgroundColor = shufOn ? [UIColor colorWithWhite:1.0f alpha:0.94f] : [UIColor colorWithWhite:1.0f alpha:0.16f];

    [self updateProgress];
}

- (void)updateProgress {
    if (self.isScrubbing) return;
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    double duration = [self currentDurationForItem:avItem];
    double current = (player && [player respondsToSelector:@selector(currentTime)]) ? [player currentTime] : 0.0;
    if (duration <= 0.0) {
        self.scrubSlider.value = 0.0f;
        self.elapsedLabel.text = @"0:00";
        self.remainingLabel.text = @"-0:00";
        return;
    }
    if (current < 0.0) current = 0.0;
    if (current > duration) current = duration;
    self.scrubSlider.value = (float)(current / duration);
    self.elapsedLabel.text = GMFormatTime(current, NO);
    self.remainingLabel.text = GMFormatTime(duration - current, YES);

    if (self.isLyricsMode && self.isSyncedLRC) {
        [self syncLyricsToTime:current animated:YES];
    }
}

#pragma mark - Apple Music iOS 18 Audio Quality Badge & Spec Sheet

static NSMutableDictionary *gGMAudioQualityCache = nil;

static UIImage *GMLosslessWaveIcon(CGFloat side, UIColor *tint) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (ctx) {
        CGFloat s = side / 14.0f;
        CGContextScaleCTM(ctx, s, s);
        [(tint ? tint : [UIColor whiteColor]) setFill];
        // Iconic symmetric 5-bar lossless audio waveform
        CGFloat xs[5] = { 1.2f, 3.8f, 6.4f, 9.0f, 11.6f };
        CGFloat hs[5] = { 4.4f, 8.6f, 11.8f, 8.6f, 4.4f };
        CGFloat bw = 1.45f;
        for (int i = 0; i < 5; i++) {
            CGFloat y = (14.0f - hs[i]) * 0.5f;
            UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(xs[i], y, bw, hs[i]) cornerRadius:bw * 0.5f];
            [p fill];
        }
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static NSDictionary *GMBuildAudioQualityDict(NSString *extUpper,
                                             UInt32 formatID,
                                             UInt32 formatFlags,
                                             double sampleRate,
                                             NSInteger bitDepth,
                                             NSInteger bitrateKbps) {
    NSString *codecShort = @"";
    BOOL isLossless = NO;

    if (formatID == kAudioFormatAppleLossless) {
        codecShort = @"ALAC";
        isLossless = YES;
        if (bitDepth <= 0) {
            if (formatFlags == 1) bitDepth = 16;
            else if (formatFlags == 2) bitDepth = 20;
            else if (formatFlags == 3) bitDepth = 24;
            else if (formatFlags == 4) bitDepth = 32;
            else bitDepth = 16;
        }
    } else if (formatID == kAudioFormatLinearPCM) {
        BOOL isAiff = (extUpper && ([extUpper isEqualToString:@"AIF"] || [extUpper isEqualToString:@"AIFF"]));
        codecShort = isAiff ? @"AIFF" : @"WAV";
        isLossless = YES;
        if (bitDepth <= 0) bitDepth = 16;
    } else if (formatID == 0x666C6163) { // 'flac'
        codecShort = @"FLAC";
        isLossless = YES;
        if (bitDepth <= 0) bitDepth = 16;
    } else if (formatID == kAudioFormatMPEG4AAC || formatID == kAudioFormatMPEG4AAC_HE ||
               formatID == kAudioFormatMPEG4AAC_HE_V2 || formatID == kAudioFormatMPEG4AAC_LD) {
        codecShort = @"AAC";
    } else if (formatID == kAudioFormatMPEGLayer3) {
        codecShort = @"MP3";
    } else if (extUpper.length > 0) {
        if ([extUpper isEqualToString:@"WAV"] || [extUpper isEqualToString:@"AIFF"] ||
            [extUpper isEqualToString:@"AIF"] || [extUpper isEqualToString:@"FLAC"]) {
            codecShort = extUpper;
            isLossless = YES;
            if (bitDepth <= 0) bitDepth = 16;
        } else if ([extUpper isEqualToString:@"M4A"] || [extUpper isEqualToString:@"AAC"]) {
            if (bitrateKbps >= 650) {
                codecShort = @"ALAC";
                isLossless = YES;
                if (bitDepth <= 0) bitDepth = 16;
            } else {
                codecShort = @"AAC";
            }
        } else if ([extUpper isEqualToString:@"MP3"]) {
            codecShort = @"MP3";
        } else {
            codecShort = extUpper;
        }
    }

    if (codecShort.length == 0 && bitrateKbps <= 0 && sampleRate <= 0.0) {
        return nil;
    }
    if (codecShort.length == 0) {
        codecShort = @"Audio";
    }

    BOOL isHiRes = (isLossless && (sampleRate > 48000.0 || bitDepth >= 24));
    NSString *badgeText = @"";

    if (isHiRes) {
        badgeText = @"Hi-Res Lossless";
    } else if (isLossless) {
        badgeText = @"Lossless";
    } else if (bitrateKbps > 0) {
        badgeText = [NSString stringWithFormat:@"%@ · %ld kbps", codecShort, (long)bitrateKbps];
    } else {
        badgeText = codecShort;
    }

    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:badgeText forKey:@"badge"];
    [d setObject:[NSNumber numberWithBool:isLossless] forKey:@"isLossless"];
    [d setObject:[NSNumber numberWithBool:isHiRes] forKey:@"isHiRes"];
    return d;
}

- (void)layoutQualityBadgeForWidth:(CGFloat)w y:(CGFloat)y {
    if (!self.qualityBadgeView || self.qualityBadgeView.hidden) return;
    NSString *txt = self.qualityBadgeLabel.text ? self.qualityBadgeLabel.text : @"";
    CGSize tSize = [txt sizeWithFont:self.qualityBadgeLabel.font];
    CGFloat maxW = MAX(72.0f, w - 168.0f); // Safely clears 0:00 (left) and -3:45 (right)
    CGFloat badgeW = MIN(maxW, MAX(60.0f, ceilf((float)tSize.width) + 27.0f));
    self.qualityBadgeView.frame = CGRectMake(floorf((float)((w - badgeW) * 0.5f)), y, badgeW, 17.0f);
    self.qualityBadgeIconView.frame = CGRectMake(6.0f, 3.0f, 11.0f, 11.0f);
    self.qualityBadgeLabel.frame = CGRectMake(20.0f, 0.0f, badgeW - 25.0f, 17.0f);
}

- (void)applyAudioQualityInfo:(NSDictionary *)info {
    if (!info) {
        self.qualityBadgeView.hidden = YES;
        return;
    }
    NSString *badge = [info objectForKey:@"badge"];
    if (![badge isKindOfClass:[NSString class]] || badge.length == 0) {
        self.qualityBadgeView.hidden = YES;
        return;
    }
    BOOL isHiRes = [[info objectForKey:@"isHiRes"] boolValue];
    BOOL isLossless = [[info objectForKey:@"isLossless"] boolValue];
    UIColor *accent = isHiRes
        ? [UIColor colorWithRed:1.0f green:0.84f blue:0.25f alpha:0.95f]
        : [UIColor colorWithWhite:1.0f alpha:(isLossless ? 0.94f : 0.80f)];

    self.qualityBadgeIconView.image = GMLosslessWaveIcon(11.0f, accent);
    self.qualityBadgeLabel.text = badge;
    self.qualityBadgeLabel.textColor = accent;
    self.qualityBadgeView.backgroundColor = isHiRes
        ? [UIColor colorWithRed:1.0f green:0.82f blue:0.18f alpha:0.18f]
        : [UIColor colorWithWhite:1.0f alpha:(isLossless ? 0.16f : 0.12f)];
    self.qualityBadgeView.hidden = NO;

    CGFloat w = self.sheetView.bounds.size.width;
    if (w < 100.0f) w = 320.0f;
    [self layoutQualityBadgeForWidth:w y:(self.isLyricsMode ? 350.0f : 320.0f)];
}

- (void)updateAudioQualityForAVItem:(MPAVItem *)avItem mediaItem:(MPMediaItem *)mi {
    self.qualityGeneration += 1;
    NSUInteger gen = self.qualityGeneration;

    if (!mi && !avItem) {
        [self applyAudioQualityInfo:nil];
        return;
    }

    NSURL *assetURL = mi ? [mi valueForProperty:MPMediaItemPropertyAssetURL] : nil;
    NSString *extUpper = assetURL ? [[assetURL pathExtension] uppercaseString] : @"";
    NSNumber *pidObj = mi ? [mi valueForProperty:MPMediaItemPropertyPersistentID] : nil;
    NSString *cacheKey = assetURL.absoluteString.length > 0 ? assetURL.absoluteString : (pidObj ? [pidObj stringValue] : nil);

    if (!gGMAudioQualityCache) gGMAudioQualityCache = [NSMutableDictionary dictionary];
    if (cacheKey.length > 0) {
        NSDictionary *cached = [gGMAudioQualityCache objectForKey:cacheKey];
        if (cached) {
            [self applyAudioQualityInfo:cached];
            return;
        }
    }

    // Fast 0ms initial estimate from MPMediaItem KVC properties
    NSInteger initKbps = 0;
    double initSR = 0.0;
    uint32_t fileSize = 0;
    double duration = [self currentDurationForItem:avItem];
    if (mi) {
        @try {
            id brObj = [mi valueForProperty:@"bitRate"];
            if ([brObj respondsToSelector:@selector(integerValue)]) initKbps = [brObj integerValue];
            if (initKbps > 10000) initKbps = initKbps / 1000;
        } @catch (NSException *e) {}
        @try {
            id srObj = [mi valueForProperty:@"sampleRate"];
            if ([srObj respondsToSelector:@selector(doubleValue)]) initSR = [srObj doubleValue];
        } @catch (NSException *e) {}
        @try {
            id szObj = [mi valueForProperty:@"fileSize"];
            if ([szObj respondsToSelector:@selector(unsignedIntValue)]) fileSize = [szObj unsignedIntValue];
        } @catch (NSException *e) {}
        if (initKbps <= 0 && fileSize > 0 && duration > 1.0) {
            initKbps = (NSInteger)floor(((double)fileSize * 8.0) / (duration * 1000.0) + 0.5);
        }
    }

    NSDictionary *quickInfo = GMBuildAudioQualityDict(extUpper, 0, 0, initSR, 0, initKbps);
    [self applyAudioQualityInfo:quickInfo];

    if (!assetURL) {
        if (cacheKey.length > 0 && quickInfo) [gGMAudioQualityCache setObject:quickInfo forKey:cacheKey];
        return;
    }

    if (self.isPresenting) {
        // Defer AVURLAsset disk inspection until slide-up finishes to avoid I/O & FBO invalidation during animation
        self.needsPostPresentQuality = YES;
        return;
    }

    // Background exact AVURLAsset + CMAudioFormatDescription inspection (zero UI stutter!)
    __weak GlassMusic6View *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        UInt32 fmtID = 0;
        UInt32 fmtFlags = 0;
        double sr = initSR;
        NSInteger bits = 0;
        NSInteger kbps = initKbps;
        uint32_t sz = fileSize;

        @autoreleasepool {
            if (sz == 0 && [assetURL isFileURL]) {
                NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:assetURL.path error:nil];
                if (attrs) {
                    NSNumber *fsNum = [attrs objectForKey:NSFileSize];
                    if ([fsNum respondsToSelector:@selector(unsignedIntValue)]) sz = [fsNum unsignedIntValue];
                }
            }
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:assetURL options:nil];
            NSArray *tracks = [asset tracksWithMediaType:AVMediaTypeAudio];
            if (tracks.count > 0) {
                AVAssetTrack *track = [tracks objectAtIndex:0];
                float dataRate = track.estimatedDataRate;
                if (dataRate > 1000.0f) {
                    kbps = (NSInteger)floor((double)dataRate / 1000.0 + 0.5);
                }
                NSArray *descs = track.formatDescriptions;
                if (descs.count > 0) {
                    CMAudioFormatDescriptionRef fdesc = (__bridge CMAudioFormatDescriptionRef)[descs objectAtIndex:0];
                    const AudioStreamBasicDescription *asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fdesc);
                    if (asbd) {
                        fmtID = asbd->mFormatID;
                        fmtFlags = asbd->mFormatFlags;
                        if (asbd->mSampleRate > 0.0) sr = asbd->mSampleRate;
                        if (asbd->mBitsPerChannel > 0) bits = (NSInteger)asbd->mBitsPerChannel;
                    }
                }
            }
            if (kbps <= 0 && sz > 0 && duration > 1.0) {
                kbps = (NSInteger)floor(((double)sz * 8.0) / (duration * 1000.0) + 0.5);
            }
        }

        NSDictionary *exactInfo = GMBuildAudioQualityDict(extUpper, fmtID, fmtFlags, sr, bits, kbps);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (cacheKey.length > 0 && exactInfo) {
                [gGMAudioQualityCache setObject:exactInfo forKey:cacheKey];
            }
            GlassMusic6View *ss = weakSelf;
            if (!ss || ss.qualityGeneration != gen) return;
            if (ss.isPresenting) {
                ss.needsPostPresentQuality = YES;
                return;
            }
            if (exactInfo) {
                [ss applyAudioQualityInfo:exactInfo];
            }
        });
    });
}

#pragma mark - Offline & Time-Synced Lyrics Mode

- (void)loadLyricsForCurrentItem {
    self.lyricsLoadedForCurrentItem = YES;
    self.activeLyricIndex = -1;
    self.isSyncedLRC = NO;
    self.lyricLines = nil;

    for (UIView *v in self.lyricLabels) {
        [v removeFromSuperview];
    }
    [self.lyricLabels removeAllObjects];

    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    MPMediaItem *mi = (avItem && [avItem respondsToSelector:@selector(mediaItem)]) ? [avItem mediaItem] : nil;

    NSString *rawLyrics = nil;
    if (mi) {
        rawLyrics = [mi valueForProperty:MPMediaItemPropertyLyrics];
    }
    if (rawLyrics.length == 0 && avItem && [avItem respondsToSelector:@selector(lyrics)]) {
        rawLyrics = [avItem lyrics];
    }

    BOOL synced = NO;
    NSArray *parsed = GMParseLyricsString(rawLyrics, &synced);
    self.lyricLines = parsed;
    self.isSyncedLRC = synced;

    if (parsed.count == 0) {
        self.lyricsEmptyLabel.hidden = NO;
        self.lyricsScrollView.contentSize = self.lyricsScrollView.bounds.size;
        [self startTimerIfPlaying];
        return;
    }

    self.lyricsEmptyLabel.hidden = YES;
    CGFloat w = self.lyricsScrollView.bounds.size.width;
    if (w < 100.0f) w = 320.0f;
    CGFloat padX = 24.0f;
    CGFloat textW = w - padX * 2.0f;
    CGFloat curY = synced ? 72.0f : 14.0f;

    UIFont *lyricFont = [UIFont fontWithName:@"HelveticaNeue-Bold" size:18.5f];
    if (!lyricFont) lyricFont = [UIFont boldSystemFontOfSize:18.5f];
    UIColor *initCol = synced ? [UIColor colorWithWhite:1.0f alpha:0.34f] : [UIColor colorWithWhite:1.0f alpha:0.88f];

    for (NSUInteger i = 0; i < parsed.count; i++) {
        GMLyricLine *line = [parsed objectAtIndex:i];
        CGSize fit = [line.text sizeWithFont:lyricFont
                           constrainedToSize:CGSizeMake(textW, 240.0f)
                               lineBreakMode:NSLineBreakByWordWrapping];
        CGFloat lh = ceilf((float)fit.height) + 4.0f;
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(padX, curY, textW, lh)];
        lbl.tag = (NSInteger)i;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.textColor = initCol;
        lbl.font = lyricFont;
        lbl.numberOfLines = 0;
        lbl.lineBreakMode = NSLineBreakByWordWrapping;
        lbl.text = line.text;
        if (synced) {
            lbl.userInteractionEnabled = YES;
            UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onLyricLineTapped:)];
            [lbl addGestureRecognizer:tap];
        }
        [self.lyricsScrollView addSubview:lbl];
        [self.lyricLabels addObject:lbl];
        curY += lh + 13.0f;
    }

    curY += synced ? 96.0f : 28.0f;
    self.lyricsScrollView.contentSize = CGSizeMake(w, MAX(self.lyricsScrollView.bounds.size.height + 1.0f, curY));
    [self.lyricsScrollView setContentOffset:CGPointZero animated:NO];

    if (synced) {
        double cur = (player && [player respondsToSelector:@selector(currentTime)]) ? [player currentTime] : 0.0;
        [self syncLyricsToTime:cur animated:NO];
    }
    [self startTimerIfPlaying];
}

- (void)syncLyricsToTime:(double)currentTime animated:(BOOL)animated {
    if (!self.isSyncedLRC || self.lyricLines.count == 0) return;

    NSInteger foundIdx = -1;
    NSUInteger count = self.lyricLines.count;
    for (NSUInteger i = 0; i < count; i++) {
        GMLyricLine *line = [self.lyricLines objectAtIndex:i];
        if (line.time <= currentTime + 0.15) {
            foundIdx = (NSInteger)i;
        } else {
            break;
        }
    }

    if (foundIdx == self.activeLyricIndex) return;

    NSInteger prevIdx = self.activeLyricIndex;
    self.activeLyricIndex = foundIdx;

    UIColor *dimCol = [UIColor colorWithWhite:1.0f alpha:0.34f];
    UIColor *litCol = [UIColor whiteColor];

    if (prevIdx >= 0 && (NSUInteger)prevIdx < self.lyricLabels.count) {
        UILabel *prevLbl = [self.lyricLabels objectAtIndex:(NSUInteger)prevIdx];
        prevLbl.textColor = dimCol;
    }
    if (foundIdx >= 0 && (NSUInteger)foundIdx < self.lyricLabels.count) {
        UILabel *curLbl = [self.lyricLabels objectAtIndex:(NSUInteger)foundIdx];
        curLbl.textColor = litCol;

        // Auto-center active line smoothly unless user is currently dragging lyrics manually
        if (CFAbsoluteTimeGetCurrent() >= self.userLyricsScrollUntil) {
            CGFloat viewH = self.lyricsScrollView.bounds.size.height;
            CGFloat maxOff = MAX(0.0f, self.lyricsScrollView.contentSize.height - viewH);
            CGFloat targetY = curLbl.center.y - viewH * 0.42f;
            if (targetY < 0.0f) targetY = 0.0f;
            if (targetY > maxOff) targetY = maxOff;
            [self.lyricsScrollView setContentOffset:CGPointMake(0.0f, targetY) animated:animated];
        }
    }
}

- (void)onLyricLineTapped:(UITapGestureRecognizer *)tap {
    if (!self.isSyncedLRC || !tap.view) return;
    NSInteger idx = tap.view.tag;
    if (idx < 0 || (NSUInteger)idx >= self.lyricLines.count) return;
    GMLyricLine *line = [self.lyricLines objectAtIndex:(NSUInteger)idx];
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (player && [player respondsToSelector:@selector(setCurrentTime:)] && line.time >= 0.0) {
        self.userLyricsScrollUntil = 0.0;
        [player setCurrentTime:line.time];
        [self updateProgress];
    }
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    if (scrollView == self.lyricsScrollView) {
        self.userLyricsScrollUntil = CFAbsoluteTimeGetCurrent() + 2.8;
    }
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    if (scrollView == self.lyricsScrollView) {
        self.userLyricsScrollUntil = CFAbsoluteTimeGetCurrent() + 2.5;
    }
}

- (void)applyLayoutForLyricsMode:(BOOL)lyricsOn animated:(BOOL)animated {
    CGFloat w = self.sheetView.bounds.size.width;
    if (w < 100.0f) w = 320.0f;
    CGFloat cx = w * 0.5f;

    [self.lyricsButton setImage:(lyricsOn ? self.cachedLyricsOnIcon : self.cachedLyricsOffIcon) forState:UIControlStateNormal];
    self.lyricsButton.backgroundColor = lyricsOn ? [UIColor colorWithWhite:1.0f alpha:0.94f] : [UIColor colorWithWhite:1.0f alpha:0.16f];

    if (lyricsOn) {
        self.lyricsContainer.hidden = NO;
        if (!self.lyricsLoadedForCurrentItem) {
            [self loadLyricsForCurrentItem];
        }
    }

    MPAVController *player = GMGetPlayer(self.ownerVC);
    BOOL playing = (player && [player respondsToSelector:@selector(isPlaying)] && [player isPlaying]);

    void (^changes)(void) = ^{
        if (lyricsOn) {
            // Compact header: mini rounded artwork + title/artist at top, spacious 236pt lyrics below!
            self.artworkShadowView.transform = CGAffineTransformIdentity;
            self.artworkShadowView.frame = CGRectMake(20.0f, 36.0f, 46.0f, 46.0f);
            self.artworkShadowView.layer.shadowOpacity = 0.25f;
            self.artworkShadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0f, 0.0f, 46.0f, 46.0f) cornerRadius:7.0f].CGPath;
            self.artworkImageView.layer.cornerRadius = 7.0f;

            self.titleLabel.frame = CGRectMake(76.0f, 38.0f, w - 96.0f, 21.0f);
            self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:15.5f];
            self.artistLabel.frame = CGRectMake(76.0f, 59.0f, w - 96.0f, 18.0f);
            self.artistLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:13.5f];

            self.repeatButton.alpha = 0.0f;
            self.shuffleButton.alpha = 0.0f;
            self.lyricsContainer.alpha = 1.0f;

            self.scrubSlider.frame = CGRectMake(24.0f, 330.0f, w - 48.0f, 24.0f);
            self.elapsedLabel.frame = CGRectMake(24.0f, 351.0f, 56.0f, 15.0f);
            self.remainingLabel.frame = CGRectMake(w - 80.0f, 351.0f, 56.0f, 15.0f);
            [self layoutQualityBadgeForWidth:w y:350.0f];

            CGFloat ctrlY = 368.0f;
            self.prevButton.frame = CGRectMake(cx - 108.0f, ctrlY + 6.0f, 44.0f, 36.0f);
            self.playPauseButton.frame = CGRectMake(cx - 26.0f, ctrlY, 52.0f, 48.0f);
            self.nextButton.frame = CGRectMake(cx + 64.0f, ctrlY + 6.0f, 44.0f, 36.0f);

            CGFloat volY = 423.0f;
            self.spkLowView.frame = CGRectMake(24.0f, volY + 1.5f, 16.0f, 16.0f);
            self.spkHighView.frame = CGRectMake(w - 40.0f, volY + 1.5f, 16.0f, 16.0f);
            self.volumeView.frame = CGRectMake(46.0f, volY + 1.0f, w - 92.0f, 24.0f);
        } else {
            // Full Album Art mode
            CGFloat artSize = 194.0f;
            self.artworkShadowView.transform = CGAffineTransformIdentity;
            self.artworkShadowView.frame = CGRectMake((w - artSize) * 0.5f, 44.0f, artSize, artSize);
            self.artworkShadowView.layer.shadowOpacity = 0.45f;
            self.artworkShadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0f, 0.0f, artSize, artSize) cornerRadius:11.0f].CGPath;
            self.artworkImageView.layer.cornerRadius = 11.0f;
            self.artworkShadowView.transform = playing ? CGAffineTransformIdentity : CGAffineTransformMakeScale(0.90f, 0.90f);

            self.titleLabel.frame = CGRectMake(24.0f, 248.0f, w - 116.0f, 23.0f);
            self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:18.0f];
            self.artistLabel.frame = CGRectMake(24.0f, 271.0f, w - 116.0f, 20.0f);
            self.artistLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:15.0f];

            self.repeatButton.alpha = 1.0f;
            self.shuffleButton.alpha = 1.0f;
            self.lyricsContainer.alpha = 0.0f;

            self.scrubSlider.frame = CGRectMake(24.0f, 299.0f, w - 48.0f, 24.0f);
            self.elapsedLabel.frame = CGRectMake(24.0f, 321.0f, 56.0f, 15.0f);
            self.remainingLabel.frame = CGRectMake(w - 80.0f, 321.0f, 56.0f, 15.0f);
            [self layoutQualityBadgeForWidth:w y:320.0f];

            CGFloat ctrlY = 346.0f;
            self.prevButton.frame = CGRectMake(cx - 108.0f, ctrlY + 6.0f, 44.0f, 36.0f);
            self.playPauseButton.frame = CGRectMake(cx - 26.0f, ctrlY, 52.0f, 48.0f);
            self.nextButton.frame = CGRectMake(cx + 64.0f, ctrlY + 6.0f, 44.0f, 36.0f);

            CGFloat volY = 414.0f;
            self.spkLowView.frame = CGRectMake(24.0f, volY + 1.5f, 16.0f, 16.0f);
            self.spkHighView.frame = CGRectMake(w - 40.0f, volY + 1.5f, 16.0f, 16.0f);
            self.volumeView.frame = CGRectMake(46.0f, volY + 1.0f, w - 92.0f, 24.0f);
        }
    };

    if (animated) {
        [UIView animateWithDuration:0.30 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:changes completion:^(BOOL finished) {
            if (!self.isLyricsMode) {
                self.lyricsContainer.hidden = YES;
            }
        }];
    } else {
        changes();
        if (!lyricsOn) self.lyricsContainer.hidden = YES;
    }

    [self startTimerIfPlaying];
}

- (void)onLyricsTapped {
    self.isLyricsMode = !self.isLyricsMode;
    self.userLyricsScrollUntil = 0.0;
    [self applyLayoutForLyricsMode:self.isLyricsMode animated:YES];
}

#pragma mark - Interactive Swipe-Down Dismiss (Apple Music Sheet Style)

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer == self.panDownGesture) {
        if (self.modalOverlayView) return NO;
        UIView *v = touch.view;
        while (v && v != self) {
            if ([v isKindOfClass:[UISlider class]] || [v isKindOfClass:[MPVolumeView class]] ||
                (self.isLyricsMode && v == self.lyricsContainer)) {
                return NO;
            }
            v = v.superview;
        }
    }
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.panDownGesture) {
        CGPoint vel = [self.panDownGesture velocityInView:self];
        return (vel.y > 0.0f && fabsf((float)vel.y) > fabsf((float)vel.x) * 1.15f);
    }
    return YES;
}

- (void)handlePanDown:(UIPanGestureRecognizer *)pan {
    if (self.isDismissing) return;
    CGPoint trans = [pan translationInView:self];
    CGPoint vel = [pan velocityInView:self];

    if (pan.state == UIGestureRecognizerStateBegan) {
        self.isDraggingDown = YES;
        self.isPresenting = NO;
        if (gLibraryBackdropImage) {
            self.backdropImageView.image = gLibraryBackdropImage;
        }
        [self syncDockPillWithCurrentSong];
        self.dockPillView.hidden = NO;
        self.dockPillView.alpha = 0.0f;
        // Bake sheetView ONCE at drag begin (1 GPU texture -> locked 60 FPS drag on iPhone 4S!)
        self.sheetView.layer.cornerRadius = 18.0f;
        self.sheetView.layer.rasterizationScale = 1.25f;
        self.sheetView.layer.shouldRasterize = YES;
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        CGFloat dy = trans.y;
        if (dy < 0.0f) {
            dy = dy * 0.12f; // Subtle rubber-band resistance upward
        }
        CGFloat progress = MIN(1.0f, MAX(0.0f, dy / 280.0f));
        CGFloat sheetScale = 1.0f - 0.12f * progress;
        self.sheetView.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(sheetScale, sheetScale),
                                                           CGAffineTransformMakeTranslation(0.0f, dy));

        // Pure GPU transform + alpha on backdrop & waiting Mini Player pill
        CGFloat bgScale = 0.94f + 0.06f * progress;
        self.backdropImageView.transform = CGAffineTransformMakeScale(bgScale, bgScale);
        self.backdropDimView.alpha = 0.42f * (1.0f - progress);
        self.dockPillView.alpha = MIN(1.0f, progress * 1.45f);
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        self.isDraggingDown = NO;
        BOOL shouldDismiss = (pan.state == UIGestureRecognizerStateEnded) &&
                             (trans.y > 75.0f || (trans.y > 18.0f && vel.y > 360.0f));
        if (shouldDismiss) {
            [self dismissToMiniPlayerWithVelocity:vel.y];
        } else {
            __weak GlassMusic6View *weakSelf = self;
            GMFluidAnimate(0.38, ^{
                self.sheetView.transform = CGAffineTransformIdentity;
                self.sheetView.alpha = 1.0f;
                self.backdropImageView.transform = CGAffineTransformMakeScale(0.94f, 0.94f);
                self.backdropDimView.alpha = 0.42f;
                self.dockPillView.alpha = 0.0f;
            }, ^(BOOL finished) {
                GlassMusic6View *ss = weakSelf;
                if (ss && !ss.isDraggingDown && !ss.isDismissing) {
                    ss.sheetView.layer.shouldRasterize = NO;
                    ss.sheetView.layer.cornerRadius = 0.0f;
                    ss.dockPillView.hidden = YES;
                }
            });
        }
    }
}

- (void)finishPopToMusicList {
    UIViewController *vc = self.ownerVC;
    if (!vc) {
        self.isDismissing = NO;
        return;
    }

    UINavigationController *nav = vc.navigationController;
    if (!nav && vc.parentViewController) {
        nav = vc.parentViewController.navigationController;
    }

    GMSetNowPlayingVisible(NO);
    if (nav && nav.viewControllers.count > 1) {
        [nav popViewControllerAnimated:NO];
        UIViewController *destVC = nav.topViewController;
        BOOL searchActive = (destVC && destVC.searchDisplayController && destVC.searchDisplayController.active);
        if (!searchActive) {
            [nav setNavigationBarHidden:NO animated:NO];
        }
        if (gMiniPlayer) {
            [gMiniPlayer refreshContent];
            [gMiniPlayer layoutAndUpdateVisibility];
        }
        self.sheetView.transform = CGAffineTransformIdentity;
        self.sheetView.alpha = 1.0f;
        self.sheetView.layer.cornerRadius = 0.0f;
        self.dockPillView.hidden = YES;
        self.isDismissing = NO;
        return;
    }

    if (vc.presentingViewController) {
        [vc dismissViewControllerAnimated:NO completion:nil];
        self.sheetView.transform = CGAffineTransformIdentity;
        self.sheetView.alpha = 1.0f;
        self.isDismissing = NO;
        return;
    }

    if (nav) {
        [nav popViewControllerAnimated:NO];
        self.sheetView.transform = CGAffineTransformIdentity;
        self.sheetView.alpha = 1.0f;
        self.isDismissing = NO;
        return;
    }

    if ([vc respondsToSelector:@selector(backButtonAction:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(vc, @selector(backButtonAction:), nil);
    }
    self.sheetView.transform = CGAffineTransformIdentity;
    self.sheetView.alpha = 1.0f;
    self.isDismissing = NO;
}

- (void)dismissToMiniPlayerWithVelocity:(CGFloat)velY {
    if (self.isDismissing) return;
    self.isDismissing = YES;
    self.isPresenting = NO;

    if (gLibraryBackdropImage) {
        self.backdropImageView.image = gLibraryBackdropImage;
    }
    [self syncDockPillWithCurrentSong];
    self.dockPillView.hidden = NO;
    self.sheetView.layer.cornerRadius = 18.0f;
    self.sheetView.layer.rasterizationScale = 1.25f;
    self.sheetView.layer.shouldRasterize = YES;

    CGRect dockRect = self.dockPillView.frame;
    CGFloat h = (self.bounds.size.height > 100.0f) ? self.bounds.size.height : 460.0f;
    CGFloat targetDY = CGRectGetMidY(dockRect) - (h * 0.5f);

    // Silky, unhurried velocity-matched duration matching LockMusic18 feel: flick (0.36-0.44s), tap/gentle release (0.46s)
    CGFloat rem = MAX(40.0f, fabsf((float)(targetDY - self.sheetView.transform.ty)));
    NSTimeInterval dur = (velY > 450.0f) ? MAX(0.36, MIN(0.44, (double)(rem / velY) * 1.55)) : 0.46;

    __weak GlassMusic6View *weakSelf = self;
    GMFluidAnimate(dur, ^{
        self.sheetView.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.95f, 0.12f),
                                                           CGAffineTransformMakeTranslation(0.0f, targetDY));
        self.sheetView.alpha = 0.0f;
        self.dockPillView.alpha = 1.0f;
        self.backdropImageView.transform = CGAffineTransformIdentity;
        self.backdropDimView.alpha = 0.0f;
    }, ^(BOOL finished) {
        GlassMusic6View *strongSelf = weakSelf;
        if (strongSelf) {
            strongSelf.sheetView.layer.shouldRasterize = NO;
            [strongSelf finishPopToMusicList];
        }
    });
}

#pragma mark - Actions

- (void)onBackTapped {
    [self dismissModalSheetAnimated:NO];
    [self dismissToMiniPlayerWithVelocity:0.0f];
}

- (void)updateSleepTimerUI {
    GMSleepTimerManager *mgr = [GMSleepTimerManager sharedManager];
    BOOL active = [mgr isActive];
    [self.timerButton setImage:(active ? self.cachedTimerOnIcon : self.cachedTimerOffIcon) forState:UIControlStateNormal];
    self.timerButton.backgroundColor = active ? [UIColor colorWithWhite:1.0f alpha:0.94f]
                                              : [UIColor colorWithWhite:1.0f alpha:0.16f];
    if (active) {
        NSString *badge = [mgr badgeText];
        [self.sleepBadgeButton setTitle:badge forState:UIControlStateNormal];
        self.sleepBadgeButton.hidden = NO;
    } else {
        self.sleepBadgeButton.hidden = YES;
    }
}

- (void)dismissModalSheetAnimated:(BOOL)animated {
    UIView *ov = self.modalOverlayView;
    if (!ov) return;
    self.modalOverlayView = nil;
    if (!animated) {
        [ov removeFromSuperview];
        return;
    }
    UIView *card = [ov viewWithTag:9901];
    GMFluidAnimate(0.24, ^{
        ov.alpha = 0.0f;
        if (card) card.transform = CGAffineTransformMakeTranslation(0.0f, card.bounds.size.height + 24.0f);
    }, ^(BOOL finished) {
        [ov removeFromSuperview];
    });
}

- (void)onModalBackdropTapped {
    [self dismissModalSheetAnimated:YES];
}

- (UIView *)presentDarkModalCardWithHeight:(CGFloat)cardH {
    [self dismissModalSheetAnimated:NO];
    CGRect b = self.sheetView.bounds;
    UIView *ov = [[UIView alloc] initWithFrame:b];
    ov.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.56f];
    ov.alpha = 0.0f;
    UIButton *bgDismiss = [UIButton buttonWithType:UIButtonTypeCustom];
    bgDismiss.frame = b;
    [bgDismiss addTarget:self action:@selector(onModalBackdropTapped) forControlEvents:UIControlEventTouchUpInside];
    [ov addSubview:bgDismiss];

    CGFloat pad = 12.0f;
    CGFloat cardW = b.size.width - pad * 2.0f;
    CGFloat maxH = b.size.height - 34.0f;
    if (cardH > maxH) cardH = maxH;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(pad, b.size.height - cardH - 12.0f, cardW, cardH)];
    card.tag = 9901;
    card.backgroundColor = [UIColor colorWithRed:0.11f green:0.11f blue:0.13f alpha:0.97f];
    card.layer.cornerRadius = 18.0f;
    card.layer.borderWidth = 0.5f;
    card.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.16f].CGColor;
    card.clipsToBounds = YES;
    card.transform = CGAffineTransformMakeTranslation(0.0f, cardH + 24.0f);
    [ov addSubview:card];

    [self.sheetView addSubview:ov];
    self.modalOverlayView = ov;
    GMFluidAnimate(0.28, ^{
        ov.alpha = 1.0f;
        card.transform = CGAffineTransformIdentity;
    }, nil);
    return card;
}

- (UIButton *)makeSheetRowButtonWithFrame:(CGRect)frame title:(NSString *)title color:(UIColor *)color tag:(NSInteger)tag action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = frame;
    btn.tag = tag;
    btn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.07f];
    btn.layer.cornerRadius = 11.0f;
    btn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.5f];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:color forState:UIControlStateNormal];
    [btn setTitleColor:[color colorWithAlphaComponent:0.55f] forState:UIControlStateHighlighted];
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)onTimerTapped {
    GMSleepTimerManager *mgr = [GMSleepTimerManager sharedManager];
    BOOL active = [mgr isActive];
    CGFloat cardH = active ? 326.0f : 278.0f;
    UIView *card = [self presentDarkModalCardWithHeight:cardH];
    CGFloat w = card.bounds.size.width;

    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 14.0f, w - 32.0f, 22.0f)];
    hdr.backgroundColor = [UIColor clearColor];
    hdr.textColor = [UIColor whiteColor];
    hdr.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:16.0f];
    hdr.text = @"Hẹn giờ tắt nhạc";
    [card addSubview:hdr];

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 36.0f, w - 32.0f, 17.0f)];
    sub.backgroundColor = [UIColor clearColor];
    sub.textColor = active ? GMAppleMusicRed() : GMSecondaryGrayColor();
    sub.font = [UIFont fontWithName:@"HelveticaNeue" size:12.5f];
    sub.text = [mgr statusText];
    [card addSubview:sub];

    // 3x2 grid for 5 / 10 / 15 / 30 / 45 / 60 minutes
    CGFloat padX = 14.0f, gap = 8.0f;
    CGFloat colW = floorf((float)((w - padX * 2.0f - gap * 2.0f) / 3.0f));
    NSInteger mins[6] = { 5, 10, 15, 30, 45, 60 };
    for (int i = 0; i < 6; i++) {
        CGFloat x = padX + (CGFloat)(i % 3) * (colW + gap);
        CGFloat y = 64.0f + (CGFloat)(i / 3) * (40.0f + gap);
        NSString *t = [NSString stringWithFormat:@"%ld phút", (long)mins[i]];
        UIButton *b = [self makeSheetRowButtonWithFrame:CGRectMake(x, y, colW, 40.0f)
                                                  title:t color:[UIColor whiteColor]
                                                    tag:mins[i] action:@selector(onSleepPresetTapped:)];
        [card addSubview:b];
    }

    CGFloat nextY = 64.0f + 2.0f * (40.0f + gap) + 2.0f;
    UIButton *eotBtn = [self makeSheetRowButtonWithFrame:CGRectMake(padX, nextY, w - padX * 2.0f, 40.0f)
                                                   title:@"Dừng khi hết bài này"
                                                   color:[UIColor whiteColor]
                                                     tag:-1 action:@selector(onSleepPresetTapped:)];
    [card addSubview:eotBtn];
    nextY += 48.0f;

    if (active) {
        UIButton *cancelTimer = [self makeSheetRowButtonWithFrame:CGRectMake(padX, nextY, w - padX * 2.0f, 40.0f)
                                                            title:@"Hủy hẹn giờ"
                                                            color:GMAppleMusicRed()
                                                              tag:0 action:@selector(onSleepPresetTapped:)];
        [card addSubview:cancelTimer];
        nextY += 48.0f;
    }

    UIButton *closeBtn = [self makeSheetRowButtonWithFrame:CGRectMake(padX, nextY, w - padX * 2.0f, 38.0f)
                                                     title:@"Đóng"
                                                     color:[UIColor colorWithWhite:0.74f alpha:1.0f]
                                                       tag:0 action:@selector(onModalBackdropTapped)];
    closeBtn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.04f];
    [card addSubview:closeBtn];
}

- (void)onSleepPresetTapped:(UIButton *)btn {
    GMSleepTimerManager *mgr = [GMSleepTimerManager sharedManager];
    if (btn.tag == -1) {
        [mgr startEndOfCurrentTrack];
    } else if (btn.tag == 0) {
        [mgr cancel];
    } else {
        [mgr startCountdownMinutes:btn.tag];
    }
    [self updateSleepTimerUI];
    [self dismissModalSheetAnimated:YES];
}

- (void)onMoreTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    MPMediaItem *mi = (avItem && [avItem respondsToSelector:@selector(mediaItem)]) ? [avItem mediaItem] : nil;

    NSString *title = mi ? [mi valueForProperty:MPMediaItemPropertyTitle] : nil;
    if (title.length == 0 && avItem && [avItem respondsToSelector:@selector(mainTitle)]) title = [avItem mainTitle];
    NSString *artist = mi ? [mi valueForProperty:MPMediaItemPropertyArtist] : nil;
    if (artist.length == 0 && avItem && [avItem respondsToSelector:@selector(artist)]) artist = [avItem artist];
    NSString *album = mi ? [mi valueForProperty:MPMediaItemPropertyAlbumTitle] : nil;
    NSString *genre = mi ? [mi valueForProperty:MPMediaItemPropertyGenre] : nil;
    double dur = [self currentDurationForItem:avItem];

    // Year + Format + Bitrate (100% safe iOS 6 KVC/MPMediaItem)
    NSString *yearStr = @"";
    if (mi) {
        NSDate *rel = [mi valueForProperty:MPMediaItemPropertyReleaseDate];
        if (rel) {
            NSDateComponents *dc = [[NSCalendar currentCalendar] components:NSYearCalendarUnit fromDate:rel];
            if (dc.year > 1900) yearStr = [NSString stringWithFormat:@"%ld", (long)dc.year];
        }
        if (yearStr.length == 0) {
            @try {
                id yObj = [mi valueForProperty:@"year"];
                if ([yObj respondsToSelector:@selector(integerValue)] && [yObj integerValue] > 1900) {
                    yearStr = [NSString stringWithFormat:@"%ld", (long)[yObj integerValue]];
                }
            } @catch (NSException *e) {}
        }
    }

    NSString *fmtStr = @"";
    if (mi) {
        NSURL *assetURL = [mi valueForProperty:MPMediaItemPropertyAssetURL];
        NSString *ext = assetURL ? [[assetURL pathExtension] uppercaseString] : nil;
        NSInteger kbps = 0;
        @try {
            id brObj = [mi valueForProperty:@"bitRate"];
            if ([brObj respondsToSelector:@selector(integerValue)]) kbps = [brObj integerValue];
            if (kbps > 10000) kbps = kbps / 1000;
        } @catch (NSException *e) {}
        if (ext.length > 0 && kbps > 0) fmtStr = [NSString stringWithFormat:@"%@ · %ld kbps", ext, (long)kbps];
        else if (ext.length > 0) fmtStr = ext;
        else if (kbps > 0) fmtStr = [NSString stringWithFormat:@"%ld kbps", (long)kbps];
    }

    NSMutableArray *metaParts = [NSMutableArray array];
    if (dur > 0.0) [metaParts addObject:GMFormatTime(dur, NO)];
    if (genre.length > 0) [metaParts addObject:genre];
    if (yearStr.length > 0) [metaParts addObject:yearStr];
    if (fmtStr.length > 0) [metaParts addObject:fmtStr];
    NSString *metaLine = (metaParts.count > 0) ? [metaParts componentsJoinedByString:@" · "] : @"Chưa có thông tin chi tiết";

    BOOL hasAlbum = (album.length > 0 || (mi && [mi valueForProperty:MPMediaItemPropertyAlbumPersistentID] != nil));
    BOOL hasArtist = (artist.length > 0 || (mi && [mi valueForProperty:MPMediaItemPropertyArtistPersistentID] != nil));

    CGFloat cardH = 208.0f + (hasAlbum ? 48.0f : 0.0f) + (hasArtist ? 48.0f : 0.0f);
    UIView *card = [self presentDarkModalCardWithHeight:cardH];
    CGFloat w = card.bounds.size.width;
    CGFloat padX = 14.0f;

    // Header: mini art + title + artist + album + technical meta
    UIImageView *miniArt = [[UIImageView alloc] initWithFrame:CGRectMake(padX, 14.0f, 52.0f, 52.0f)];
    miniArt.image = self.artworkImageView.image ? self.artworkImageView.image : GMFallbackArtwork();
    miniArt.contentMode = UIViewContentModeScaleAspectFill;
    miniArt.layer.cornerRadius = 8.0f;
    miniArt.clipsToBounds = YES;
    [card addSubview:miniArt];

    CGFloat tx = padX + 62.0f;
    CGFloat tw = w - tx - padX;
    UILabel *tLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 14.0f, tw, 20.0f)];
    tLbl.backgroundColor = [UIColor clearColor];
    tLbl.textColor = [UIColor whiteColor];
    tLbl.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:15.0f];
    tLbl.text = (title.length > 0) ? title : @"Không phát";
    [card addSubview:tLbl];

    UILabel *aLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 35.0f, tw, 17.0f)];
    aLbl.backgroundColor = [UIColor clearColor];
    aLbl.textColor = GMAppleMusicRed();
    aLbl.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:13.0f];
    aLbl.text = (artist.length > 0) ? artist : @"Không rõ nghệ sĩ";
    [card addSubview:aLbl];

    UILabel *albLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 52.0f, tw, 16.0f)];
    albLbl.backgroundColor = [UIColor clearColor];
    albLbl.textColor = GMSecondaryGrayColor();
    albLbl.font = [UIFont fontWithName:@"HelveticaNeue" size:12.0f];
    albLbl.text = (album.length > 0) ? album : @"Đĩa đơn";
    [card addSubview:albLbl];

    UILabel *mLbl = [[UILabel alloc] initWithFrame:CGRectMake(padX, 76.0f, w - padX * 2.0f, 18.0f)];
    mLbl.backgroundColor = [UIColor clearColor];
    mLbl.textColor = [UIColor colorWithWhite:0.72f alpha:1.0f];
    mLbl.font = [UIFont fontWithName:@"HelveticaNeue" size:12.0f];
    mLbl.text = metaLine;
    [card addSubview:mLbl];

    CGFloat y = 104.0f;
    if (hasAlbum) {
        UIButton *goAlb = [self makeSheetRowButtonWithFrame:CGRectMake(padX, y, w - padX * 2.0f, 40.0f)
                                                      title:@"Đi tới Album"
                                                      color:GMAppleMusicRed()
                                                        tag:1 action:@selector(onJumpCollectionTapped:)];
        [card addSubview:goAlb];
        y += 48.0f;
    }
    if (hasArtist) {
        UIButton *goArt = [self makeSheetRowButtonWithFrame:CGRectMake(padX, y, w - padX * 2.0f, 40.0f)
                                                      title:@"Đi tới Nghệ sĩ"
                                                      color:GMAppleMusicRed()
                                                        tag:2 action:@selector(onJumpCollectionTapped:)];
        [card addSubview:goArt];
        y += 48.0f;
    }

    NSString *timerRowTitle = [[GMSleepTimerManager sharedManager] isActive]
        ? [NSString stringWithFormat:@"Hẹn giờ tắt nhạc (%@)", [[GMSleepTimerManager sharedManager] badgeText]]
        : @"Hẹn giờ tắt nhạc";
    UIButton *timerRow = [self makeSheetRowButtonWithFrame:CGRectMake(padX, y, w - padX * 2.0f, 40.0f)
                                                     title:timerRowTitle
                                                     color:[UIColor whiteColor]
                                                       tag:0 action:@selector(onTimerTapped)];
    [card addSubview:timerRow];
    y += 48.0f;

    UIButton *closeBtn = [self makeSheetRowButtonWithFrame:CGRectMake(padX, y, w - padX * 2.0f, 38.0f)
                                                     title:@"Đóng"
                                                     color:[UIColor colorWithWhite:0.74f alpha:1.0f]
                                                       tag:0 action:@selector(onModalBackdropTapped)];
    closeBtn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.04f];
    [card addSubview:closeBtn];
}

- (void)onJumpCollectionTapped:(UIButton *)btn {
    BOOL isAlbum = (btn.tag == 1);
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    MPMediaItem *mi = (avItem && [avItem respondsToSelector:@selector(mediaItem)]) ? [avItem mediaItem] : nil;
    NSNumber *pid = mi ? [mi valueForProperty:(isAlbum ? MPMediaItemPropertyAlbumPersistentID : MPMediaItemPropertyArtistPersistentID)] : nil;
    NSString *name = mi ? [mi valueForProperty:(isAlbum ? MPMediaItemPropertyAlbumTitle : MPMediaItemPropertyArtist)] : nil;

    UITabBarController *tbc = gMiniPlayer ? gMiniPlayer.ownerTabBarVC : self.ownerVC.tabBarController;
    [self dismissModalSheetAnimated:NO];
    [self finishPopToMusicList];
    if (tbc) {
        __weak UITabBarController *weakTBC = tbc;
        NSNumber *pidCopy = [pid copy];
        NSString *nameCopy = [name copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UITabBarController *stbc = weakTBC;
            if (stbc) {
                GMNavigateToLibraryCollection(stbc, isAlbum, pidCopy, nameCopy);
            }
        });
    }
}

- (void)onPlayPauseTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (!player) return;
    if ([player respondsToSelector:@selector(togglePlayback)]) {
        [player togglePlayback];
    } else if ([player respondsToSelector:@selector(isPlaying)] && [player isPlaying]) {
        if ([player respondsToSelector:@selector(pause)]) [player pause];
    } else {
        if ([player respondsToSelector:@selector(play)]) [player play];
    }
    [self refreshAllAnimated:YES];
    [self startTimerIfPlaying];
}

- (void)onPrevTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (!player) return;
    double cur = [player respondsToSelector:@selector(currentTime)] ? [player currentTime] : 0.0;
    if (cur > 3.0 && [player respondsToSelector:@selector(setCurrentTime:)]) {
        self.userLyricsScrollUntil = 0.0;
        [player setCurrentTime:0.0];
    } else if ([player respondsToSelector:@selector(changePlaybackIndexBy:)]) {
        [player changePlaybackIndexBy:-1];
    }
    [self refreshAllAnimated:YES];
}

- (void)onNextTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (player && [player respondsToSelector:@selector(changePlaybackIndexBy:)]) {
        [player changePlaybackIndexBy:1];
    }
    [self refreshAllAnimated:YES];
}

- (void)onRepeatTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (!player || ![player respondsToSelector:@selector(repeatType)] || ![player respondsToSelector:@selector(setRepeatType:)]) return;
    NSUInteger rep = [player repeatType];
    NSUInteger nextRep = (rep == 0) ? 2 : ((rep == 2) ? 1 : 0);
    [player setRepeatType:nextRep];
    [self refreshAllAnimated:YES];
}

- (void)onShuffleTapped {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    if (!player || ![player respondsToSelector:@selector(shuffleType)] || ![player respondsToSelector:@selector(setShuffleType:)]) return;
    NSUInteger shuf = [player shuffleType];
    [player setShuffleType:(shuf == 0 ? 1 : 0)];
    [self refreshAllAnimated:YES];
}

- (void)onScrubDown {
    self.isScrubbing = YES;
}

- (void)onScrubChanged {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    double duration = [self currentDurationForItem:avItem];
    double target = duration * self.scrubSlider.value;
    self.elapsedLabel.text = GMFormatTime(target, NO);
    self.remainingLabel.text = GMFormatTime(duration - target, YES);
}

- (void)onScrubUp {
    MPAVController *player = GMGetPlayer(self.ownerVC);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    double duration = [self currentDurationForItem:avItem];
    if (duration > 0.0 && player && [player respondsToSelector:@selector(setCurrentTime:)]) {
        [player setCurrentTime:(duration * self.scrubSlider.value)];
    }
    self.isScrubbing = NO;
    self.userLyricsScrollUntil = 0.0;
    [self updateProgress];
}

@end

// ============================================================================
// Floating Apple Music Mini Player Bar (Hovers Above Music.app Tab Bar)
// ============================================================================
static UIControl *GMFindNowPlayingButtonInView(UIView *root) {
    if (!root) return nil;
    Class npBtnCls = NSClassFromString(@"IUNowPlayingNavigationButton");
    for (UIView *sub in root.subviews) {
        if (npBtnCls && [sub isKindOfClass:npBtnCls] && [sub isKindOfClass:[UIControl class]]) {
            return (UIControl *)sub;
        }
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"NowPlaying"].location != NSNotFound && [sub isKindOfClass:[UIControl class]]) {
            return (UIControl *)sub;
        }
        UIControl *found = GMFindNowPlayingButtonInView(sub);
        if (found) return found;
    }
    return nil;
}

@implementation GlassMiniPlayerView

- (id)initWithTabBarController:(UITabBarController *)tbc {
    CGRect initial = CGRectMake(8.0f, 375.0f, 304.0f, 50.0f);
    self = [super initWithFrame:initial];
    if (self) {
        self.tag = kGlassMiniTag;
        self.ownerTabBarVC = tbc;
        self.backgroundColor = [UIColor clearColor];
        self.hidden = YES;

        // GPU-fast floating shadow on outer wrapper
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.42f;
        self.layer.shadowRadius = 8.0f;
        self.layer.shadowOffset = CGSizeMake(0.0f, 3.0f);

        // Dark frosted glass pill matching modern Apple Music mini player
        self.pillView = [[UIView alloc] initWithFrame:self.bounds];
        self.pillView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.pillView.backgroundColor = [UIColor colorWithRed:0.11f green:0.11f blue:0.13f alpha:0.97f];
        self.pillView.layer.cornerRadius = 13.0f;
        self.pillView.layer.borderWidth = 0.5f;
        self.pillView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.16f].CGColor;
        self.pillView.clipsToBounds = YES;
        [self addSubview:self.pillView];

        // Rounded album artwork
        self.artworkView = [[UIImageView alloc] initWithFrame:CGRectMake(9.0f, 8.0f, 34.0f, 34.0f)];
        self.artworkView.contentMode = UIViewContentModeScaleAspectFill;
        self.artworkView.clipsToBounds = YES;
        self.artworkView.layer.cornerRadius = 6.0f;
        self.artworkView.image = GMFallbackArtwork();
        [self.pillView addSubview:self.artworkView];

        // Bold white track title (Marquee scrolling for long song names)
        self.titleLabel = [[GlassMarqueeLabel alloc] initWithFrame:CGRectMake(53.0f, 14.0f, initial.size.width - 144.0f, 22.0f)];
        self.titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
        [self.pillView addSubview:self.titleLabel];

        // Crisp white Play/Pause + Next controls
        self.miniPlayIcon = GMPlayIcon(21.0f);
        self.miniPauseIcon = GMPauseIcon(21.0f);

        self.playPauseButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.playPauseButton.frame = CGRectMake(initial.size.width - 86.0f, 3.0f, 38.0f, 44.0f);
        self.playPauseButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [self.playPauseButton setImage:self.miniPlayIcon forState:UIControlStateNormal];
        [self.playPauseButton addTarget:self action:@selector(onMiniPlayPauseTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.pillView addSubview:self.playPauseButton];

        self.nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.nextButton.frame = CGRectMake(initial.size.width - 44.0f, 3.0f, 38.0f, 44.0f);
        self.nextButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [self.nextButton setImage:GMSkipIcon(23.0f, YES) forState:UIControlStateNormal];
        [self.nextButton addTarget:self action:@selector(onMiniNextTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.pillView addSubview:self.nextButton];

        // Tap OR interactive drag-up on mini bar to smoothly expand into full Now Playing sheet
        self.tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onMiniBarTapped)];
        self.tapGesture.delegate = self;
        [self.pillView addGestureRecognizer:self.tapGesture];

        self.panUpGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleMiniPanUp:)];
        self.panUpGesture.delegate = self;
        [self.pillView addGestureRecognizer:self.panUpGesture];

        // Swipe left/right on Mini Player to skip Next / Previous
        self.swipeLeftGesture = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(onMiniSwipeLeft)];
        self.swipeLeftGesture.direction = UISwipeGestureRecognizerDirectionLeft;
        self.swipeLeftGesture.delegate = self;
        [self.pillView addGestureRecognizer:self.swipeLeftGesture];

        self.swipeRightGesture = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(onMiniSwipeRight)];
        self.swipeRightGesture.direction = UISwipeGestureRecognizerDirectionRight;
        self.swipeRightGesture.delegate = self;
        [self.pillView addGestureRecognizer:self.swipeRightGesture];

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onPlaybackNotification:)
                   name:@"MPAVControllerItemChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onPlaybackNotification:)
                   name:@"MPAVControllerPlaybackStateChangedNotification" object:nil];
        [nc addObserver:self selector:@selector(onPlaybackNotification:)
                   name:UIApplicationWillEnterForegroundNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    self.tapGesture.delegate = nil;
    self.panUpGesture.delegate = nil;
    self.swipeLeftGesture.delegate = nil;
    self.swipeRightGesture.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGSizeEqualToSize(self.lastShadowSize, self.bounds.size)) {
        self.lastShadowSize = self.bounds.size;
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:13.0f].CGPath;
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    UIView *v = touch.view;
    while (v && v != self.pillView) {
        if ([v isKindOfClass:[UIButton class]]) {
            return NO;
        }
        v = v.superview;
    }
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.panUpGesture) {
        CGPoint vel = [self.panUpGesture velocityInView:self];
        return (vel.y < 0.0f && fabsf((float)vel.y) > fabsf((float)vel.x));
    }
    return YES;
}

- (void)handleMiniPanUp:(UIPanGestureRecognizer *)pan {
    CGPoint trans = [pan translationInView:self];
    CGPoint vel = [pan velocityInView:self];

    if (pan.state == UIGestureRecognizerStateChanged) {
        CGFloat dy = trans.y;
        if (dy > 0.0f) dy = dy * 0.15f;
        CGFloat lift = MAX(-34.0f, dy * 0.55f);
        CGFloat progress = MIN(1.0f, MAX(0.0f, -lift / 34.0f));
        CGFloat sc = 1.0f + 0.035f * progress;
        self.pillView.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(sc, sc),
                                                          CGAffineTransformMakeTranslation(0.0f, lift));
        if (trans.y < -30.0f) {
            pan.enabled = NO;
            pan.enabled = YES;
            self.pillView.transform = CGAffineTransformIdentity;
            [self onMiniBarTapped];
        }
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        BOOL shouldOpen = (pan.state == UIGestureRecognizerStateEnded) &&
                          (trans.y < -16.0f || vel.y < -160.0f);
        if (shouldOpen) {
            self.pillView.transform = CGAffineTransformIdentity;
            [self onMiniBarTapped];
        } else {
            [UIView animateWithDuration:0.18 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
                self.pillView.transform = CGAffineTransformIdentity;
            } completion:nil];
        }
    }
}

- (void)onPlaybackNotification:(NSNotification *)note {
    [self refreshContent];
    [self layoutAndUpdateVisibility];
}

- (void)refreshContent {
    MPAVController *player = GMGetPlayer(nil);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    if (!avItem) {
        self.lastAVItemPtr = NULL;
        return;
    }

    MPMediaItem *mi = [avItem respondsToSelector:@selector(mediaItem)] ? [avItem mediaItem] : nil;
    NSString *title = mi ? [mi valueForProperty:MPMediaItemPropertyTitle] : nil;
    if (title.length == 0 && [avItem respondsToSelector:@selector(mainTitle)]) {
        title = [avItem mainTitle];
    }
    self.titleLabel.text = (title.length > 0) ? title : @"Not Playing";

    BOOL playing = ([player respondsToSelector:@selector(isPlaying)] && [player isPlaying]);
    [self.playPauseButton setImage:(playing ? self.miniPauseIcon : self.miniPlayIcon) forState:UIControlStateNormal];

    void *itemPtr = (__bridge void *)avItem;
    if (itemPtr != self.lastAVItemPtr) {
        self.lastAVItemPtr = itemPtr;
        UIImage *artImg = nil;
        if (mi) {
            MPMediaItemArtwork *artwork = [mi valueForProperty:MPMediaItemPropertyArtwork];
            artImg = [artwork imageWithSize:CGSizeMake(68.0f, 68.0f)];
        }
        if (!artImg && [avItem respondsToSelector:@selector(artworkImageData)]) {
            NSData *data = [avItem artworkImageData];
            if (data.length > 0) artImg = [UIImage imageWithData:data];
        }
        UIImage *finalMiniArt = artImg ? artImg : GMFallbackArtwork();
        self.artworkView.image = finalMiniArt;

        // Pre-warm Now Playing 220x220 artwork + blurred background OFF main thread
        // so tapping Mini Player opens Now Playing instantly at 60 FPS with 0ms decode hitch!
        if (itemPtr != gCachedNPItemPtr) {
            MPMediaItem *miCopy = mi;
            MPAVItem *avCopy = avItem;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                UIImage *hiArt = nil;
                if (miCopy) {
                    MPMediaItemArtwork *aw = [miCopy valueForProperty:MPMediaItemPropertyArtwork];
                    hiArt = [aw imageWithSize:CGSizeMake(220.0f, 220.0f)];
                }
                if (!hiArt && avCopy && [avCopy respondsToSelector:@selector(artworkImageData)]) {
                    NSData *d = [avCopy artworkImageData];
                    if (d.length > 0) hiArt = [UIImage imageWithData:d];
                }
                if (!hiArt) hiArt = finalMiniArt;
                UIImage *preBlur = GMBlurredBackgroundImage(hiArt);
                dispatch_async(dispatch_get_main_queue(), ^{
                    gCachedNPItemPtr = itemPtr;
                    gCachedNPArtwork = hiArt;
                    gCachedNPBlur = preBlur;
                });
            });
        }
    }
}

- (void)layoutAndUpdateVisibility {
    UITabBarController *tbc = self.ownerTabBarVC;
    if (!tbc || !tbc.view || !tbc.tabBar) return;

    MPAVController *player = GMGetPlayer(nil);
    MPAVItem *avItem = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;

    CGRect tabFrame = tbc.tabBar.frame;
    CGRect bounds = tbc.view.bounds;
    BOOL tabBarVisible = (!tbc.tabBar.hidden &&
                          tbc.tabBar.alpha > 0.05f &&
                          tabFrame.size.height > 20.0f &&
                          tabFrame.origin.y < bounds.size.height - 10.0f &&
                          tabFrame.origin.x > -10.0f &&
                          tabFrame.origin.x < 10.0f);

    BOOL shouldShow = (!gNowPlayingVisible && tabBarVisible && avItem != nil);
    if (self.hidden != !shouldShow) {
        self.hidden = !shouldShow;
    }
    if (!shouldShow) return;

    CGFloat marginX = 8.0f;
    CGFloat barH = 50.0f;
    CGFloat barW = bounds.size.width - marginX * 2.0f;
    CGFloat barY = tabFrame.origin.y - barH - 6.0f;
    CGRect targetFrame = CGRectMake(marginX, barY, barW, barH);
    if (!CGRectEqualToRect(self.frame, targetFrame)) {
        self.frame = targetFrame;
    }
    if ([tbc.view.subviews lastObject] != self) {
        [tbc.view bringSubviewToFront:self];
    }
}

- (void)onMiniPlayPauseTapped {
    MPAVController *player = GMGetPlayer(nil);
    if (!player) return;
    if ([player respondsToSelector:@selector(togglePlayback)]) {
        [player togglePlayback];
    } else if ([player respondsToSelector:@selector(isPlaying)] && [player isPlaying]) {
        if ([player respondsToSelector:@selector(pause)]) [player pause];
    } else {
        if ([player respondsToSelector:@selector(play)]) [player play];
    }
    [self refreshContent];
}

- (void)animateMiniSwipeDirection:(CGFloat)dir {
    [UIView animateWithDuration:0.10 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.artworkView.transform = CGAffineTransformMakeTranslation(dir * 12.0f, 0.0f);
        self.titleLabel.transform = CGAffineTransformMakeTranslation(dir * 14.0f, 0.0f);
    } completion:^(BOOL finished) {
        self.artworkView.transform = CGAffineTransformMakeTranslation(-dir * 8.0f, 0.0f);
        self.titleLabel.transform = CGAffineTransformMakeTranslation(-dir * 10.0f, 0.0f);
        GMFluidAnimate(0.20, ^{
            self.artworkView.transform = CGAffineTransformIdentity;
            self.titleLabel.transform = CGAffineTransformIdentity;
        }, nil);
    }];
}

- (void)onMiniSwipeLeft {
    [self animateMiniSwipeDirection:-1.0f];
    [self onMiniNextTapped];
}

- (void)onMiniSwipeRight {
    [self animateMiniSwipeDirection:1.0f];
    MPAVController *player = GMGetPlayer(nil);
    if (!player) return;
    double cur = [player respondsToSelector:@selector(currentTime)] ? [player currentTime] : 0.0;
    if (cur > 3.0 && [player respondsToSelector:@selector(setCurrentTime:)]) {
        [player setCurrentTime:0.0];
    } else if ([player respondsToSelector:@selector(changePlaybackIndexBy:)]) {
        [player changePlaybackIndexBy:-1];
    }
    [self refreshContent];
}

- (void)onMiniNextTapped {
    MPAVController *player = GMGetPlayer(nil);
    if (player && [player respondsToSelector:@selector(changePlaybackIndexBy:)]) {
        [player changePlaybackIndexBy:1];
    }
    [self refreshContent];
}

- (void)onMiniBarTapped {
    UITabBarController *tbc = self.ownerTabBarVC;
    if (!tbc) return;

    self.pillView.transform = CGAffineTransformIdentity;

    // Capture clean 1x song list & exact Mini Player rect right before opening Now Playing
    GMCaptureLibraryBackdropFromWindow(tbc.view.window);

    // Flag tells ALL UIKit/iPodUI push hooks to suppress right-to-left slide & expand from Mini Player
    gOpeningNowPlayingFromMini = YES;
    gPendingSheetPresent = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gOpeningNowPlayingFromMini = NO;
    });

    UIViewController *sel = tbc.selectedViewController;
    UINavigationController *nav = [sel isKindOfClass:[UINavigationController class]] ? (UINavigationController *)sel : sel.navigationController;

    if (nav) {
        // Strategy 1: Trigger Apple's native iOS 6 Now Playing button on the current navigation bar
        UIBarButtonItem *rightItem = nav.topViewController.navigationItem.rightBarButtonItem;
        if (rightItem && [rightItem.customView isKindOfClass:[UIControl class]]) {
            [(UIControl *)rightItem.customView sendActionsForControlEvents:UIControlEventTouchUpInside];
            return;
        }

        UIControl *npBtn = GMFindNowPlayingButtonInView(nav.navigationBar);
        if (npBtn) {
            [npBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
            return;
        }

        if (rightItem && rightItem.target && rightItem.action) {
            NSString *actName = NSStringFromSelector(rightItem.action);
            if ([actName rangeOfString:@"nowPlaying" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                ((void (*)(id, SEL, id))objc_msgSend)(rightItem.target, rightItem.action, rightItem);
                return;
            }
        }

        // Strategy 2: Re-push cached IUNowPlayingPortraitViewController (our UINavigationController hook morphs it up!)
        UIViewController *npVC = gLastNowPlayingVC;
        if (npVC && !npVC.parentViewController && ![nav.viewControllers containsObject:npVC]) {
            [nav pushViewController:npVC animated:YES];
            return;
        }
    }
}

@end

// ============================================================================
// Safe Runtime Hooks on iOS 6 Music.app (Now Playing + Tab Bar Mini Player)
// ============================================================================
static UINavigationController *GMNavForVC(UIViewController *vc) {
    if (!vc) return nil;
    if (vc.navigationController) return vc.navigationController;
    if (vc.parentViewController && vc.parentViewController.navigationController) {
        return vc.parentViewController.navigationController;
    }
    return nil;
}

%hook IUNowPlayingPortraitViewController

- (void)viewDidLoad {
    %orig;
    gLastNowPlayingVC = self;
    if (![self.view viewWithTag:kGlassOverlayTag]) {
        GlassMusic6View *overlay = [[GlassMusic6View alloc] initWithFrame:self.view.bounds owner:self];
        [self.view addSubview:overlay];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    GMSetNowPlayingVisible(YES);
    gLastNowPlayingVC = self;
    GMGetPlayer(self);
    if (gMiniPlayer) {
        [gMiniPlayer layoutAndUpdateVisibility];
    }

    UINavigationController *nav = GMNavForVC(self);
    [nav setNavigationBarHidden:YES animated:NO];
    GlassMusic6View *overlay = (GlassMusic6View *)[self.view viewWithTag:kGlassOverlayTag];
    if (!overlay) {
        overlay = [[GlassMusic6View alloc] initWithFrame:self.view.bounds owner:self];
        [self.view addSubview:overlay];
    }
    if (!CGRectEqualToRect(overlay.frame, self.view.bounds)) {
        overlay.frame = self.view.bounds;
    }
    if ([self.view.subviews lastObject] != overlay) {
        [self.view bringSubviewToFront:overlay];
    }
    BOOL fromMini = gOpeningNowPlayingFromMini;
    BOOL shouldMorphUp = (gPendingSheetPresent || fromMini ||
                          self.isMovingToParentViewController || self.isBeingPresented);
    gPendingSheetPresent = NO;
    gOpeningNowPlayingFromMini = NO;
    overlay.needsPostPresentRefresh = NO;
    overlay.needsPostPresentQuality = NO;
    overlay.pendingBlurredBg = nil;
    if (shouldMorphUp) {
        overlay.isPresenting = YES;
    }
    [overlay startUpdating];
    if (shouldMorphUp) {
        [overlay playPresentAnimationFromMini:fromMini];
    } else {
        [overlay resetSheetPosition];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    GMSetNowPlayingVisible(YES);
    UINavigationController *nav = GMNavForVC(self);
    [nav setNavigationBarHidden:YES animated:NO];
    GlassMusic6View *overlay = (GlassMusic6View *)[self.view viewWithTag:kGlassOverlayTag];
    if (overlay) {
        if (!CGRectEqualToRect(overlay.frame, self.view.bounds)) {
            overlay.frame = self.view.bounds;
        }
        if ([self.view.subviews lastObject] != overlay) {
            [self.view bringSubviewToFront:overlay];
        }
    }
    // Re-enforce on next runloop tick in case UISearchDisplayController tries to restore nav bar
    __weak UIViewController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *ss = weakSelf;
        if (ss && gNowPlayingVisible && ss.view.window) {
            UINavigationController *n = GMNavForVC(ss);
            if (n && !n.navigationBarHidden) {
                [n setNavigationBarHidden:YES animated:NO];
            }
            UIView *ov = [ss.view viewWithTag:kGlassOverlayTag];
            if (ov && !CGRectEqualToRect(ov.frame, ss.view.bounds)) {
                ov.frame = ss.view.bounds;
            }
        }
    });
}

- (void)viewDidLayoutSubviews {
    %orig;
    if (gNowPlayingVisible) {
        UINavigationController *nav = GMNavForVC(self);
        if (nav && !nav.navigationBarHidden) {
            [nav setNavigationBarHidden:YES animated:NO];
        }
    }
    GlassMusic6View *overlay = (GlassMusic6View *)[self.view viewWithTag:kGlassOverlayTag];
    if (overlay) {
        if (!CGRectEqualToRect(overlay.frame, self.view.bounds)) {
            overlay.frame = self.view.bounds;
        }
        if ([self.view.subviews lastObject] != overlay) {
            [self.view bringSubviewToFront:overlay];
        }
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    GMSetNowPlayingVisible(NO);
    UINavigationController *nav = GMNavForVC(self);
    UIViewController *destVC = nav.topViewController;
    BOOL searchActive = (destVC && destVC != self && destVC.searchDisplayController && destVC.searchDisplayController.active);
    if (!searchActive) {
        [nav setNavigationBarHidden:NO animated:animated];
    }
    GlassMusic6View *overlay = (GlassMusic6View *)[self.view viewWithTag:kGlassOverlayTag];
    [overlay stopUpdating];
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    GMSetNowPlayingVisible(NO);
    // Immediately release ~2.3MB library snapshot once Now Playing is off-screen
    gLibraryBackdropImage = nil;
    GlassMusic6View *overlay = (GlassMusic6View *)[self.view viewWithTag:kGlassOverlayTag];
    if (overlay) {
        overlay.backdropImageView.image = nil;
    }
    if (gMiniPlayer) {
        [gMiniPlayer refreshContent];
        [gMiniPlayer layoutAndUpdateVisibility];
    }
}

%end

static BOOL GMIsNowPlayingVC(UIViewController *vc) {
    if (!vc) return NO;
    if (vc == gLastNowPlayingVC) return YES;
    NSString *clsName = NSStringFromClass([vc class]);
    if ([clsName rangeOfString:@"NowPlaying"].location != NSNotFound) return YES;
    if ([clsName rangeOfString:@"Playback"].location != NSNotFound) return YES;
    for (UIViewController *child in vc.childViewControllers) {
        NSString *cName = NSStringFromClass([child class]);
        if ([cName rangeOfString:@"NowPlaying"].location != NSNotFound) return YES;
    }
    return NO;
}

static BOOL GMShouldSuppressPushTransitionToView(UIView *toView) {
    if (gOpeningNowPlayingFromMini || gPendingSheetPresent) return YES;
    if (!toView) return NO;
    if ([toView viewWithTag:kGlassOverlayTag] != nil) return YES;
    NSString *clsName = NSStringFromClass([toView class]);
    if ([clsName rangeOfString:@"NowPlaying"].location != NSNotFound ||
        [clsName rangeOfString:@"Playback"].location != NSNotFound) {
        return YES;
    }
    return NO;
}

%hook UINavigationTransitionView

- (BOOL)transition:(int)transition fromView:(UIView *)fromView toView:(UIView *)toView {
    // Intercept iOS 6 right-to-left push (transition == 1) whenever entering Now Playing!
    if (transition == 1 && GMShouldSuppressPushTransitionToView(toView)) {
        if (!gNowPlayingVisible) {
            GMCaptureLibraryBackdropFromWindow(self.window);
        }
        gPendingSheetPresent = YES;
        return %orig(0, fromView, toView);
    }
    return %orig;
}

%end

%hook UITransitionView

- (BOOL)transition:(int)transition fromView:(UIView *)fromView toView:(UIView *)toView {
    // Also catch iPodUI/UIViewControllerContext right-to-left push via UITransitionView!
    if (transition == 1 && GMShouldSuppressPushTransitionToView(toView)) {
        if (!gNowPlayingVisible) {
            GMCaptureLibraryBackdropFromWindow(self.window);
        }
        gPendingSheetPresent = YES;
        return %orig(0, fromView, toView);
    }
    return %orig;
}

%end

%hook UINavigationController

- (void)setNavigationBarHidden:(BOOL)hidden animated:(BOOL)animated {
    if (!hidden && gNowPlayingVisible && GMIsNowPlayingVC(self.topViewController)) {
        %orig(YES, NO);
        return;
    }
    %orig;
}

- (void)setNavigationBarHidden:(BOOL)hidden {
    if (!hidden && gNowPlayingVisible && GMIsNowPlayingVC(self.topViewController)) {
        %orig(YES);
        return;
    }
    %orig;
}

- (void)pushViewController:(UIViewController *)viewController animated:(BOOL)animated {
    BOOL pushingNP = GMIsNowPlayingVC(viewController) || gOpeningNowPlayingFromMini;
    if (pushingNP && !gNowPlayingVisible) {
        GMCaptureLibraryBackdropFromWindow(self.view.window);
    }
    if (pushingNP) {
        gNowPlayingVisible = YES;
        gPendingSheetPresent = YES;
        [self setNavigationBarHidden:YES animated:NO];
        %orig(viewController, NO);
        [self setNavigationBarHidden:YES animated:NO];
        return;
    }
    %orig;
}

- (void)pushViewController:(UIViewController *)viewController transition:(int)transition {
    BOOL pushingNP = GMIsNowPlayingVC(viewController) || gOpeningNowPlayingFromMini;
    if (pushingNP && !gNowPlayingVisible) {
        GMCaptureLibraryBackdropFromWindow(self.view.window);
    }
    if (pushingNP) {
        gNowPlayingVisible = YES;
        gPendingSheetPresent = YES;
        [self setNavigationBarHidden:YES animated:NO];
        %orig(viewController, 0);
        [self setNavigationBarHidden:YES animated:NO];
        return;
    }
    %orig;
}

- (void)pushViewController:(UIViewController *)viewController transition:(int)transition forceImmediate:(BOOL)forceImmediate {
    BOOL pushingNP = GMIsNowPlayingVC(viewController) || gOpeningNowPlayingFromMini;
    if (pushingNP && !gNowPlayingVisible) {
        GMCaptureLibraryBackdropFromWindow(self.view.window);
    }
    if (pushingNP) {
        gNowPlayingVisible = YES;
        gPendingSheetPresent = YES;
        [self setNavigationBarHidden:YES animated:NO];
        %orig(viewController, 0, forceImmediate);
        [self setNavigationBarHidden:YES animated:NO];
        return;
    }
    %orig;
}

- (void)setViewControllers:(NSArray *)viewControllers animated:(BOOL)animated {
    UIViewController *topVC = [viewControllers lastObject];
    BOOL settingNP = GMIsNowPlayingVC(topVC) || gOpeningNowPlayingFromMini;
    if (settingNP && !gNowPlayingVisible) {
        GMCaptureLibraryBackdropFromWindow(self.view.window);
    }
    if (settingNP) {
        gNowPlayingVisible = YES;
        gPendingSheetPresent = YES;
        [self setNavigationBarHidden:YES animated:NO];
        %orig(viewControllers, NO);
        [self setNavigationBarHidden:YES animated:NO];
        return;
    }
    %orig;
}

%end

%hook UITabBarController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    GMApplyDarkAppearanceOnce();
    self.view.backgroundColor = [UIColor blackColor];
    if (self.view.window) {
        self.view.window.backgroundColor = [UIColor blackColor];
    }
    if (!self.tabBar) return;
    GMStyleTabBarItems(self.tabBar);
    GlassMiniPlayerView *mini = (GlassMiniPlayerView *)[self.view viewWithTag:kGlassMiniTag];
    if (!mini) {
        mini = [[GlassMiniPlayerView alloc] initWithTabBarController:self];
        [self.view addSubview:mini];
    }
    gMiniPlayer = mini;
    [mini refreshContent];
    [mini layoutAndUpdateVisibility];
}

- (void)viewDidLayoutSubviews {
    %orig;
    if (!self.tabBar) return;
    GlassMiniPlayerView *mini = (GlassMiniPlayerView *)[self.view viewWithTag:kGlassMiniTag];
    if (!mini) {
        mini = [[GlassMiniPlayerView alloc] initWithTabBarController:self];
        [self.view addSubview:mini];
        gMiniPlayer = mini;
        [mini refreshContent];
    }
    [mini layoutAndUpdateVisibility];
}

%end

static UIImage *GMPencilIcon(UIColor *color) {
    CGSize sz = CGSizeMake(16.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    CGContextSetLineWidth(c, 1.55f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    // Diagonal pencil body + tip
    CGContextMoveToPoint(c, 10.6f, 2.4f);
    CGContextAddLineToPoint(c, 13.6f, 5.4f);
    CGContextAddLineToPoint(c, 5.6f, 13.4f);
    CGContextAddLineToPoint(c, 2.2f, 13.8f);
    CGContextAddLineToPoint(c, 2.6f, 10.4f);
    CGContextClosePath(c);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 8.9f, 4.1f);
    CGContextAddLineToPoint(c, 11.9f, 7.1f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static void GMDrawImageAspectFillInRect(UIImage *img, CGRect rect) {
    if (!img) return;
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSaveGState(c);
    CGContextClipToRect(c, rect);
    CGSize src = img.size;
    if (src.width > 0.0f && src.height > 0.0f) {
        CGFloat sc = MAX(rect.size.width / src.width, rect.size.height / src.height);
        CGFloat dw = src.width * sc;
        CGFloat dh = src.height * sc;
        [img drawInRect:CGRectMake(rect.origin.x + (rect.size.width - dw) * 0.5f,
                                   rect.origin.y + (rect.size.height - dh) * 0.5f,
                                   dw, dh)];
    } else {
        [img drawInRect:rect];
    }
    CGContextRestoreGState(c);
}

static NSArray *GMCollectPlaylistArtworks(MPMediaPlaylist *pl, CGSize tileSize) {
    NSMutableArray *imgs = [NSMutableArray array];
    if (!pl) return imgs;
    NSArray *items = pl.items;
    NSMutableSet *seenAlbumIDs = [NSMutableSet set];
    NSUInteger limit = MIN(items.count, (NSUInteger)60);
    for (NSUInteger i = 0; i < limit && imgs.count < 4; i++) {
        MPMediaItem *it = [items objectAtIndex:i];
        NSNumber *albID = [it valueForProperty:MPMediaItemPropertyAlbumPersistentID];
        if (albID && [albID unsignedLongLongValue] != 0) {
            if ([seenAlbumIDs containsObject:albID]) continue;
            [seenAlbumIDs addObject:albID];
        }
        MPMediaItemArtwork *aw = [it valueForProperty:MPMediaItemPropertyArtwork];
        if (!aw) continue;
        UIImage *img = [aw imageWithSize:tileSize];
        if (img) [imgs addObject:img];
    }
    return imgs;
}

static NSUInteger gPlaylistCoverRevision = 0;

static NSString *GMCustomCoversDirectory(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *prefDir = @"/var/mobile/Library/Preferences/Music18Covers";
    BOOL isDir = NO;
    if ([fm fileExistsAtPath:prefDir isDirectory:&isDir] && isDir) return prefDir;
    if ([fm createDirectoryAtPath:prefDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        return prefDir;
    }
    NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docDir = (docs.count > 0) ? [[docs objectAtIndex:0] stringByAppendingPathComponent:@"Music18Covers"] : NSTemporaryDirectory();
    [fm createDirectoryAtPath:docDir withIntermediateDirectories:YES attributes:nil error:nil];
    return docDir;
}

static NSString *GMCustomCoverPathForPlaylist(MPMediaPlaylist *pl, NSString *fallbackName) {
    NSNumber *plPID = pl ? [pl valueForProperty:MPMediaPlaylistPropertyPersistentID] : nil;
    NSString *key = nil;
    if (plPID && [plPID unsignedLongLongValue] != 0) {
        key = [NSString stringWithFormat:@"pl_%llu.jpg", [plPID unsignedLongLongValue]];
    } else {
        NSString *name = pl ? [pl valueForProperty:MPMediaPlaylistPropertyName] : fallbackName;
        if (name.length == 0) name = @"default";
        NSCharacterSet *bad = [[NSCharacterSet alphanumericCharacterSet] invertedSet];
        NSString *safe = [[name componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@"_"];
        key = [NSString stringWithFormat:@"pln_%@.jpg", safe];
    }
    return [GMCustomCoversDirectory() stringByAppendingPathComponent:key];
}

static UIImage *GMLoadCustomPlaylistCover(MPMediaPlaylist *pl, NSString *fallbackName) {
    NSString *path = GMCustomCoverPathForPlaylist(pl, fallbackName);
    if (!path || ![[NSFileManager defaultManager] fileExistsAtPath:path]) return nil;
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (data.length == 0) return nil;
    return [UIImage imageWithData:data];
}

static BOOL GMSaveCustomPlaylistCover(UIImage *image, MPMediaPlaylist *pl, NSString *fallbackName) {
    if (!image) return NO;
    // Downscale cleanly to max 640px so hero & thumbnails stay crisp with tiny disk/RAM footprint
    CGSize src = image.size;
    CGFloat maxSide = 640.0f;
    CGSize target = src;
    if (src.width > maxSide || src.height > maxSide) {
        CGFloat sc = maxSide / MAX(src.width, src.height);
        target = CGSizeMake(floorf((float)(src.width * sc)), floorf((float)(src.height * sc)));
    }
    UIGraphicsBeginImageContextWithOptions(target, YES, 1.0f);
    [image drawInRect:CGRectMake(0.0f, 0.0f, target.width, target.height)];
    UIImage *normalized = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    NSData *jpg = UIImageJPEGRepresentation(normalized ? normalized : image, 0.86f);
    if (jpg.length == 0) return NO;
    NSString *path = GMCustomCoverPathForPlaylist(pl, fallbackName);
    BOOL ok = [jpg writeToFile:path atomically:YES];
    if (ok) gPlaylistCoverRevision += 1;
    return ok;
}

static void GMDeleteCustomPlaylistCover(MPMediaPlaylist *pl, NSString *fallbackName) {
    NSString *path = GMCustomCoverPathForPlaylist(pl, fallbackName);
    if (path && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    }
    gPlaylistCoverRevision += 1;
}

static UIImage *GMCameraBadgeIcon(UIColor *color) {
    CGSize sz = CGSizeMake(15.0f, 15.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];
    CGContextSetLineWidth(c, 1.35f);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1.5f, 4.2f, 12.0f, 8.6f) cornerRadius:2.2f];
    [body stroke];
    CGContextMoveToPoint(c, 4.8f, 4.2f);
    CGContextAddLineToPoint(c, 5.8f, 2.3f);
    CGContextAddLineToPoint(c, 9.2f, 2.3f);
    CGContextAddLineToPoint(c, 10.2f, 4.2f);
    CGContextStrokePath(c);
    CGContextStrokeEllipseInRect(c, CGRectMake(5.3f, 6.3f, 4.4f, 4.4f));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMRenderPlaylistCollage(MPMediaPlaylist *pl, CGSize size, CGFloat cornerRadius, BOOL drawRim) {
    UIImage *customImg = GMLoadCustomPlaylistCover(pl, nil);
    NSArray *arts = nil;
    if (!customImg) {
        CGSize tileSz = CGSizeMake(MAX(48.0f, ceilf((float)(size.width * 0.55f))),
                                   MAX(48.0f, ceilf((float)(size.height * 0.55f))));
        arts = GMCollectPlaylistArtworks(pl, tileSz);
    }

    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0f);
    [[UIColor blackColor] setFill];
    UIRectFill(CGRectMake(0.0f, 0.0f, size.width, size.height));

    CGRect bounds = CGRectMake(0.0f, 0.0f, size.width, size.height);
    UIBezierPath *clip = nil;
    if (cornerRadius > 0.0f) {
        clip = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:cornerRadius];
        [clip addClip];
    }

    if (customImg) {
        GMDrawImageAspectFillInRect(customImg, bounds);
    } else if (arts.count == 0) {
        [[UIColor colorWithRed:0.13f green:0.13f blue:0.16f alpha:1.0f] setFill];
        UIRectFill(bounds);
        UIImage *fb = (size.width <= 60.0f) ? GMFallbackSongThumb() : GMFallbackArtwork();
        GMDrawImageAspectFillInRect(fb, bounds);
    } else if (arts.count == 1) {
        GMDrawImageAspectFillInRect([arts objectAtIndex:0], bounds);
    } else {
        CGFloat hw = ceilf((float)(size.width * 0.5f));
        CGFloat hh = ceilf((float)(size.height * 0.5f));
        UIImage *i0 = [arts objectAtIndex:0];
        UIImage *i1 = [arts objectAtIndex:1];
        UIImage *i2 = (arts.count >= 3) ? [arts objectAtIndex:2] : i1;
        UIImage *i3 = (arts.count >= 4) ? [arts objectAtIndex:3] : i0;
        GMDrawImageAspectFillInRect(i0, CGRectMake(0.0f, 0.0f, hw, hh));
        GMDrawImageAspectFillInRect(i1, CGRectMake(hw, 0.0f, size.width - hw, hh));
        GMDrawImageAspectFillInRect(i2, CGRectMake(0.0f, hh, hw, size.height - hh));
        GMDrawImageAspectFillInRect(i3, CGRectMake(hw, hh, size.width - hw, size.height - hh));
    }

    if (drawRim && clip) {
        [[UIColor colorWithWhite:1.0f alpha:0.14f] setStroke];
        clip.lineWidth = 0.8f;
        [clip stroke];
    }

    UIImage *outImg = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return outImg;
}

static MPMediaPlaylist *GMFindPlaylistByName(NSString *name) {
    if (name.length == 0) return nil;
    static NSDictionary *sPlByName = nil;
    static CFAbsoluteTime sPlCacheTime = 0.0;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (!sPlByName || (now - sPlCacheTime) > 2.5) {
        NSMutableDictionary *map = [NSMutableDictionary dictionary];
        MPMediaQuery *q = [MPMediaQuery playlistsQuery];
        for (MPMediaPlaylist *pl in q.collections) {
            NSString *n = [pl valueForProperty:MPMediaPlaylistPropertyName];
            if (n.length > 0 && ![map objectForKey:n]) {
                [map setObject:pl forKey:n];
            }
        }
        sPlByName = map;
        sPlCacheTime = now;
    }
    return [sPlByName objectForKey:name];
}

// ============================================================================
// Apple Music Dark Mode Artwork Row (Songs & Albums — Async Cached, 60 FPS)
// ============================================================================
@interface GlassSongRowView : UIView
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIImageView *chevronView;
@property (nonatomic, strong) UIView *sepLine;
@property (nonatomic, strong) NSString *lastCacheSig;
@property (nonatomic, assign) NSUInteger loadGen;
- (void)configureWithMediaItem:(MPMediaItem *)item isAlbum:(BOOL)isAlbum fallbackTitle:(NSString *)fbTitle fallbackSubtitle:(NSString *)fbSub;
- (void)configureWithPlaylist:(MPMediaPlaylist *)pl fallbackTitle:(NSString *)fbTitle;
- (void)setHighlightedState:(BOOL)highlighted;
@end

@implementation GlassSongRowView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassSongRowTag;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.userInteractionEnabled = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.thumbView = [[UIImageView alloc] initWithFrame:CGRectMake(12.0f, 6.0f, 42.0f, 42.0f)];
        self.thumbView.opaque = YES;
        self.thumbView.backgroundColor = [UIColor blackColor];
        self.thumbView.contentMode = UIViewContentModeScaleToFill;
        self.thumbView.image = GMFallbackSongThumb();
        [self addSubview:self.thumbView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(64.0f, 8.0f, frame.size.width - 96.0f, 20.0f)];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:15.0f];
        self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:self.titleLabel];

        self.artistLabel = [[UILabel alloc] initWithFrame:CGRectMake(64.0f, 28.0f, frame.size.width - 96.0f, 17.0f)];
        self.artistLabel.backgroundColor = [UIColor clearColor];
        self.artistLabel.textColor = GMSecondaryGrayColor();
        self.artistLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:12.5f];
        self.artistLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:self.artistLabel];

        self.chevronView = [[UIImageView alloc] initWithImage:GMModernChevronImage()];
        self.chevronView.contentMode = UIViewContentModeCenter;
        self.chevronView.hidden = YES;
        [self addSubview:self.chevronView];

        self.sepLine = [[UIView alloc] initWithFrame:CGRectMake(64.0f, frame.size.height - 0.5f, frame.size.width - 64.0f, 0.5f)];
        self.sepLine.backgroundColor = [UIColor colorWithWhite:0.15f alpha:1.0f];
        [self addSubview:self.sepLine];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat thumbSz = (h >= 50.0f) ? 42.0f : 36.0f;
    CGFloat thumbY = floorf((float)((h - thumbSz) * 0.5f));
    CGFloat textX = 12.0f + thumbSz + 10.0f;
    CGFloat rightPad = self.chevronView.hidden ? 18.0f : 32.0f;
    CGFloat textW = MAX(80.0f, w - textX - rightPad);

    CGRect thumbF = CGRectMake(12.0f, thumbY, thumbSz, thumbSz);
    if (!CGRectEqualToRect(self.thumbView.frame, thumbF)) {
        self.thumbView.frame = thumbF;
    }

    CGRect chevF = CGRectMake(w - 24.0f, floorf((float)((h - 16.0f) * 0.5f)), 10.0f, 16.0f);
    if (!CGRectEqualToRect(self.chevronView.frame, chevF)) {
        self.chevronView.frame = chevF;
    }

    CGFloat titleY = floorf((float)((h - 37.0f) * 0.5f));
    if (titleY < 4.0f) titleY = 4.0f;
    CGFloat artistY = titleY + 20.0f;
    CGRect titleF = CGRectMake(textX, titleY, textW, 20.0f);
    CGRect artistF = CGRectMake(textX, artistY, textW, 17.0f);
    if (!CGRectEqualToRect(self.titleLabel.frame, titleF)) {
        self.titleLabel.frame = titleF;
    }
    if (!CGRectEqualToRect(self.artistLabel.frame, artistF)) {
        self.artistLabel.frame = artistF;
    }

    CGRect sepF = CGRectMake(textX, h - 0.5f, MAX(0.0f, w - textX), 0.5f);
    if (!CGRectEqualToRect(self.sepLine.frame, sepF)) {
        self.sepLine.frame = sepF;
    }
}

- (void)setHighlightedState:(BOOL)highlighted {
    self.backgroundColor = highlighted ? GMDarkSurfaceColor() : [UIColor blackColor];
}

- (void)configureWithMediaItem:(MPMediaItem *)item isAlbum:(BOOL)isAlbum fallbackTitle:(NSString *)fbTitle fallbackSubtitle:(NSString *)fbSub {
    GMInitThumbPipelineOnce();
    if (!self.chevronView.hidden) {
        self.chevronView.hidden = YES;
        [self setNeedsLayout];
    }
    NSNumber *itemPID = item ? [item valueForProperty:MPMediaItemPropertyPersistentID] : nil;
    NSNumber *albumID = item ? [item valueForProperty:MPMediaItemPropertyAlbumPersistentID] : nil;
    NSString *sig = [NSString stringWithFormat:@"%d_%@_%@", isAlbum ? 1 : 0, (albumID ? albumID : @"0"), (itemPID ? itemPID : @"0")];

    // Fast path: already displaying this exact item/album
    if (self.lastCacheSig && [sig isEqualToString:self.lastCacheSig]) {
        if (!isAlbum && itemPID) {
            MPAVController *player = GMGetPlayer(nil);
            MPAVItem *curAV = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
            MPMediaItem *curMI = (curAV && [curAV respondsToSelector:@selector(mediaItem)]) ? [curAV mediaItem] : nil;
            NSNumber *curPID = curMI ? [curMI valueForProperty:MPMediaItemPropertyPersistentID] : nil;
            BOOL isPlayingThis = (curPID && [itemPID isEqual:curPID]);
            self.titleLabel.textColor = isPlayingThis ? GMAppleMusicRed() : [UIColor whiteColor];
        } else {
            self.titleLabel.textColor = [UIColor whiteColor];
        }
        return;
    }

    self.lastCacheSig = sig;
    self.loadGen += 1;
    NSUInteger myGen = self.loadGen;

    if (!item) {
        self.titleLabel.text = fbTitle ? fbTitle : @"";
        self.artistLabel.text = fbSub ? fbSub : @"";
        self.titleLabel.textColor = [UIColor whiteColor];
        self.thumbView.image = GMFallbackSongThumb();
        return;
    }

    NSString *title = nil;
    NSString *subtitle = nil;
    if (isAlbum) {
        title = [item valueForProperty:MPMediaItemPropertyAlbumTitle];
        if (title.length == 0) title = fbTitle;
        subtitle = [item valueForProperty:MPMediaItemPropertyAlbumArtist];
        if (subtitle.length == 0) subtitle = [item valueForProperty:MPMediaItemPropertyArtist];
        if (subtitle.length == 0) subtitle = fbSub;
        self.titleLabel.textColor = [UIColor whiteColor];
    } else {
        title = [item valueForProperty:MPMediaItemPropertyTitle];
        if (title.length == 0) title = fbTitle;
        subtitle = [item valueForProperty:MPMediaItemPropertyArtist];
        if (subtitle.length == 0) subtitle = fbSub;

        MPAVController *player = GMGetPlayer(nil);
        MPAVItem *curAV = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
        MPMediaItem *curMI = (curAV && [curAV respondsToSelector:@selector(mediaItem)]) ? [curAV mediaItem] : nil;
        NSNumber *curPID = curMI ? [curMI valueForProperty:MPMediaItemPropertyPersistentID] : nil;
        BOOL isPlayingThis = (itemPID && curPID && [itemPID isEqual:curPID]);
        self.titleLabel.textColor = isPlayingThis ? GMAppleMusicRed() : [UIColor whiteColor];
    }

    self.titleLabel.text = (title.length > 0) ? title : @"Unknown";
    self.artistLabel.text = (subtitle.length > 0) ? subtitle : @"";

    NSNumber *cacheKey = (albumID && [albumID unsignedLongLongValue] != 0) ? albumID : itemPID;
    if (cacheKey) {
        UIImage *cached = [gSongThumbCache objectForKey:cacheKey];
        if (cached) {
            self.thumbView.image = cached;
            return;
        }
    }

    self.thumbView.image = GMFallbackSongThumb();
    MPMediaItemArtwork *artwork = [item valueForProperty:MPMediaItemPropertyArtwork];
    if (!artwork) return;

    __weak GlassSongRowView *weakSelf = self;
    dispatch_async(gThumbQueue, ^{
        GlassSongRowView *checkSelf = weakSelf;
        if (!checkSelf || checkSelf.loadGen != myGen) return;

        UIImage *raw = [artwork imageWithSize:CGSizeMake(44.0f, 44.0f)];
        if (!raw) return;
        UIImage *rounded = GMPreRoundedSongThumb(raw, 42.0f, 5.5f);
        if (!rounded) return;

        if (cacheKey) {
            [gSongThumbCache setObject:rounded forKey:cacheKey];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            GlassSongRowView *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGen != myGen) return;
            strongSelf.thumbView.image = rounded;
        });
    });
}

- (void)configureWithPlaylist:(MPMediaPlaylist *)pl fallbackTitle:(NSString *)fbTitle {
    GMInitThumbPipelineOnce();
    if (self.chevronView.hidden) {
        self.chevronView.hidden = NO;
        [self setNeedsLayout];
    }
    NSNumber *plPID = pl ? [pl valueForProperty:MPMediaPlaylistPropertyPersistentID] : nil;
    NSString *name = pl ? [pl valueForProperty:MPMediaPlaylistPropertyName] : nil;
    if (name.length == 0) name = fbTitle;
    NSInteger count = pl ? (NSInteger)pl.items.count : 0;

    NSString *sig = [NSString stringWithFormat:@"PL_%@_%ld_%lu", (plPID ? plPID : (name ? name : @"0")), (long)count, (unsigned long)gPlaylistCoverRevision];
    self.titleLabel.text = (name.length > 0) ? name : @"Playlist";
    self.titleLabel.textColor = [UIColor whiteColor];
    self.artistLabel.text = [NSString stringWithFormat:@"%ld bài hát", (long)count];

    if (self.lastCacheSig && [sig isEqualToString:self.lastCacheSig]) {
        return;
    }
    self.lastCacheSig = sig;
    self.loadGen += 1;
    NSUInteger myGen = self.loadGen;

    NSString *cacheKey = [NSString stringWithFormat:@"PLTHUMB_%@_%ld_%lu", (plPID ? plPID : (name ? name : @"0")), (long)count, (unsigned long)gPlaylistCoverRevision];
    UIImage *cached = [gSongThumbCache objectForKey:cacheKey];
    if (cached) {
        self.thumbView.image = cached;
        return;
    }

    self.thumbView.image = GMFallbackSongThumb();
    if (!pl) return;

    __weak GlassSongRowView *weakSelf = self;
    dispatch_async(gThumbQueue, ^{
        GlassSongRowView *checkSelf = weakSelf;
        if (!checkSelf || checkSelf.loadGen != myGen) return;
        UIImage *collage = GMRenderPlaylistCollage(pl, CGSizeMake(42.0f, 42.0f), 5.5f, YES);
        if (!collage) return;
        [gSongThumbCache setObject:collage forKey:cacheKey];
        dispatch_async(dispatch_get_main_queue(), ^{
            GlassSongRowView *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGen != myGen) return;
            strongSelf.thumbView.image = collage;
        });
    });
}

@end

// ============================================================================
// Apple Music Unified Flat Row (Artists, Playlists, All Songs, More Tab)
// ============================================================================
static UIImage *GMPlusCircleIcon(UIColor *col) {
    CGSize sz = CGSizeMake(22.0f, 22.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [col setStroke];
    CGContextSetLineWidth(c, 2.0f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextMoveToPoint(c, 11.0f, 5.0f);  CGContextAddLineToPoint(c, 11.0f, 17.0f);
    CGContextMoveToPoint(c, 5.0f, 11.0f);  CGContextAddLineToPoint(c, 17.0f, 11.0f);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *GMRightChevronIcon(void) {
    static UIImage *sChev = nil;
    if (sChev) return sChev;
    CGSize sz = CGSizeMake(12.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [[UIColor colorWithWhite:0.32f alpha:1.0f] setStroke];
    CGContextSetLineWidth(c, 1.8f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextMoveToPoint(c, 3.5f, 3.0f);
    CGContextAddLineToPoint(c, 8.5f, 8.0f);
    CGContextAddLineToPoint(c, 3.5f, 13.0f);
    CGContextStrokePath(c);
    sChev = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sChev;
}

@interface GlassSimpleRowView : UIView
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *chevronView;
@property (nonatomic, strong) UIView *sepLine;
@property (nonatomic, assign) BOOL hasIcon;
@property (nonatomic, assign) BOOL hasSubtitle;
@property (nonatomic, assign) BOOL hasChevron;
- (void)configureWithTitle:(NSString *)title subtitle:(NSString *)subtitle icon:(UIImage *)icon isAccent:(BOOL)isAccent showChevron:(BOOL)showChevron;
- (void)setHighlightedState:(BOOL)highlighted;
@end

@implementation GlassSimpleRowView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassSimpleRowTag;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.userInteractionEnabled = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.iconView = [[UIImageView alloc] initWithFrame:CGRectMake(14.0f, 11.0f, 22.0f, 22.0f)];
        self.iconView.contentMode = UIViewContentModeScaleAspectFit;
        self.iconView.hidden = YES;
        [self addSubview:self.iconView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 12.0f, frame.size.width - 48.0f, 21.0f)];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:15.5f];
        self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 28.0f, frame.size.width - 48.0f, 16.0f)];
        self.subtitleLabel.backgroundColor = [UIColor clearColor];
        self.subtitleLabel.textColor = GMSecondaryGrayColor();
        self.subtitleLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:12.5f];
        self.subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        self.subtitleLabel.hidden = YES;
        [self addSubview:self.subtitleLabel];

        self.chevronView = [[UIImageView alloc] initWithFrame:CGRectMake(frame.size.width - 24.0f, 14.0f, 12.0f, 16.0f)];
        self.chevronView.image = GMRightChevronIcon();
        self.chevronView.hidden = YES;
        [self addSubview:self.chevronView];

        self.sepLine = [[UIView alloc] initWithFrame:CGRectMake(16.0f, frame.size.height - 0.5f, frame.size.width - 16.0f, 0.5f)];
        self.sepLine.backgroundColor = [UIColor colorWithWhite:0.15f alpha:1.0f];
        [self addSubview:self.sepLine];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat textX = self.hasIcon ? 48.0f : 16.0f;
    CGFloat rightPad = self.hasChevron ? 30.0f : 26.0f;
    CGFloat textW = MAX(80.0f, w - textX - rightPad);

    if (self.hasIcon) {
        CGRect iconF = CGRectMake(14.0f, floorf((float)((h - 22.0f) * 0.5f)), 22.0f, 22.0f);
        if (!CGRectEqualToRect(self.iconView.frame, iconF)) self.iconView.frame = iconF;
    }

    if (self.hasSubtitle) {
        CGFloat ty = floorf((float)((h - 37.0f) * 0.5f));
        if (ty < 4.0f) ty = 4.0f;
        CGRect tf = CGRectMake(textX, ty, textW, 20.0f);
        CGRect sf = CGRectMake(textX, ty + 20.0f, textW, 17.0f);
        if (!CGRectEqualToRect(self.titleLabel.frame, tf)) self.titleLabel.frame = tf;
        if (!CGRectEqualToRect(self.subtitleLabel.frame, sf)) self.subtitleLabel.frame = sf;
    } else {
        CGRect tf = CGRectMake(textX, floorf((float)((h - 21.0f) * 0.5f)), textW, 21.0f);
        if (!CGRectEqualToRect(self.titleLabel.frame, tf)) self.titleLabel.frame = tf;
    }

    if (self.hasChevron) {
        CGRect cf = CGRectMake(w - 22.0f, floorf((float)((h - 16.0f) * 0.5f)), 12.0f, 16.0f);
        if (!CGRectEqualToRect(self.chevronView.frame, cf)) self.chevronView.frame = cf;
    }

    CGRect sepF = CGRectMake(textX, h - 0.5f, MAX(0.0f, w - textX), 0.5f);
    if (!CGRectEqualToRect(self.sepLine.frame, sepF)) self.sepLine.frame = sepF;
}

- (void)setHighlightedState:(BOOL)highlighted {
    self.backgroundColor = highlighted ? GMDarkSurfaceColor() : [UIColor blackColor];
}

- (void)configureWithTitle:(NSString *)title subtitle:(NSString *)subtitle icon:(UIImage *)icon isAccent:(BOOL)isAccent showChevron:(BOOL)showChevron {
    self.titleLabel.text = title ? title : @"";
    self.titleLabel.textColor = isAccent ? GMAppleMusicRed() : [UIColor whiteColor];

    BOOL wantIcon = (icon != nil);
    BOOL wantSub = (subtitle.length > 0);
    self.iconView.image = icon;
    self.iconView.hidden = !wantIcon;
    self.subtitleLabel.text = wantSub ? subtitle : @"";
    self.subtitleLabel.hidden = !wantSub;
    self.chevronView.hidden = !showChevron;

    if (self.hasIcon != wantIcon || self.hasSubtitle != wantSub || self.hasChevron != showChevron) {
        self.hasIcon = wantIcon;
        self.hasSubtitle = wantSub;
        self.hasChevron = showChevron;
        [self setNeedsLayout];
    }
}

@end

// ============================================================================
// Apple Music Album Detail Track Row (Track # | Title | Duration on Pure Black)
// ============================================================================
@interface GlassAlbumTrackRowView : UIView
@property (nonatomic, strong) UILabel *numLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *durLabel;
@property (nonatomic, strong) UIView *sepLine;
- (void)configureWithMediaItem:(MPMediaItem *)item fallbackNum:(NSString *)fbNum fallbackTitle:(NSString *)fbTitle fallbackDuration:(NSString *)fbDur;
- (void)setHighlightedState:(BOOL)highlighted;
@end

@implementation GlassAlbumTrackRowView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassAlbumTrackTag;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.userInteractionEnabled = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.numLabel = [[UILabel alloc] initWithFrame:CGRectMake(8.0f, 11.0f, 30.0f, 22.0f)];
        self.numLabel.backgroundColor = [UIColor clearColor];
        self.numLabel.textColor = GMSecondaryGrayColor();
        self.numLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:14.5f];
        self.numLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:self.numLabel];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(44.0f, 11.0f, frame.size.width - 102.0f, 22.0f)];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:15.5f];
        self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:self.titleLabel];

        self.durLabel = [[UILabel alloc] initWithFrame:CGRectMake(frame.size.width - 54.0f, 11.0f, 40.0f, 22.0f)];
        self.durLabel.backgroundColor = [UIColor clearColor];
        self.durLabel.textColor = GMSecondaryGrayColor();
        self.durLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:13.0f];
        self.durLabel.textAlignment = NSTextAlignmentRight;
        [self addSubview:self.durLabel];

        self.sepLine = [[UIView alloc] initWithFrame:CGRectMake(44.0f, frame.size.height - 0.5f, frame.size.width - 44.0f, 0.5f)];
        self.sepLine.backgroundColor = [UIColor colorWithWhite:0.15f alpha:1.0f];
        [self addSubview:self.sepLine];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat y = floorf((float)((h - 22.0f) * 0.5f));
    CGRect nf = CGRectMake(8.0f, y, 30.0f, 22.0f);
    CGRect df = CGRectMake(w - 54.0f, y, 40.0f, 22.0f);
    CGRect tf = CGRectMake(44.0f, y, MAX(80.0f, w - 102.0f), 22.0f);
    CGRect sf = CGRectMake(44.0f, h - 0.5f, MAX(0.0f, w - 44.0f), 0.5f);
    if (!CGRectEqualToRect(self.numLabel.frame, nf)) self.numLabel.frame = nf;
    if (!CGRectEqualToRect(self.durLabel.frame, df)) self.durLabel.frame = df;
    if (!CGRectEqualToRect(self.titleLabel.frame, tf)) self.titleLabel.frame = tf;
    if (!CGRectEqualToRect(self.sepLine.frame, sf)) self.sepLine.frame = sf;
}

- (void)setHighlightedState:(BOOL)highlighted {
    self.backgroundColor = highlighted ? GMDarkSurfaceColor() : [UIColor blackColor];
}

- (void)configureWithMediaItem:(MPMediaItem *)item fallbackNum:(NSString *)fbNum fallbackTitle:(NSString *)fbTitle fallbackDuration:(NSString *)fbDur {
    NSNumber *trackNum = item ? [item valueForProperty:MPMediaItemPropertyAlbumTrackNumber] : nil;
    if (trackNum && [trackNum integerValue] > 0) {
        self.numLabel.text = [NSString stringWithFormat:@"%ld", (long)[trackNum integerValue]];
    } else {
        self.numLabel.text = (fbNum.length > 0) ? fbNum : @"•";
    }

    NSString *title = item ? [item valueForProperty:MPMediaItemPropertyTitle] : nil;
    if (title.length == 0) title = fbTitle;
    self.titleLabel.text = (title.length > 0) ? title : @"Unknown";

    double dur = item ? [[item valueForProperty:MPMediaItemPropertyPlaybackDuration] doubleValue] : 0.0;
    if (dur > 0.0) {
        self.durLabel.text = GMFormatTime(dur, NO);
    } else {
        self.durLabel.text = (fbDur.length > 0) ? fbDur : @"";
    }

    MPAVController *player = GMGetPlayer(nil);
    MPAVItem *curAV = (player && [player respondsToSelector:@selector(currentItem)]) ? [player currentItem] : nil;
    MPMediaItem *curMI = (curAV && [curAV respondsToSelector:@selector(mediaItem)]) ? [curAV mediaItem] : nil;
    NSNumber *itemPID = item ? [item valueForProperty:MPMediaItemPropertyPersistentID] : nil;
    NSNumber *curPID = curMI ? [curMI valueForProperty:MPMediaItemPropertyPersistentID] : nil;
    BOOL isPlayingThis = (itemPID && curPID && [itemPID isEqual:curPID]);
    self.titleLabel.textColor = isPlayingThis ? GMAppleMusicRed() : [UIColor whiteColor];
    self.numLabel.textColor = isPlayingThis ? GMAppleMusicRed() : GMSecondaryGrayColor();
}

@end

// ============================================================================
// Apple Music Play + Shuffle Pill Buttons Row (Replaces Legacy Shuffle Row)
// In Playlist Edit mode, swaps Play/Shuffle for a clean "Quay lại Playlist" pill.
// ============================================================================
static const char kGMPlaylistOverlayKey = 0;

@interface GlassPlayShuffleRowView : UIView
@property (nonatomic, assign) UITableViewCell *parentCell;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *returnButton;
- (void)syncModeForParentTable;
@end

@implementation GlassPlayShuffleRowView

- (id)initWithFrame:(CGRect)frame cell:(UITableViewCell *)cell {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassPlayShuffleTag;
        self.parentCell = cell;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.playButton = [self makeActionPillWithTitle:@" Phát"
                                                  image:GMPlayIconTinted(13.0f, GMAppleMusicRed())
                                                 action:@selector(onPlayTapped)];
        [self addSubview:self.playButton];

        self.shuffleButton = [self makeActionPillWithTitle:@" Xáo trộn"
                                                     image:GMShuffleIcon(GMAppleMusicRed())
                                                    action:@selector(onShuffleTapped)];
        [self addSubview:self.shuffleButton];

        self.returnButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.returnButton.backgroundColor = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.18f];
        self.returnButton.layer.cornerRadius = 9.0f;
        self.returnButton.layer.borderWidth = 0.5f;
        self.returnButton.layer.borderColor = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.45f].CGColor;
        self.returnButton.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
        [self.returnButton setTitle:@"Quay lại Playlist" forState:UIControlStateNormal];
        [self.returnButton setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
        [self.returnButton setTitleColor:[UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f] forState:UIControlStateHighlighted];
        [self.returnButton addTarget:self action:@selector(onReturnToPlaylistTapped) forControlEvents:UIControlEventTouchUpInside];
        self.returnButton.hidden = YES;
        [self addSubview:self.returnButton];
    }
    return self;
}

- (UIButton *)makeActionPillWithTitle:(NSString *)title image:(UIImage *)img action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.backgroundColor = GMDarkSurfaceColor();
    btn.layer.cornerRadius = 9.0f;
    btn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f] forState:UIControlStateHighlighted];
    [btn setImage:img forState:UIControlStateNormal];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIView *)findPlaylistOverlayView {
    UITableView *tv = [self findParentTableView];
    if (!tv) return nil;
    UIView *ov = objc_getAssociatedObject(tv, &kGMPlaylistOverlayKey);
    if (ov) return ov;
    UIView *p = tv.superview;
    for (int depth = 0; depth < 3 && p; depth++) {
        UIView *found = [p viewWithTag:kGlassAZOverlayTag];
        if (found) return found;
        p = p.superview;
    }
    return nil;
}

- (void)syncModeForParentTable {
    BOOL inPlaylistEdit = ([self findPlaylistOverlayView] != nil);
    if (self.playButton.hidden != inPlaylistEdit) self.playButton.hidden = inPlaylistEdit;
    if (self.shuffleButton.hidden != inPlaylistEdit) self.shuffleButton.hidden = inPlaylistEdit;
    if (self.returnButton.hidden != !inPlaylistEdit) self.returnButton.hidden = !inPlaylistEdit;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window) [self syncModeForParentTable];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self syncModeForParentTable];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat padX = 12.0f;
    CGFloat gap = 10.0f;
    CGFloat btnW = floorf((float)((w - padX * 2.0f - gap) * 0.5f));
    CGFloat btnH = MIN(38.0f, MAX(32.0f, h - 8.0f));
    CGFloat btnY = floorf((float)((h - btnH) * 0.5f));

    CGRect playF = CGRectMake(padX, btnY, btnW, btnH);
    CGRect shufF = CGRectMake(padX + btnW + gap, btnY, btnW, btnH);
    CGRect retF  = CGRectMake(padX, btnY, MAX(40.0f, w - padX * 2.0f), btnH);
    if (!CGRectEqualToRect(self.playButton.frame, playF)) self.playButton.frame = playF;
    if (!CGRectEqualToRect(self.shuffleButton.frame, shufF)) self.shuffleButton.frame = shufF;
    if (!CGRectEqualToRect(self.returnButton.frame, retF)) self.returnButton.frame = retF;
}

- (void)onReturnToPlaylistTapped {
    UIView *ov = [self findPlaylistOverlayView];
    SEL sel = NSSelectorFromString(@"onReturnFromNativeEdit");
    if (ov && [ov respondsToSelector:sel]) {
        ((void (*)(id, SEL))objc_msgSend)(ov, sel);
    }
}

- (UITableView *)findParentTableView {
    UIView *v = self.parentCell ? self.parentCell.superview : self.superview;
    while (v) {
        if ([v isKindOfClass:[UITableView class]]) return (UITableView *)v;
        v = v.superview;
    }
    return nil;
}

- (void)onShuffleTapped {
    UITableView *tv = [self findParentTableView];
    if (!tv || !self.parentCell) return;
    NSIndexPath *ip = [tv indexPathForCell:self.parentCell];
    if (ip && [tv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) {
        [tv.delegate tableView:tv didSelectRowAtIndexPath:ip];
    }
}

- (void)onPlayTapped {
    MPAVController *player = GMGetPlayer(nil);
    if (player && [player respondsToSelector:@selector(setShuffleType:)]) {
        [player setShuffleType:0];
    }
    UITableView *tv = [self findParentTableView];
    if (!tv || !self.parentCell) return;
    if (![tv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) return;

    NSIndexPath *actionIP = [tv indexPathForCell:self.parentCell];
    NSIndexPath *targetIP = nil;
    if (actionIP) {
        NSInteger secs = [tv numberOfSections];
        if (actionIP.row + 1 < [tv numberOfRowsInSection:actionIP.section]) {
            targetIP = [NSIndexPath indexPathForRow:(actionIP.row + 1) inSection:actionIP.section];
        } else {
            for (NSInteger s = actionIP.section + 1; s < secs; s++) {
                if ([tv numberOfRowsInSection:s] > 0) {
                    targetIP = [NSIndexPath indexPathForRow:0 inSection:s];
                    break;
                }
            }
        }
    }
    if (targetIP) {
        [tv.delegate tableView:tv didSelectRowAtIndexPath:targetIP];
    }
}

@end

// ============================================================================
// Runtime Subclass Patcher for ALL IUTableCellConfiguration Subclasses
// Fixes black/shadowed text & bright white bevel separators across EVERY tab!
// ============================================================================
static BOOL GMClassOverridesSelector(Class cls, SEL sel) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    BOOL found = NO;
    for (unsigned int i = 0; i < count; i++) {
        if (method_getName(methods[i]) == sel) {
            found = YES;
            break;
        }
    }
    if (methods) free(methods);
    return found;
}

static id GMCellCfgBackgroundColor(id self, SEL _cmd) {
    return [UIColor blackColor];
}

static id GMCellCfgLabelColor(id self, SEL _cmd, unsigned index, unsigned modifiers) {
    if (index == 0) return [UIColor whiteColor];
    return GMSecondaryGrayColor();
}

static id GMCellCfgShadowColor(id self, SEL _cmd, unsigned index, unsigned modifiers) {
    return [UIColor clearColor];
}

static const char kGMTintedIconKey = 0;

static UIImage *GMTintMaskImage(UIImage *src, UIColor *color) {
    if (!src || !src.CGImage) return src;
    CGSize sz = src.size;
    if (sz.width <= 0.0f || sz.height <= 0.0f) return src;
    UIGraphicsBeginImageContextWithOptions(sz, NO, src.scale);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(c, 0.0f, sz.height);
    CGContextScaleCTM(c, 1.0f, -1.0f);
    CGRect r = CGRectMake(0.0f, 0.0f, sz.width, sz.height);
    CGContextClipToMask(c, r, src.CGImage);
    [color setFill];
    CGContextFillRect(c, r);
    UIImage *outImg = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (outImg) {
        objc_setAssociatedObject(outImg, &kGMTintedIconKey, [NSNumber numberWithBool:YES], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return outImg;
    }
    return src;
}

static id GMCellCfgFontForLabel(id self, SEL _cmd, unsigned index) {
    static UIFont *sPrimaryFont = nil;
    static UIFont *sSecondaryFont = nil;
    if (!sPrimaryFont) {
        sPrimaryFont = [UIFont fontWithName:@"HelveticaNeue-Medium" size:16.0f];
        if (!sPrimaryFont) sPrimaryFont = [UIFont systemFontOfSize:16.0f];
        sSecondaryFont = [UIFont fontWithName:@"HelveticaNeue" size:13.0f];
        if (!sSecondaryFont) sSecondaryFont = [UIFont systemFontOfSize:13.0f];
    }
    return (index == 0) ? sPrimaryFont : sSecondaryFont;
}

static void GMCellCfgDrawBackground(id self, SEL _cmd, CGRect rect) {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
    CGContextFillRect(ctx, rect);
    // Crisp subtle Apple Music dark hairline separator (replaces harsh white iOS 6 bevel)
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.14f alpha:1.0f].CGColor);
    CGContextFillRect(ctx, CGRectMake(rect.origin.x + 14.0f, rect.origin.y + rect.size.height - 0.5f, rect.size.width - 14.0f, 0.5f));
}

static void GMPatchAllCellConfigurationSubclassesOnce(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class baseCls = NSClassFromString(@"IUTableCellConfiguration");
        if (!baseCls) return;

        int numClasses = objc_getClassList(NULL, 0);
        if (numClasses <= 0) return;
        Class *classes = (Class *)malloc(sizeof(Class) * (size_t)numClasses);
        if (!classes) return;
        numClasses = objc_getClassList(classes, numClasses);

        SEL selBg     = @selector(backgroundColor);
        SEL selColor  = @selector(colorForLabelAtIndex:withModifiers:);
        SEL selShadow = @selector(shadowColorForLabelAtIndex:withModifiers:);
        SEL selFont   = @selector(fontForLabelAtIndex:);
        SEL selDrawBg = @selector(drawBackgroundInRect:);
        SEL selImg    = @selector(imageAtIndex:withModifiers:);

        for (int i = 0; i < numClasses; i++) {
            Class cls = classes[i];
            Class walk = cls;
            BOOL isSub = NO;
            while (walk) {
                if (walk == baseCls) { isSub = YES; break; }
                walk = class_getSuperclass(walk);
            }
            if (!isSub) continue;

            if (GMClassOverridesSelector(cls, selBg)) {
                Method m = class_getInstanceMethod(cls, selBg);
                if (m) method_setImplementation(m, (IMP)GMCellCfgBackgroundColor);
            }
            if (GMClassOverridesSelector(cls, selColor)) {
                Method m = class_getInstanceMethod(cls, selColor);
                if (m) method_setImplementation(m, (IMP)GMCellCfgLabelColor);
            }
            if (GMClassOverridesSelector(cls, selShadow)) {
                Method m = class_getInstanceMethod(cls, selShadow);
                if (m) method_setImplementation(m, (IMP)GMCellCfgShadowColor);
            }
            if (GMClassOverridesSelector(cls, selFont)) {
                Method m = class_getInstanceMethod(cls, selFont);
                if (m) method_setImplementation(m, (IMP)GMCellCfgFontForLabel);
            }
            if (GMClassOverridesSelector(cls, selDrawBg)) {
                Method m = class_getInstanceMethod(cls, selDrawBg);
                if (m) method_setImplementation(m, (IMP)GMCellCfgDrawBackground);
            }

            NSString *clsName = NSStringFromClass(cls);
            if ([clsName rangeOfString:@"Album"].location == NSNotFound &&
                [clsName rangeOfString:@"Video"].location == NSNotFound &&
                GMClassOverridesSelector(cls, selImg)) {
                Method m = class_getInstanceMethod(cls, selImg);
                if (m) {
                    IMP origIMP = method_getImplementation(m);
                    IMP newIMP = imp_implementationWithBlock(^id(id _self, unsigned idx, unsigned mods) {
                        id res = ((id (*)(id, SEL, unsigned, unsigned))origIMP)(_self, selImg, idx, mods);
                        if ([res isKindOfClass:[UIImage class]]) {
                            UIImage *img = (UIImage *)res;
                            if (!objc_getAssociatedObject(img, &kGMTintedIconKey) &&
                                img.size.width > 0.0f && img.size.height > 0.0f &&
                                img.size.width <= 36.0f && img.size.height <= 36.0f) {
                                return GMTintMaskImage(img, GMAppleMusicRed());
                            }
                        }
                        return res;
                    });
                    method_setImplementation(m, newIMP);
                }
            }
        }
        free(classes);
    });
}

// ============================================================================
// Dark Mode Hooks for iOS 6 Music.app (Cells, Tables, Bars, Search)
// ============================================================================
static const char kGMNavBarStyledKey = 0;
static const char kGMTabBarStyledKey = 0;

static id GMFindIvarOfClass(id obj, Class targetClass, Ivar *outIvar) {
    if (!obj || !targetClass) return nil;
    Class cls = object_getClass(obj);
    while (cls && cls != [NSObject class] && cls != [UIView class]) {
        unsigned int count = 0;
        Ivar *ivars = class_copyIvarList(cls, &count);
        for (unsigned int i = 0; i < count; i++) {
            const char *enc = ivar_getTypeEncoding(ivars[i]);
            if (enc && enc[0] == '@') {
                id val = object_getIvar(obj, ivars[i]);
                if (val && [val isKindOfClass:targetClass]) {
                    if (outIvar) *outIvar = ivars[i];
                    free(ivars);
                    return val;
                }
            }
        }
        if (ivars) free(ivars);
        cls = class_getSuperclass(cls);
    }
    return nil;
}

static Ivar gCachedCellCfgIvar = NULL;
static BOOL gDidSearchCellCfgIvar = NO;
static Ivar gCachedSongItemIvar = NULL;
static BOOL gDidSearchSongItemIvar = NO;

static id GMGetConfigFromCell(IUMediaTableCell *cell) {
    if (!cell) return nil;
    if ([cell respondsToSelector:@selector(configuration)]) {
        id c = [cell configuration];
        if (c) return c;
    }
    if (gCachedCellCfgIvar) {
        id c = object_getIvar(cell, gCachedCellCfgIvar);
        if (c) return c;
    }
    Class cfgBase = NSClassFromString(@"IUTableCellConfiguration");
    if (!cfgBase) return nil;

    if (!gDidSearchCellCfgIvar) {
        Ivar foundIv = NULL;
        id c = GMFindIvarOfClass(cell, cfgBase, &foundIv);
        if (c && foundIv) {
            gCachedCellCfgIvar = foundIv;
            gDidSearchCellCfgIvar = YES;
            return c;
        }
    }
    // Check cell subviews (e.g. IUMediaTableCellContentView / IUTableCellContentView)
    for (UIView *sub in cell.subviews) {
        if (sub == cell.selectedBackgroundView || sub == cell.backgroundView) continue;
        if ([sub respondsToSelector:@selector(configuration)]) {
            id c = ((id (*)(id, SEL))objc_msgSend)(sub, @selector(configuration));
            if (c && [c isKindOfClass:cfgBase]) return c;
        }
        id c = GMFindIvarOfClass(sub, cfgBase, NULL);
        if (c) return c;
    }
    for (UIView *sub in cell.contentView.subviews) {
        if (sub.tag == kGlassSongRowTag || sub.tag == kGlassPlayShuffleTag) continue;
        if ([sub respondsToSelector:@selector(configuration)]) {
            id c = ((id (*)(id, SEL))objc_msgSend)(sub, @selector(configuration));
            if (c && [c isKindOfClass:cfgBase]) return c;
        }
        id c = GMFindIvarOfClass(sub, cfgBase, NULL);
        if (c) return c;
    }
    return nil;
}

static MPMediaItem *GMExtractMediaItemFromConfig(id config) {
    if (!config) return nil;
    if (gCachedSongItemIvar) {
        id val = object_getIvar(config, gCachedSongItemIvar);
        if ([val isKindOfClass:[MPMediaItem class]]) return (MPMediaItem *)val;
    }
    SEL sels[4] = { @selector(entity), @selector(mediaItem), @selector(item), @selector(representedObject) };
    for (int i = 0; i < 4; i++) {
        if ([config respondsToSelector:sels[i]]) {
            id val = ((id (*)(id, SEL))objc_msgSend)(config, sels[i]);
            if ([val isKindOfClass:[MPMediaItem class]]) return (MPMediaItem *)val;
            if ([val respondsToSelector:@selector(representativeItem)]) {
                id rep = ((id (*)(id, SEL))objc_msgSend)(val, @selector(representativeItem));
                if ([rep isKindOfClass:[MPMediaItem class]]) return (MPMediaItem *)rep;
            }
        }
    }
    Ivar foundIv = NULL;
    id found = GMFindIvarOfClass(config, [MPMediaItem class], &foundIv);
    if (found) {
        if (foundIv && !gDidSearchSongItemIvar) {
            gCachedSongItemIvar = foundIv;
            gDidSearchSongItemIvar = YES;
        }
        return (MPMediaItem *)found;
    }
    id col = GMFindIvarOfClass(config, [MPMediaItemCollection class], NULL);
    if (col && [col respondsToSelector:@selector(representativeItem)]) {
        id rep = ((id (*)(id, SEL))objc_msgSend)(col, @selector(representativeItem));
        if ([rep isKindOfClass:[MPMediaItem class]]) return (MPMediaItem *)rep;
    }
    return nil;
}

static void GMHideLegacyMediaContentInCell(IUMediaTableCell *cell, BOOL hide) {
    for (UIView *sub in cell.subviews) {
        if (sub == cell.contentView || sub == cell.selectedBackgroundView || sub == cell.backgroundView) continue;
        NSString *subCls = NSStringFromClass([sub class]);
        if ([subCls rangeOfString:@"CellContent"].location != NSNotFound) {
            if (sub.hidden != hide) sub.hidden = hide;
        }
    }
    for (UIView *sub in cell.contentView.subviews) {
        if (sub.tag == kGlassSongRowTag || sub.tag == kGlassPlayShuffleTag) continue;
        NSString *subCls = NSStringFromClass([sub class]);
        if ([subCls rangeOfString:@"CellContent"].location != NSNotFound) {
            if (sub.hidden != hide) sub.hidden = hide;
        }
    }
}

static void GMDarkenCellSeparators(UITableViewCell *cell) {
    for (UIView *sub in cell.subviews) {
        if (sub == cell.contentView || sub == cell.selectedBackgroundView || sub == cell.backgroundView) continue;
        if (sub.tag == kGlassSongRowTag || sub.tag == kGlassPlayShuffleTag || sub.tag == kGlassSimpleRowTag ||
            sub.tag == kGlassEdgeMaskTopTag || sub.tag == kGlassEdgeMaskBotTag) continue;
        if (sub.frame.size.height > 0.0f && sub.frame.size.height <= 2.0f && sub.frame.size.width > 100.0f) {
            if (!sub.hidden) sub.hidden = YES;
        }
    }
}

static void GMEnsureCellEdgeMasks(UITableViewCell *cell, BOOL show) {
    UIView *topM = [cell viewWithTag:kGlassEdgeMaskTopTag];
    UIView *botM = [cell viewWithTag:kGlassEdgeMaskBotTag];
    if (!show) {
        if (topM) topM.hidden = YES;
        if (botM) botM.hidden = YES;
        return;
    }
    CGFloat w = cell.bounds.size.width;
    CGFloat h = cell.bounds.size.height;
    if (!topM) {
        topM = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, 1.5f)];
        topM.tag = kGlassEdgeMaskTopTag;
        topM.backgroundColor = [UIColor blackColor];
        topM.userInteractionEnabled = NO;
        [cell addSubview:topM];
    } else {
        topM.hidden = NO;
        CGRect tf = CGRectMake(0.0f, 0.0f, w, 1.5f);
        if (!CGRectEqualToRect(topM.frame, tf)) topM.frame = tf;
    }
    if (!botM) {
        botM = [[UIView alloc] initWithFrame:CGRectMake(0.0f, h - 1.5f, w, 1.5f)];
        botM.tag = kGlassEdgeMaskBotTag;
        botM.backgroundColor = [UIColor blackColor];
        botM.userInteractionEnabled = NO;
        UIView *hair = [[UIView alloc] initWithFrame:CGRectMake(16.0f, 1.0f, MAX(0.0f, w - 16.0f), 0.5f)];
        hair.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        hair.backgroundColor = [UIColor colorWithWhite:0.15f alpha:1.0f];
        [botM addSubview:hair];
        [cell addSubview:botM];
    } else {
        botM.hidden = NO;
        CGRect bf = CGRectMake(0.0f, h - 1.5f, w, 1.5f);
        if (!CGRectEqualToRect(botM.frame, bf)) botM.frame = bf;
    }
    [cell bringSubviewToFront:topM];
    [cell bringSubviewToFront:botM];
}

// ============================================================================
// Edit-mode aware row frame + dark button strip (Sửa / Xóa hết / Xóa DS / Xong)
// ============================================================================
static CGRect GMCellContentRect(UITableViewCell *cell) {
    CGRect b = cell.bounds;
    if (cell.editing || cell.showingDeleteConfirmation) {
        CGRect cf = cell.contentView.frame;
        if (cf.size.width >= 60.0f && cf.size.height >= 20.0f) {
            return CGRectMake(cf.origin.x, 0.0f, cf.size.width, b.size.height);
        }
    }
    return b;
}

static BOOL GMIsNativeEditControl(UIView *v) {
    NSString *c = NSStringFromClass([v class]);
    if (!c) return NO;
    return ([c rangeOfString:@"EditControl"].location != NSNotFound ||
            [c rangeOfString:@"DeleteConfirmation"].location != NSNotFound ||
            [c rangeOfString:@"ReorderControl"].location != NSNotFound ||
            [c hasPrefix:@"Glass"]);
}

static BOOL GMViewEffectivelyVisible(UIView *v, UIView *stopAt) {
    UIView *p = v;
    while (p && p != stopAt) {
        // Đã bỏ điều kiện p.alpha < 0.05f để bắt được nút ngay từ lúc nó bắt đầu fade-in
        if (p.hidden) return NO;
        p = p.superview;
    }
    return YES;
}

static NSString *GMLegacyButtonTitle(UIButton *b) {
    NSString *t = [b titleForState:UIControlStateNormal];
    if (t.length == 0 && b.titleLabel.text.length > 0) t = b.titleLabel.text;
    return t;
}

static void GMCollectLegacyButtons(UIView *root, UIView *cell, NSMutableArray *out, int depth) {
    if (!root || depth > 5) return;
    for (UIView *sub in root.subviews) {
        if (sub.tag == kGlassBtnStripTag || sub.tag == kGlassSongRowTag || sub.tag == kGlassPlayShuffleTag ||
            sub.tag == kGlassSimpleRowTag || sub.tag == kGlassAlbumTrackTag ||
            sub.tag == kGlassEdgeMaskTopTag || sub.tag == kGlassEdgeMaskBotTag) continue;
        if (GMIsNativeEditControl(sub)) continue;
        if ([sub isKindOfClass:[UIButton class]]) {
            UIButton *b = (UIButton *)sub;
            NSString *t = GMLegacyButtonTitle(b);
            if (t.length > 0 && b.bounds.size.width > 20.0f && GMViewEffectivelyVisible(b, cell)) {
                [out addObject:b];
            }
            continue;
        }
        GMCollectLegacyButtons(sub, cell, out, depth + 1);
    }
}

@interface GlassButtonStripView : UIView
@property (nonatomic, strong) NSMutableArray *pills;
@property (nonatomic, strong) NSMutableArray *sources;
- (void)updateWithButtons:(NSArray *)buttons;
@end

@implementation GlassButtonStripView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassBtnStripTag;
        self.opaque = YES;
        self.backgroundColor = [UIColor blackColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.pills = [NSMutableArray array];
        self.sources = [NSMutableArray array];
    }
    return self;
}

- (void)updateWithButtons:(NSArray *)buttons {
    BOOL same = (buttons.count == self.sources.count);
    if (same) {
        for (NSUInteger i = 0; i < buttons.count; i++) {
            if ([buttons objectAtIndex:i] != [self.sources objectAtIndex:i]) { same = NO; break; }
        }
    }
    if (!same) {
        for (UIButton *old in self.pills) [old removeFromSuperview];
        [self.pills removeAllObjects];
        [self.sources removeAllObjects];
        [self.sources addObjectsFromArray:buttons];
        UIImage *norm = GMRoundedFieldImage(GMDarkSurfaceColor(), 34.0f, 9.0f);
        UIImage *hi = GMRoundedFieldImage([UIColor colorWithRed:0.20f green:0.20f blue:0.22f alpha:1.0f], 34.0f, 9.0f);
        for (NSUInteger i = 0; i < buttons.count; i++) {
            UIButton *pill = [UIButton buttonWithType:UIButtonTypeCustom];
            pill.tag = (NSInteger)i;
            pill.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
            pill.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
            [pill setBackgroundImage:norm forState:UIControlStateNormal];
            [pill setBackgroundImage:hi forState:UIControlStateHighlighted];
            [pill setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
            [pill setTitleColor:[UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f] forState:UIControlStateHighlighted];
            [pill setTitleColor:[UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.40f] forState:UIControlStateDisabled];
            [pill addTarget:self action:@selector(onPillTapped:) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:pill];
            [self.pills addObject:pill];
        }
        [self setNeedsLayout];
    }
    for (NSUInteger i = 0; i < self.pills.count && i < self.sources.count; i++) {
        UIButton *pill = [self.pills objectAtIndex:i];
        UIButton *src = [self.sources objectAtIndex:i];
        NSString *t = GMLegacyButtonTitle(src);
        if (![[pill titleForState:UIControlStateNormal] isEqualToString:t]) {
            [pill setTitle:t forState:UIControlStateNormal];
        }
        if (pill.enabled != src.enabled) pill.enabled = src.enabled;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    NSUInteger n = self.pills.count;
    if (n == 0) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat padX = 12.0f;
    CGFloat gap = 10.0f;
    CGFloat pillW = floorf((float)((w - padX * 2.0f - gap * (CGFloat)(n - 1)) / (CGFloat)n));
    CGFloat pillH = MIN(36.0f, MAX(28.0f, h - 10.0f));
    CGFloat y = floorf((float)((h - pillH) * 0.5f));
    for (NSUInteger i = 0; i < n; i++) {
        UIButton *pill = [self.pills objectAtIndex:i];
        CGRect f = CGRectMake(padX + (CGFloat)i * (pillW + gap), y, pillW, pillH);
        if (!CGRectEqualToRect(pill.frame, f)) pill.frame = f;
    }
}

- (void)onPillTapped:(UIButton *)pill {
    NSUInteger idx = (NSUInteger)pill.tag;
    if (idx < self.sources.count) {
        UIButton *src = [self.sources objectAtIndex:idx];
        [src sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
}

@end

static BOOL GMApplyButtonStripToCell(UITableViewCell *cell) {
    NSMutableArray *btns = [NSMutableArray array];
    GMCollectLegacyButtons(cell, cell, btns, 0);
    GlassButtonStripView *strip = (GlassButtonStripView *)[cell viewWithTag:kGlassBtnStripTag];
    if (btns.count == 0) {
        if (strip && !strip.hidden) strip.hidden = YES;
        return NO;
    }
    [btns sortUsingComparator:^NSComparisonResult(id a, id b) {
        CGFloat ax = [cell convertPoint:CGPointZero fromView:(UIView *)a].x;
        CGFloat bx = [cell convertPoint:CGPointZero fromView:(UIView *)b].x;
        if (ax < bx) return NSOrderedAscending;
        if (ax > bx) return NSOrderedDescending;
        return NSOrderedSame;
    }];
    if (!strip) {
        strip = [[GlassButtonStripView alloc] initWithFrame:cell.bounds];
        [cell addSubview:strip];
    }
    if (strip.hidden) strip.hidden = NO;
    if (!CGRectEqualToRect(strip.frame, cell.bounds)) strip.frame = cell.bounds;
    [strip updateWithButtons:btns];
    if ([cell.subviews lastObject] != strip) [cell bringSubviewToFront:strip];
    return YES;
}

static UIImage *GMIconForTitle(NSString *title) {
    if (!title) return nil;
    static UIImage *sPlus = nil;
    static UIImage *sGenres = nil;
    static UIImage *sComposers = nil;
    static UIImage *sCompilations = nil;
    if (!sPlus) {
        UIColor *red = GMAppleMusicRed();
        sPlus = GMPlusCircleIcon(red);
        sGenres = GMTabIconSongs(red);
        sComposers = GMTabIconArtists(red);
        sCompilations = GMTabIconAlbums(red);
        NSNumber *yesNum = [NSNumber numberWithBool:YES];
        objc_setAssociatedObject(sPlus, &kGMTintedIconKey, yesNum, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(sGenres, &kGMTintedIconKey, yesNum, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(sComposers, &kGMTintedIconKey, yesNum, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(sCompilations, &kGMTintedIconKey, yesNum, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if ([title rangeOfString:@"Thêm DS" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [title rangeOfString:@"Add Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return sPlus;
    }
    if ([title isEqualToString:@"Loại"] || [title isEqualToString:@"Genres"] || [title isEqualToString:@"Thể loại"]) {
        return sGenres;
    }
    if ([title rangeOfString:@"Nhà soạn" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [title isEqualToString:@"Composers"]) {
        return sComposers;
    }
    if ([title rangeOfString:@"Tuyển tập" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [title isEqualToString:@"Compilations"]) {
        return sCompilations;
    }
    return nil;
}

static NSString *GMConfigLabelAt(id config, unsigned idx) {
    if (!config || ![config respondsToSelector:@selector(stringForLabelAtIndex:)]) return nil;
    if (idx > 0 && [config respondsToSelector:@selector(numberOfLabels)]) {
        if ([(IUTableCellConfiguration *)config numberOfLabels] <= idx) return nil;
    }
    NSString *s = [(IUTableCellConfiguration *)config stringForLabelAtIndex:idx];
    return (s && [s isKindOfClass:[NSString class]] && s.length > 0) ? s : nil;
}

static BOOL GMIsTrackNumberString(NSString *s) {
    if (!s || s.length == 0 || s.length > 4) return NO;
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar ch = [s characterAtIndex:i];
        if (ch < '0' || ch > '9') return NO;
    }
    return YES;
}

static void GMUpdateMediaCell(IUMediaTableCell *cell, id config) {
    if (!cell) return;
    GMPatchAllCellConfigurationSubclassesOnce();
    if (!config) config = GMGetConfigFromCell(cell);

    cell.backgroundColor = [UIColor blackColor];
    cell.contentView.backgroundColor = [UIColor blackColor];
    GMDarkenCellSeparators(cell);

    if (!cell.selectedBackgroundView || cell.selectedBackgroundView.tag != kGlassSelBgTag) {
        UIView *selBg = [[UIView alloc] initWithFrame:cell.bounds];
        selBg.tag = kGlassSelBgTag;
        selBg.backgroundColor = GMDarkSurfaceColor();
        cell.selectedBackgroundView = selBg;
    }

    GlassSongRowView *songRow = (GlassSongRowView *)[cell viewWithTag:kGlassSongRowTag];
    GlassPlayShuffleRowView *psRow = (GlassPlayShuffleRowView *)[cell viewWithTag:kGlassPlayShuffleTag];
    GlassSimpleRowView *simpleRow = (GlassSimpleRowView *)[cell viewWithTag:kGlassSimpleRowTag];
    GlassAlbumTrackRowView *trackRow = (GlassAlbumTrackRowView *)[cell viewWithTag:kGlassAlbumTrackTag];

    // No configuration yet -> reveal legacy UI cleanly with dark edge masks.
    // (Edit / swipe-delete mode now keeps the dark glass rows, shifted to the cell content rect.)
    if (!config) {
        if (songRow) songRow.hidden = YES;
        if (psRow) psRow.hidden = YES;
        if (simpleRow) simpleRow.hidden = YES;
        if (trackRow) trackRow.hidden = YES;
        GMHideLegacyMediaContentInCell(cell, NO);
        GMEnsureCellEdgeMasks(cell, YES);
        GMApplyButtonStripToCell(cell);
        return;
    }
    GlassButtonStripView *oldStrip = (GlassButtonStripView *)[cell viewWithTag:kGlassBtnStripTag];
    if (oldStrip && !oldStrip.hidden) oldStrip.hidden = YES;

    NSString *clsName = NSStringFromClass([config class]);
    Class songCfgCls = NSClassFromString(@"IUSongCellConfiguration");
    NSString *lbl0 = GMConfigLabelAt(config, 0);
    NSString *lbl1 = GMConfigLabelAt(config, 1);
    NSString *lbl2 = GMConfigLabelAt(config, 2);

    // Case 1 FIRST: Song row (Bài hát) OR Album row (Album) — checked BEFORE track-number heuristic
    // so numeric song/album titles like "2002" or "25" are NEVER misclassified as album track rows!
    BOOL isSongCfg = (songCfgCls && [config isKindOfClass:songCfgCls]) ||
                     ([clsName rangeOfString:@"SongCellConfiguration"].location != NSNotFound &&
                      [clsName rangeOfString:@"AlbumSongs"].location == NSNotFound);
    BOOL isAlbumCfg = ([clsName rangeOfString:@"AlbumCellConfiguration"].location != NSNotFound &&
                       [clsName rangeOfString:@"Track"].location == NSNotFound &&
                       [clsName rangeOfString:@"Songs"].location == NSNotFound);
    if (isSongCfg || isAlbumCfg) {
        MPMediaItem *mediaItem = GMExtractMediaItemFromConfig(config);
        if (mediaItem) {
            if (psRow) psRow.hidden = YES;
            if (simpleRow) simpleRow.hidden = YES;
            if (trackRow) trackRow.hidden = YES;
            GMEnsureCellEdgeMasks(cell, NO);
            if (!songRow) {
                songRow = [[GlassSongRowView alloc] initWithFrame:GMCellContentRect(cell)];
                [cell addSubview:songRow];
            }
            songRow.hidden = NO;
            if (!CGRectEqualToRect(songRow.frame, GMCellContentRect(cell))) songRow.frame = GMCellContentRect(cell);
            if ([cell.subviews lastObject] != songRow) [cell bringSubviewToFront:songRow];
            GMHideLegacyMediaContentInCell(cell, YES);
            [songRow configureWithMediaItem:mediaItem isAlbum:isAlbumCfg fallbackTitle:lbl0 fallbackSubtitle:lbl1];
            return;
        }
    }

    // Case 2: Album Detail Track Row (only when NOT a main Songs/Albums list item!)
    BOOL isAlbumTrackCfg = ([clsName rangeOfString:@"AlbumSongs"].location != NSNotFound ||
                            [clsName rangeOfString:@"AlbumTrack"].location != NSNotFound ||
                            [clsName rangeOfString:@"TrackCellConfiguration"].location != NSNotFound ||
                            (lbl0.length <= 3 && GMIsTrackNumberString(lbl0) && lbl1.length > 0));
    if (isAlbumTrackCfg) {
        MPMediaItem *mediaItem = GMExtractMediaItemFromConfig(config);
        if (mediaItem || lbl0.length > 0) {
            if (songRow) songRow.hidden = YES;
            if (psRow) psRow.hidden = YES;
            if (simpleRow) simpleRow.hidden = YES;
            GMEnsureCellEdgeMasks(cell, NO);
            if (!trackRow) {
                trackRow = [[GlassAlbumTrackRowView alloc] initWithFrame:GMCellContentRect(cell)];
                [cell addSubview:trackRow];
            }
            trackRow.hidden = NO;
            if (!CGRectEqualToRect(trackRow.frame, GMCellContentRect(cell))) trackRow.frame = GMCellContentRect(cell);
            if ([cell.subviews lastObject] != trackRow) [cell bringSubviewToFront:trackRow];
            GMHideLegacyMediaContentInCell(cell, YES);
            [trackRow configureWithMediaItem:mediaItem fallbackNum:lbl0 fallbackTitle:lbl1 fallbackDuration:lbl2];
            return;
        }
    }

    // Case 2: Legacy Shuffle ("Shuffle" / "Xáo trộn" / "Ngẫu nhiên") row -> Apple Music Play + Shuffle pills
    BOOL isShuffleRow = NO;
    if ([clsName rangeOfString:@"Shuffle"].location != NSNotFound) {
        isShuffleRow = YES;
    } else if (lbl0) {
        if ([lbl0 rangeOfString:@"Shuffle" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [lbl0 rangeOfString:@"Xáo trộn" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [lbl0 rangeOfString:@"Ngẫu nhiên" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            isShuffleRow = YES;
        }
    }

    if (isShuffleRow) {
        if (songRow) songRow.hidden = YES;
        if (simpleRow) simpleRow.hidden = YES;
        if (trackRow) trackRow.hidden = YES;
        GMEnsureCellEdgeMasks(cell, NO);
        if (!psRow) {
            psRow = [[GlassPlayShuffleRowView alloc] initWithFrame:GMCellContentRect(cell) cell:cell];
            [cell addSubview:psRow];
        }
        psRow.hidden = NO;
        [psRow syncModeForParentTable];
        if (!CGRectEqualToRect(psRow.frame, GMCellContentRect(cell))) psRow.frame = GMCellContentRect(cell);
        if ([cell.subviews lastObject] != psRow) [cell bringSubviewToFront:psRow];
        GMHideLegacyMediaContentInCell(cell, YES);
        return;
    }

    // Case 2.5: Playlist row on the Playlists ("DS bài hát") tab -> 2x2 Album Collage Thumbnail + Song Count!
    BOOL isPlaylistListRow = ([clsName rangeOfString:@"Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound &&
                              lbl0.length > 0 &&
                              [lbl0 rangeOfString:@"Thêm DS" options:NSCaseInsensitiveSearch].location == NSNotFound &&
                              [lbl0 rangeOfString:@"Add Playlist" options:NSCaseInsensitiveSearch].location == NSNotFound);
    if (isPlaylistListRow) {
        MPMediaPlaylist *pl = GMFindPlaylistByName(lbl0);
        if (pl) {
            if (psRow) psRow.hidden = YES;
            if (simpleRow) simpleRow.hidden = YES;
            if (trackRow) trackRow.hidden = YES;
            GMEnsureCellEdgeMasks(cell, NO);
            if (!songRow) {
                songRow = [[GlassSongRowView alloc] initWithFrame:GMCellContentRect(cell)];
                [cell addSubview:songRow];
            }
            songRow.hidden = NO;
            if (!CGRectEqualToRect(songRow.frame, GMCellContentRect(cell))) songRow.frame = GMCellContentRect(cell);
            if ([cell.subviews lastObject] != songRow) [cell bringSubviewToFront:songRow];
            GMHideLegacyMediaContentInCell(cell, YES);
            [songRow configureWithPlaylist:pl fallbackTitle:lbl0];
            return;
        }
    }

    // Case 3: Artists, Playlists, All Songs/All Albums, More Tab -> Unified sleek flat Apple Music row!
    if (lbl0.length > 0) {
        if (songRow) songRow.hidden = YES;
        if (psRow) psRow.hidden = YES;
        if (trackRow) trackRow.hidden = YES;
        GMEnsureCellEdgeMasks(cell, NO);
        if (!simpleRow) {
            simpleRow = [[GlassSimpleRowView alloc] initWithFrame:GMCellContentRect(cell)];
            [cell addSubview:simpleRow];
        }
        simpleRow.hidden = NO;
        if (!CGRectEqualToRect(simpleRow.frame, GMCellContentRect(cell))) simpleRow.frame = GMCellContentRect(cell);
        if ([cell.subviews lastObject] != simpleRow) [cell bringSubviewToFront:simpleRow];
        GMHideLegacyMediaContentInCell(cell, YES);

        UIImage *rowIcon = GMIconForTitle(lbl0);
        BOOL isAccent = ([lbl0 rangeOfString:@"Thêm DS" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                         [lbl0 rangeOfString:@"Add Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                         [lbl0 rangeOfString:@"Tất cả" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                         [lbl0 rangeOfString:@"All " options:NSCaseInsensitiveSearch].location != NSNotFound);
        BOOL isIndexedList = ([clsName rangeOfString:@"Artist"].location != NSNotFound ||
                              [clsName rangeOfString:@"Genre"].location != NSNotFound ||
                              [clsName rangeOfString:@"Composer"].location != NSNotFound);
        BOOL showChev = (!isIndexedList && !isAccent);
        [simpleRow configureWithTitle:lbl0 subtitle:lbl1 icon:rowIcon isAccent:isAccent showChevron:showChev];
        return;
    }

    // Fallback: native Dark Mode + pure black edge masks to kill white lines
    if (songRow) songRow.hidden = YES;
    if (psRow) psRow.hidden = YES;
    if (simpleRow) simpleRow.hidden = YES;
    if (trackRow) trackRow.hidden = YES;
    GMHideLegacyMediaContentInCell(cell, NO);
    GMEnsureCellEdgeMasks(cell, YES);
    // Button strip rows (Sửa / Xóa hết / Xóa DS / Xong) -> dark Apple Music pills
    GMApplyButtonStripToCell(cell);
}

static void GMStyleHeaderLabelsRecursive(UIView *v) {
    for (UIView *sub in v.subviews) {
        if (sub.tag == kGlassHeaderBgTag) continue;
        if ([sub isKindOfClass:[UIImageView class]]) {
            sub.hidden = YES;
        } else if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)sub;
            lbl.backgroundColor = [UIColor clearColor];
            lbl.textColor = GMSecondaryGrayColor();
            lbl.shadowColor = [UIColor clearColor];
        } else {
            sub.backgroundColor = [UIColor clearColor];
            GMStyleHeaderLabelsRecursive(sub);
        }
    }
}

static void GMStyleSectionHeaderView(UIView *v) {
    if (!v) return;
    static UIColor *sHdrColor = nil;
    static UIColor *sHdrBorder = nil;
    static UIImage *sHdrBarImg = nil;
    if (!sHdrColor) {
        sHdrColor = [UIColor colorWithRed:0.09f green:0.09f blue:0.10f alpha:0.98f];
        sHdrBorder = [UIColor colorWithWhite:0.16f alpha:1.0f];
        sHdrBarImg = GMSolidBarImage(sHdrColor, 24.0f, sHdrBorder, NO);
    }
    if ([v isKindOfClass:[UIImageView class]]) {
        UIImageView *iv = (UIImageView *)v;
        if (iv.image != sHdrBarImg) iv.image = sHdrBarImg;
        iv.backgroundColor = sHdrColor;
    } else {
        if (v.backgroundColor != sHdrColor) v.backgroundColor = sHdrColor;
        // Insert an opaque dark backdrop at index 0 to cover any custom drawRect: silver gradient
        UIView *bg = [v viewWithTag:kGlassHeaderBgTag];
        if (!bg) {
            bg = [[UIView alloc] initWithFrame:v.bounds];
            bg.tag = kGlassHeaderBgTag;
            bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            bg.backgroundColor = sHdrColor;
            bg.userInteractionEnabled = NO;
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0.0f, v.bounds.size.height - 0.5f, v.bounds.size.width, 0.5f)];
            line.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
            line.backgroundColor = sHdrBorder;
            [bg addSubview:line];
            [v insertSubview:bg atIndex:0];
        } else {
            if (!CGRectEqualToRect(bg.frame, v.bounds)) bg.frame = v.bounds;
            if (v.subviews.count > 0 && [v.subviews objectAtIndex:0] != bg) {
                [v sendSubviewToBack:bg];
            }
        }
    }
    GMStyleHeaderLabelsRecursive(v);
}

static void GMStyleFlatRedNavButton(UIButton *btn) {
    if (!btn) return;
    static UIColor *sRedHi = nil;
    static UIColor *sRedDis = nil;
    if (!sRedHi) {
        sRedHi = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f];
        sRedDis = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.45f];
    }
    UIImage *clearImg = GMClearPixelImage();
    UIColor *clearCol = [UIColor clearColor];
    if ([btn backgroundImageForState:UIControlStateNormal] != clearImg) {
        [btn setBackgroundImage:clearImg forState:UIControlStateNormal];
    }
    if ([btn backgroundImageForState:UIControlStateHighlighted] != clearImg) {
        [btn setBackgroundImage:clearImg forState:UIControlStateHighlighted];
    }
    if ([btn backgroundImageForState:UIControlStateDisabled] != clearImg) {
        [btn setBackgroundImage:clearImg forState:UIControlStateDisabled];
    }
    if ([btn backgroundImageForState:UIControlStateSelected] != clearImg) {
        [btn setBackgroundImage:clearImg forState:UIControlStateSelected];
    }
    if (btn.backgroundColor != clearCol) {
        btn.backgroundColor = clearCol;
    }

    UIColor *red = GMAppleMusicRed();
    if ([btn titleColorForState:UIControlStateNormal] != red) {
        [btn setTitleColor:red forState:UIControlStateNormal];
        [btn setTitleColor:sRedHi forState:UIControlStateHighlighted];
        [btn setTitleColor:sRedDis forState:UIControlStateDisabled];
        [btn setTitleColor:red forState:UIControlStateSelected];
    }
    if ([btn titleShadowColorForState:UIControlStateNormal] != clearCol) {
        [btn setTitleShadowColor:clearCol forState:UIControlStateNormal];
        [btn setTitleShadowColor:clearCol forState:UIControlStateHighlighted];
        [btn setTitleShadowColor:clearCol forState:UIControlStateDisabled];
    }

    UILabel *tl = btn.titleLabel;
    if (tl) {
        UIColor *targetCol = btn.enabled ? (btn.highlighted ? sRedHi : red) : sRedDis;
        if (tl.textColor != targetCol) tl.textColor = targetCol;
        if (tl.shadowColor != clearCol) tl.shadowColor = clearCol;
        if (!CGSizeEqualToSize(tl.shadowOffset, CGSizeZero)) tl.shadowOffset = CGSizeZero;
    }

    // Hide any internal iOS 6 glossy pill background UIImageView (never hide a real foreground icon)
    UIImageView *fgIcon = (btn.currentImage != nil) ? btn.imageView : nil;
    for (UIView *sub in btn.subviews) {
        if ([sub isKindOfClass:[UIImageView class]] && sub != fgIcon) {
            UIImageView *iv = (UIImageView *)sub;
            if (iv.image != clearImg) iv.image = clearImg;
            if (!iv.hidden) iv.hidden = YES;
        }
    }
}

static void GMStyleSearchBarRecursive(UIView *root) {
    static UIImage *sDarkPill = nil;
    static UIFont *sCancelFont = nil;
    if (!sDarkPill) {
        sDarkPill = GMRoundedFieldImage(GMDarkSurfaceColor(), 30.0f, 9.0f);
        sCancelFont = [UIFont fontWithName:@"HelveticaNeue" size:15.5f];
        if (!sCancelFont) sCancelFont = [UIFont systemFontOfSize:15.5f];
    }
    for (UIView *sub in root.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"SearchBarBackground"].location != NSNotFound) {
            if (sub.alpha > 0.01f) sub.alpha = 0.0f;
            if (!sub.hidden) sub.hidden = YES;
        } else if ([sub isKindOfClass:[UITextField class]]) {
            UITextField *tf = (UITextField *)sub;
            if (tf.borderStyle != UITextBorderStyleNone) tf.borderStyle = UITextBorderStyleNone;
            if (tf.background != sDarkPill) tf.background = sDarkPill;
            if (tf.backgroundColor != GMDarkSurfaceColor()) tf.backgroundColor = GMDarkSurfaceColor();
            if (tf.layer.cornerRadius != 9.0f) tf.layer.cornerRadius = 9.0f;
            if (!tf.clipsToBounds) tf.clipsToBounds = YES;
            tf.textColor = [UIColor whiteColor];
            if (tf.keyboardAppearance != UIKeyboardAppearanceAlert) tf.keyboardAppearance = UIKeyboardAppearanceAlert;
            for (UIView *tSub in tf.subviews) {
                if ([tSub isKindOfClass:[UILabel class]]) {
                    UILabel *pl = (UILabel *)tSub;
                    if (pl.textColor != GMSecondaryGrayColor()) pl.textColor = GMSecondaryGrayColor();
                }
            }
        } else if ([sub isKindOfClass:[UIButton class]]) {
            UIButton *btn = (UIButton *)sub;
            if (!btn.hidden) {
                GMStyleFlatRedNavButton(btn);
                if (btn.titleLabel && btn.titleLabel.font != sCancelFont) {
                    btn.titleLabel.font = sCancelFont;
                }
            }
        } else {
            GMStyleSearchBarRecursive(sub);
        }
    }
}

%hook IUSongCellConfiguration

+ (CGFloat)rowHeightForGlobalContext:(id)ctx {
    return 54.0f;
}

%end

%hook IUMediaTableCell

- (void)setConfiguration:(id)config {
    %orig;
    GMUpdateMediaCell(self, config);
}

- (void)setConfiguration:(id)config fullDisplay:(BOOL)full {
    %orig;
    GMUpdateMediaCell(self, config);
}

- (void)setConfiguration:(id)config needsDisplay:(BOOL)needs {
    %orig;
    GMUpdateMediaCell(self, config);
}

- (void)prepareForReuse {
    %orig;
    GlassSongRowView *songRow = (GlassSongRowView *)[self viewWithTag:kGlassSongRowTag];
    if (songRow) {
        songRow.lastCacheSig = nil;
        songRow.loadGen += 1;
        [songRow setHighlightedState:NO];
    }
    GlassSimpleRowView *simpleRow = (GlassSimpleRowView *)[self viewWithTag:kGlassSimpleRowTag];
    if (simpleRow) [simpleRow setHighlightedState:NO];
    GlassAlbumTrackRowView *trackRow = (GlassAlbumTrackRowView *)[self viewWithTag:kGlassAlbumTrackTag];
    if (trackRow) [trackRow setHighlightedState:NO];
}

- (void)setSelected:(BOOL)selected animated:(BOOL)animated {
    %orig;
    GlassSongRowView *songRow = (GlassSongRowView *)[self viewWithTag:kGlassSongRowTag];
    if (songRow && !songRow.hidden) [songRow setHighlightedState:selected];
    GlassSimpleRowView *simpleRow = (GlassSimpleRowView *)[self viewWithTag:kGlassSimpleRowTag];
    if (simpleRow && !simpleRow.hidden) [simpleRow setHighlightedState:selected];
    GlassAlbumTrackRowView *trackRow = (GlassAlbumTrackRowView *)[self viewWithTag:kGlassAlbumTrackTag];
    if (trackRow && !trackRow.hidden) [trackRow setHighlightedState:selected];
}

- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    %orig;
    GlassSongRowView *songRow = (GlassSongRowView *)[self viewWithTag:kGlassSongRowTag];
    if (songRow && !songRow.hidden) [songRow setHighlightedState:highlighted];
    GlassSimpleRowView *simpleRow = (GlassSimpleRowView *)[self viewWithTag:kGlassSimpleRowTag];
    if (simpleRow && !simpleRow.hidden) [simpleRow setHighlightedState:highlighted];
    GlassAlbumTrackRowView *trackRow = (GlassAlbumTrackRowView *)[self viewWithTag:kGlassAlbumTrackTag];
    if (trackRow && !trackRow.hidden) [trackRow setHighlightedState:highlighted];
}

- (void)layoutSubviews {
    %orig;
    GlassSongRowView *songRow = (GlassSongRowView *)[self viewWithTag:kGlassSongRowTag];
    GlassPlayShuffleRowView *psRow = (GlassPlayShuffleRowView *)[self viewWithTag:kGlassPlayShuffleTag];
    GlassSimpleRowView *simpleRow = (GlassSimpleRowView *)[self viewWithTag:kGlassSimpleRowTag];
    GlassAlbumTrackRowView *trackRow = (GlassAlbumTrackRowView *)[self viewWithTag:kGlassAlbumTrackTag];

    BOOL hasActiveOverlay = ((songRow && !songRow.hidden) ||
                             (psRow && !psRow.hidden) ||
                             (simpleRow && !simpleRow.hidden) ||
                             (trackRow && !trackRow.hidden));

    // Only run full config scan if no overlay is active yet or editing state needs toggle
    if (!hasActiveOverlay || self.editing || self.showingDeleteConfirmation) {
        id cfg = GMGetConfigFromCell(self);
        if (cfg) {
            GMUpdateMediaCell(self, cfg);
            songRow = (GlassSongRowView *)[self viewWithTag:kGlassSongRowTag];
            psRow = (GlassPlayShuffleRowView *)[self viewWithTag:kGlassPlayShuffleTag];
            simpleRow = (GlassSimpleRowView *)[self viewWithTag:kGlassSimpleRowTag];
            trackRow = (GlassAlbumTrackRowView *)[self viewWithTag:kGlassAlbumTrackTag];
        } else {
            GMDarkenCellSeparators(self);
            // Áp dụng giao diện thanh nút bấm ngay khi là cell tiêu đề của Playlist
            GMApplyButtonStripToCell(self);
        }
    }

    // Block này giúp bắt lại UI một lần nữa để đề phòng iOS delay thêm nút vào sau 1 frame
    __weak IUMediaTableCell *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        IUMediaTableCell *strongSelf = weakSelf;
        if (strongSelf && !GMGetConfigFromCell(strongSelf)) {
            GMApplyButtonStripToCell(strongSelf);
        }
    });

    if (songRow && !songRow.hidden) {
        if (!CGRectEqualToRect(songRow.frame, GMCellContentRect(self))) songRow.frame = GMCellContentRect(self);
        if ([self.subviews lastObject] != songRow) [self bringSubviewToFront:songRow];
    }
    if (psRow && !psRow.hidden) {
        if (!CGRectEqualToRect(psRow.frame, GMCellContentRect(self))) psRow.frame = GMCellContentRect(self);
        if ([self.subviews lastObject] != psRow) [self bringSubviewToFront:psRow];
    }
    if (simpleRow && !simpleRow.hidden) {
        if (!CGRectEqualToRect(simpleRow.frame, GMCellContentRect(self))) simpleRow.frame = GMCellContentRect(self);
        if ([self.subviews lastObject] != simpleRow) [self bringSubviewToFront:simpleRow];
    }
    if (trackRow && !trackRow.hidden) {
        if (!CGRectEqualToRect(trackRow.frame, GMCellContentRect(self))) trackRow.frame = GMCellContentRect(self);
        if ([self.subviews lastObject] != trackRow) [self bringSubviewToFront:trackRow];
    }
}

%end

// ============================================================================
// Apple Music Dark Album Detail Header (Works Regardless of Private Class Name)
// ============================================================================
static MPMediaItem *GMFirstMediaItemInTableView(UITableView *tv) {
    if (!tv) return nil;
    for (UITableViewCell *cell in tv.visibleCells) {
        if ([cell isKindOfClass:NSClassFromString(@"IUMediaTableCell")]) {
            id cfg = GMGetConfigFromCell((IUMediaTableCell *)cell);
            MPMediaItem *mi = GMExtractMediaItemFromConfig(cfg);
            if (mi) return mi;
        }
    }
    return nil;
}

static void GMStyleAlbumHeaderSubviews(UIView *container, BOOL *foundLabelOut, BOOL *foundArtOut) {
    for (UIView *sub in container.subviews) {
        if (sub.tag == kGlassAlbumHdrBgTag || sub.tag == kGlassAlbumHdrInfo || sub.tag == kGlassSearchTopMask) continue;
        if ([sub isKindOfClass:[UISearchBar class]]) continue;

        if ([sub isKindOfClass:[UIButton class]]) {
            UIButton *btn = (UIButton *)sub;
            [btn setBackgroundImage:nil forState:UIControlStateNormal];
            [btn setBackgroundImage:nil forState:UIControlStateHighlighted];
            btn.backgroundColor = GMDarkSurfaceColor();
            btn.layer.cornerRadius = 9.0f;
            btn.clipsToBounds = YES;
            static UIImage *sRedShuffle = nil;
            if (!sRedShuffle) sRedShuffle = GMShuffleIcon(GMAppleMusicRed());
            if ([btn imageForState:UIControlStateNormal] != sRedShuffle) {
                [btn setImage:sRedShuffle forState:UIControlStateNormal];
                [btn setImage:sRedShuffle forState:UIControlStateHighlighted];
            }
            [btn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
            [btn setTitleShadowColor:[UIColor clearColor] forState:UIControlStateNormal];
        } else if ([sub isKindOfClass:[UILabel class]]) {
            if (foundLabelOut) *foundLabelOut = YES;
            UILabel *lbl = (UILabel *)sub;
            lbl.backgroundColor = [UIColor clearColor];
            lbl.shadowColor = [UIColor clearColor];
            lbl.shadowOffset = CGSizeZero;
            if (lbl.font.pointSize >= 15.0f) {
                lbl.textColor = [UIColor whiteColor];
            } else if (lbl.frame.origin.y < 28.0f) {
                lbl.textColor = GMAppleMusicRed();
            } else {
                lbl.textColor = GMSecondaryGrayColor();
            }
        } else if ([sub isKindOfClass:[UIImageView class]]) {
            CGRect f = sub.frame;
            if (f.size.width > 200.0f) {
                sub.hidden = YES;
            } else if (f.origin.y >= 80.0f && f.size.height < 55.0f) {
                sub.hidden = YES;
            } else if (f.size.width >= 55.0f && f.size.height >= 55.0f) {
                if (foundArtOut) *foundArtOut = YES;
                sub.layer.cornerRadius = 8.0f;
                sub.clipsToBounds = YES;
            }
        } else {
            NSString *cn = NSStringFromClass([sub class]);
            if ([cn rangeOfString:@"Reflection"].location != NSNotFound) {
                sub.hidden = YES;
            } else {
                sub.backgroundColor = [UIColor clearColor];
                GMStyleAlbumHeaderSubviews(sub, foundLabelOut, foundArtOut);
            }
        }
    }
}

static void GMStyleAlbumHeaderView(UIView *hdr, UITableView *tv) {
    if (!hdr || hdr.tag == kGlassPlaylistHdrTag || hdr.bounds.size.width < 200.0f || hdr.bounds.size.height < 70.0f) return;
    if ([hdr isKindOfClass:[UISearchBar class]] || [hdr isKindOfClass:[UITableViewCell class]]) return;

    // If hdr is a wrapper containing UISearchBar + actual album header, style only the album header child
    for (UIView *child in hdr.subviews) {
        if ([child isKindOfClass:[UISearchBar class]]) {
            hdr.backgroundColor = [UIColor blackColor];
            for (UIView *other in hdr.subviews) {
                if (other != child && other.frame.size.width >= 200.0f && other.frame.size.height >= 70.0f) {
                    GMStyleAlbumHeaderView(other, tv);
                }
            }
            return;
        }
    }

    hdr.backgroundColor = [UIColor blackColor];

    // Insert pure-black backdrop at index 0 to completely cover iOS 6's silver drawRect: gradient!
    UIView *bg = [hdr viewWithTag:kGlassAlbumHdrBgTag];
    if (!bg) {
        bg = [[UIView alloc] initWithFrame:hdr.bounds];
        bg.tag = kGlassAlbumHdrBgTag;
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        bg.backgroundColor = [UIColor blackColor];
        bg.userInteractionEnabled = NO;
        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0.0f, hdr.bounds.size.height - 0.5f, hdr.bounds.size.width, 0.5f)];
        line.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        line.backgroundColor = [UIColor colorWithWhite:0.15f alpha:1.0f];
        [bg addSubview:line];
        [hdr insertSubview:bg atIndex:0];
    } else {
        if (!CGRectEqualToRect(bg.frame, hdr.bounds)) bg.frame = hdr.bounds;
        if (hdr.subviews.count > 0 && [hdr.subviews objectAtIndex:0] != bg) {
            [hdr sendSubviewToBack:bg];
        }
    }

    BOOL foundLabel = NO;
    BOOL foundArt = NO;
    GMStyleAlbumHeaderSubviews(hdr, &foundLabel, &foundArt);

    // If header drew text/artwork directly in drawRect: (so our black backdrop covered it), render crisp Apple Music header!
    if (!foundLabel || !foundArt) {
        MPMediaItem *item = GMExtractMediaItemFromConfig(hdr);
        if (!item && tv) item = GMFirstMediaItemInTableView(tv);
        if (item) {
            UIView *infoBox = [hdr viewWithTag:kGlassAlbumHdrInfo];
            if (!infoBox) {
                infoBox = [[UIView alloc] initWithFrame:hdr.bounds];
                infoBox.tag = kGlassAlbumHdrInfo;
                infoBox.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                infoBox.backgroundColor = [UIColor clearColor];
                infoBox.userInteractionEnabled = NO;

                UIImageView *artIV = [[UIImageView alloc] initWithFrame:CGRectMake(14.0f, 12.0f, 92.0f, 92.0f)];
                artIV.tag = 200;
                artIV.contentMode = UIViewContentModeScaleAspectFill;
                artIV.clipsToBounds = YES;
                artIV.layer.cornerRadius = 8.0f;
                [infoBox addSubview:artIV];

                CGFloat tx = 118.0f;
                CGFloat tw = MAX(120.0f, hdr.bounds.size.width - tx - 14.0f);

                UILabel *tLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 14.0f, tw, 22.0f)];
                tLbl.tag = 201;
                tLbl.backgroundColor = [UIColor clearColor];
                tLbl.textColor = [UIColor whiteColor];
                tLbl.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:17.0f];
                tLbl.lineBreakMode = NSLineBreakByTruncatingTail;
                [infoBox addSubview:tLbl];

                UILabel *aLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 38.0f, tw, 20.0f)];
                aLbl.tag = 202;
                aLbl.backgroundColor = [UIColor clearColor];
                aLbl.textColor = GMAppleMusicRed();
                aLbl.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.5f];
                aLbl.lineBreakMode = NSLineBreakByTruncatingTail;
                [infoBox addSubview:aLbl];

                UILabel *mLbl = [[UILabel alloc] initWithFrame:CGRectMake(tx, 60.0f, tw, 18.0f)];
                mLbl.tag = 203;
                mLbl.backgroundColor = [UIColor clearColor];
                mLbl.textColor = GMSecondaryGrayColor();
                mLbl.font = [UIFont fontWithName:@"HelveticaNeue" size:12.5f];
                mLbl.lineBreakMode = NSLineBreakByTruncatingTail;
                [infoBox addSubview:mLbl];

                [hdr addSubview:infoBox];
            } else if (!CGRectEqualToRect(infoBox.frame, hdr.bounds)) {
                infoBox.frame = hdr.bounds;
            }

            UIImageView *artIV = (UIImageView *)[infoBox viewWithTag:200];
            artIV.hidden = foundArt;
            if (!foundArt && !artIV.image) {
                MPMediaItemArtwork *artwork = [item valueForProperty:MPMediaItemPropertyArtwork];
                UIImage *artImg = [artwork imageWithSize:CGSizeMake(184.0f, 184.0f)];
                artIV.image = artImg ? artImg : GMFallbackArtwork();
            }

            UILabel *tLbl = (UILabel *)[infoBox viewWithTag:201];
            UILabel *aLbl = (UILabel *)[infoBox viewWithTag:202];
            UILabel *mLbl = (UILabel *)[infoBox viewWithTag:203];
            tLbl.hidden = foundLabel;
            aLbl.hidden = foundLabel;
            mLbl.hidden = foundLabel;
            if (!foundLabel) {
                NSString *alb = [item valueForProperty:MPMediaItemPropertyAlbumTitle];
                NSString *art = [item valueForProperty:MPMediaItemPropertyAlbumArtist];
                if (art.length == 0) art = [item valueForProperty:MPMediaItemPropertyArtist];
                NSInteger rows = tv ? [tv numberOfRowsInSection:0] : 0;
                NSString *gen = [item valueForProperty:MPMediaItemPropertyGenre];

                // Compute & cache exact album total duration + track count once per albumPID
                static const char kGMAlbumStatsKey = 0;
                static const char kGMAlbumStatsPIDKey = 0;
                NSNumber *albPID = [item valueForProperty:MPMediaItemPropertyAlbumPersistentID];
                NSString *cachedMeta = (NSString *)objc_getAssociatedObject(hdr, &kGMAlbumStatsKey);
                NSNumber *cachedPID = (NSNumber *)objc_getAssociatedObject(hdr, &kGMAlbumStatsPIDKey);
                if (!cachedMeta || (albPID && (!cachedPID || ![cachedPID isEqualToNumber:albPID]))) {
                    NSInteger trackCount = rows;
                    double totalDur = 0.0;
                    if (albPID) {
                        MPMediaPropertyPredicate *pred = [MPMediaPropertyPredicate predicateWithValue:albPID
                                                                                          forProperty:MPMediaItemPropertyAlbumPersistentID];
                        MPMediaQuery *q = [MPMediaQuery songsQuery];
                        [q addFilterPredicate:pred];
                        NSArray *qItems = q.items;
                        if (qItems.count > 0) {
                            trackCount = (NSInteger)qItems.count;
                            for (MPMediaItem *it in qItems) {
                                totalDur += [[it valueForProperty:MPMediaItemPropertyPlaybackDuration] doubleValue];
                            }
                        }
                    }
                    NSString *durStr = GMFormatDurationSummary(totalDur);
                    NSMutableArray *parts = [NSMutableArray array];
                    if (gen.length > 0) [parts addObject:gen];
                    if (trackCount > 0) [parts addObject:[NSString stringWithFormat:@"%ld bài hát", (long)trackCount]];
                    if (durStr.length > 0) [parts addObject:durStr];
                    cachedMeta = (parts.count > 0) ? [parts componentsJoinedByString:@" · "] : @"";
                    objc_setAssociatedObject(hdr, &kGMAlbumStatsKey, cachedMeta, OBJC_ASSOCIATION_COPY_NONATOMIC);
                    if (albPID) {
                        objc_setAssociatedObject(hdr, &kGMAlbumStatsPIDKey, albPID, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                }
                tLbl.text = alb ? alb : @"";
                aLbl.text = art ? art : @"";
                mLbl.text = cachedMeta ? cachedMeta : @"";
            }

            // Keep any real Shuffle UIButton above infoBox so it stays tappable and visible
            for (UIView *sub in hdr.subviews) {
                if ([sub isKindOfClass:[UIButton class]]) {
                    [hdr bringSubviewToFront:sub];
                }
            }
        }
    }
}

static void GMInspectTableForAlbumHeader(UITableView *tv) {
    if (!tv) return;
    UIView *th = tv.tableHeaderView;
    if (th && th.tag != kGlassPlaylistHdrTag && ![th isKindOfClass:[UISearchBar class]]) {
        if (th.bounds.size.height >= 70.0f && th.bounds.size.height <= 220.0f) {
            // Check if tableHeaderView is a container holding UISearchBar + AlbumHeader
            BOOL hasSearchChild = NO;
            for (UIView *sub in th.subviews) {
                if ([sub isKindOfClass:[UISearchBar class]]) {
                    hasSearchChild = YES;
                } else if (sub.frame.size.width >= 240.0f && sub.frame.size.height >= 70.0f && sub.frame.size.height <= 200.0f) {
                    GMStyleAlbumHeaderView(sub, tv);
                }
            }
            if (!hasSearchChild) {
                GMStyleAlbumHeaderView(th, tv);
            }
        } else if (th.bounds.size.height > 220.0f) {
            for (UIView *sub in th.subviews) {
                if (![sub isKindOfClass:[UISearchBar class]] && sub.frame.size.width >= 240.0f && sub.frame.size.height >= 70.0f) {
                    GMStyleAlbumHeaderView(sub, tv);
                }
            }
        }
    }
    // Also check direct subviews of tv (some iOS 6 iPodUI views insert AlbumHeader directly inside tv!)
    for (UIView *sub in tv.subviews) {
        if (sub.tag == kGlassOverscrollTag || [sub isKindOfClass:[UITableViewCell class]] || [sub isKindOfClass:[UISearchBar class]]) continue;
        NSString *cn = NSStringFromClass([sub class]);
        if ([cn rangeOfString:@"Album"].location != NSNotFound && [cn rangeOfString:@"Header"].location != NSNotFound) {
            GMStyleAlbumHeaderView(sub, tv);
        }
    }
}

%hook IUAlbumHeaderView

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
    CGContextFillRect(ctx, rect);
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.15f alpha:1.0f].CGColor);
    CGContextFillRect(ctx, CGRectMake(0.0f, rect.size.height - 0.5f, rect.size.width, 0.5f));
}

- (void)layoutSubviews {
    %orig;
    UIView *v = self.superview;
    UITableView *tv = nil;
    while (v) {
        if ([v isKindOfClass:[UITableView class]]) { tv = (UITableView *)v; break; }
        v = v.superview;
    }
    GMStyleAlbumHeaderView(self, tv);
}

%end

static void GMEnsureDarkOverscroll(UITableView *tv) {
    if (!tv) return;
    tv.backgroundColor = [UIColor blackColor];
    if (tv.backgroundView) {
        tv.backgroundView.backgroundColor = [UIColor blackColor];
    }
    // Paint ancestor wrapper views black so bouncing never reveals a white container
    UIView *p = tv.superview;
    for (int depth = 0; depth < 4 && p; depth++) {
        p.backgroundColor = [UIColor blackColor];
        if ([p isKindOfClass:[UIWindow class]]) break;
        p = p.superview;
    }
    // Paint any legacy negative-Y overscroll views black (kills the white rectangle above UISearchBar!)
    for (UIView *sub in tv.subviews) {
        if (sub.tag == kGlassOverscrollTag) continue;
        if ([sub isKindOfClass:[UITableViewCell class]] || [sub isKindOfClass:[UISearchBar class]]) continue;
        if (sub.frame.origin.y < -2.0f) {
            sub.backgroundColor = [UIColor blackColor];
            if ([sub isKindOfClass:[UIImageView class]]) sub.hidden = YES;
        }
    }
    if (tv.tableHeaderView) {
        tv.tableHeaderView.backgroundColor = [UIColor blackColor];
        for (UIView *sub in tv.tableHeaderView.subviews) {
            if (sub.frame.origin.y < -2.0f) {
                sub.backgroundColor = [UIColor blackColor];
                if ([sub isKindOfClass:[UIImageView class]]) sub.hidden = YES;
            }
        }
    }
    // Pure-black overscroll shield spanning y = -480 .. +2 above the table header/search bar
    CGFloat w = MAX(320.0f, tv.bounds.size.width);
    UIView *shield = [tv viewWithTag:kGlassOverscrollTag];
    if (!shield) {
        shield = [[UIView alloc] initWithFrame:CGRectMake(0.0f, -480.0f, w, 482.0f)];
        shield.tag = kGlassOverscrollTag;
        shield.backgroundColor = [UIColor blackColor];
        shield.userInteractionEnabled = NO;
        [tv insertSubview:shield atIndex:0];
    } else {
        CGRect sf = CGRectMake(0.0f, -480.0f, w, 482.0f);
        if (!CGRectEqualToRect(shield.frame, sf)) shield.frame = sf;
    }
}

// ============================================================================
// Interactive iOS-Style Fast-Scrub Scrollbar (Replaces A-Z Vertical Index Bar)
// Hold & drag along the right edge to scrub smoothly through long lists!
// ============================================================================
static const char kGMScrollbarKey = 0;

@interface GlassFastScrollbarView : UIView
@property (nonatomic, assign) UITableView *tableView;
@property (nonatomic, strong) UIView *thumbView;
@property (nonatomic, assign) BOOL isScrubbing;
@property (nonatomic, assign) BOOL isBright;
@property (nonatomic, assign) BOOL dimScheduled;
@property (nonatomic, assign) CFAbsoluteTime lastScrollTime;
@property (nonatomic, assign) CGFloat grabOffsetY;
- (id)initWithTableView:(UITableView *)tv;
- (void)syncWithTableView:(BOOL)fromScroll;
@end

@implementation GlassFastScrollbarView

+ (UIColor *)idleThumbColor {
    static UIColor *c = nil;
    if (!c) c = [UIColor colorWithWhite:1.0f alpha:0.26f];
    return c;
}

+ (UIColor *)activeThumbColor {
    static UIColor *c = nil;
    if (!c) c = [UIColor colorWithWhite:1.0f alpha:0.64f];
    return c;
}

- (id)initWithTableView:(UITableView *)tv {
    self = [super initWithFrame:CGRectMake(296.0f, 6.0f, 24.0f, 300.0f)];
    if (self) {
        self.tag = kGlassScrollbarTag;
        self.tableView = tv;
        self.backgroundColor = [UIColor clearColor];
        self.exclusiveTouch = YES;
        self.hidden = YES;

        self.thumbView = [[UIView alloc] initWithFrame:CGRectMake(17.5f, 0.0f, 3.5f, 44.0f)];
        self.thumbView.backgroundColor = [GlassFastScrollbarView idleThumbColor];
        self.thumbView.layer.cornerRadius = 1.75f;
        self.thumbView.userInteractionEnabled = NO;
        [self addSubview:self.thumbView];
    }
    return self;
}

- (void)dealloc {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
}

- (void)checkDimAfterIdle {
    self.dimScheduled = NO;
    if (self.isScrubbing) return;
    CFAbsoluteTime elapsed = CFAbsoluteTimeGetCurrent() - self.lastScrollTime;
    if (elapsed < 0.80) {
        self.dimScheduled = YES;
        [self performSelector:@selector(checkDimAfterIdle) withObject:nil afterDelay:(0.85 - elapsed)];
        return;
    }
    self.isBright = NO;
    [UIView animateWithDuration:0.30 animations:^{
        self.thumbView.backgroundColor = [GlassFastScrollbarView idleThumbColor];
    }];
}

- (void)syncWithTableView:(BOOL)fromScroll {
    UITableView *tv = self.tableView;
    if (!tv || !tv.superview) return;

    // Never show native playlist table's scrollbar on top of our Playlist hero overlay (prevents double scrollbar!)
    UIView *azOv = [tv.superview viewWithTag:kGlassAZOverlayTag];
    if (azOv && !azOv.hidden && tv.superview != azOv) {
        if (!self.hidden) self.hidden = YES;
        return;
    }

    CGFloat contentH = tv.contentSize.height;
    CGFloat viewH = tv.bounds.size.height;
    CGFloat maxOff = contentH - viewH + tv.contentInset.bottom;
    if (contentH <= viewH + 40.0f || maxOff <= 20.0f || viewH < 80.0f) {
        if (!self.hidden) self.hidden = YES;
        return;
    }

    if (self.hidden) self.hidden = NO;

    CGFloat topMargin = 6.0f;
    CGFloat botMargin = (gMiniPlayer && !gMiniPlayer.hidden) ? 62.0f : 8.0f;
    CGFloat barH = MAX(60.0f, tv.frame.size.height - topMargin - botMargin);
    CGRect targetFrame = CGRectMake(CGRectGetMaxX(tv.frame) - 24.0f, tv.frame.origin.y + topMargin, 24.0f, barH);
    if (!CGRectEqualToRect(self.frame, targetFrame)) {
        self.frame = targetFrame;
    }
    if (!fromScroll && [tv.superview.subviews lastObject] != self) {
        [tv.superview bringSubviewToFront:self];
    }

    CGFloat thumbH = MAX(36.0f, MIN(108.0f, barH * (viewH / contentH)));
    CGFloat trackH = MAX(1.0f, barH - thumbH);
    CGFloat minOff = -tv.contentInset.top;
    CGFloat range = MAX(1.0f, maxOff - minOff);
    CGFloat ratio = MIN(1.0f, MAX(0.0f, (tv.contentOffset.y - minOff) / range));
    CGFloat thumbY = ratio * trackH;

    CGFloat thumbW = self.isScrubbing ? 7.5f : 3.5f;
    CGFloat thumbX = self.isScrubbing ? (24.0f - thumbW - 2.5f) : (24.0f - thumbW - 3.0f);
    CGRect tf = CGRectMake(thumbX, thumbY, thumbW, thumbH);
    if (!CGRectEqualToRect(self.thumbView.frame, tf)) {
        self.thumbView.frame = tf;
    }

    if (fromScroll && !self.isScrubbing) {
        self.lastScrollTime = CFAbsoluteTimeGetCurrent();
        if (!self.isBright) {
            self.isBright = YES;
            self.thumbView.backgroundColor = [GlassFastScrollbarView activeThumbColor];
        }
        if (!self.dimScheduled) {
            self.dimScheduled = YES;
            [self performSelector:@selector(checkDimAfterIdle) withObject:nil afterDelay:0.90];
        }
    }
}

- (void)scrubToTouchY:(CGFloat)y {
    UITableView *tv = self.tableView;
    if (!tv) return;
    CGFloat thumbH = self.thumbView.bounds.size.height;
    CGFloat trackH = MAX(1.0f, self.bounds.size.height - thumbH);
    CGFloat ratio = MIN(1.0f, MAX(0.0f, (y - thumbH * 0.5f) / trackH));

    CGFloat minOff = -tv.contentInset.top;
    CGFloat maxOff = MAX(minOff, tv.contentSize.height - tv.bounds.size.height + tv.contentInset.bottom);
    CGFloat targetY = minOff + ratio * (maxOff - minOff);
    [tv setContentOffset:CGPointMake(tv.contentOffset.x, targetY) animated:NO];
    [self syncWithTableView:NO];
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01f) return NO;
    if (self.isScrubbing) return YES;
    CGRect tf = self.thumbView.frame;
    if (tf.size.height < 4.0f) return NO;
    CGRect hitRect = CGRectMake(0.0f, tf.origin.y - 10.0f, self.bounds.size.width, tf.size.height + 20.0f);
    return CGRectContainsPoint(hitRect, point);
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    UITouch *t = [touches anyObject];
    if (!t) return;
    CGFloat y = [t locationInView:self].y;
    self.grabOffsetY = y - CGRectGetMidY(self.thumbView.frame);
    self.isScrubbing = YES;
    self.isBright = YES;
    [UIView animateWithDuration:0.12 animations:^{
        self.thumbView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.95f];
        self.thumbView.layer.cornerRadius = 3.75f;
        [self syncWithTableView:NO];
    }];
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
    UITouch *t = [touches anyObject];
    if (!t) return;
    [self scrubToTouchY:([t locationInView:self].y - self.grabOffsetY)];
}

- (void)finishScrub {
    self.isScrubbing = NO;
    self.isBright = NO;
    [UIView animateWithDuration:0.22 animations:^{
        self.thumbView.layer.cornerRadius = 1.75f;
        self.thumbView.backgroundColor = [GlassFastScrollbarView idleThumbColor];
        [self syncWithTableView:NO];
    }];
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    [self finishScrub];
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    [self finishScrub];
}

@end

static GlassFastScrollbarView *GMEnsureFastScrollbar(UITableView *tv) {
    if (!tv || !tv.superview) return nil;
    GlassFastScrollbarView *bar = (GlassFastScrollbarView *)objc_getAssociatedObject(tv, &kGMScrollbarKey);
    if (!bar) {
        bar = [[GlassFastScrollbarView alloc] initWithTableView:tv];
        objc_setAssociatedObject(tv, &kGMScrollbarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (bar.superview != tv.superview) {
        [tv.superview addSubview:bar];
    }
    return bar;
}

%hook UITableViewIndex

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
    self.userInteractionEnabled = NO;
}

- (void)setHidden:(BOOL)hidden {
    %orig(YES);
}

%end

static void GMStyleDarkFooterOrEmptyRecursive(UIView *root, int depth) {
    if (!root || depth > 5) return;
    if (root.tag == kGlassOverlayTag || root.tag == kGlassMiniTag || root.tag == kGlassScrollbarTag) return;
    if ([root isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)root;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.shadowColor = [UIColor clearColor];
        lbl.shadowOffset = CGSizeZero;
        if (![lbl.textColor isEqual:GMAppleMusicRed()] && ![lbl.textColor isEqual:[UIColor whiteColor]]) {
            lbl.textColor = GMSecondaryGrayColor();
        }
        return;
    }
    if ([root isKindOfClass:[UIButton class]]) {
        UIButton *btn = (UIButton *)root;
        [btn setBackgroundImage:GMRoundedFieldImage(GMDarkSurfaceColor(), MAX(28.0f, btn.bounds.size.height), 9.0f)
                       forState:UIControlStateNormal];
        [btn setBackgroundImage:GMRoundedFieldImage([UIColor colorWithRed:0.18f green:0.18f blue:0.20f alpha:1.0f], MAX(28.0f, btn.bounds.size.height), 9.0f)
                       forState:UIControlStateHighlighted];
        [btn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f] forState:UIControlStateHighlighted];
        [btn setTitleShadowColor:[UIColor clearColor] forState:UIControlStateNormal];
        btn.titleLabel.shadowOffset = CGSizeZero;
        return;
    }
    if ([root isKindOfClass:[UIImageView class]]) {
        UIImageView *iv = (UIImageView *)root;
        // Hide light legacy background/divider image strips in footers or empty views
        if (iv.frame.size.width > 120.0f && (iv.frame.size.height <= 4.0f || iv.frame.size.height >= 40.0f)) {
            iv.hidden = YES;
        }
        return;
    }
    root.backgroundColor = [UIColor blackColor];
    for (UIView *sub in root.subviews) {
        GMStyleDarkFooterOrEmptyRecursive(sub, depth + 1);
    }
}

static void GMStyleTableFooterView(UIView *footer) {
    if (!footer) return;
    GMStyleDarkFooterOrEmptyRecursive(footer, 0);
}

static BOOL GMIsLightOrPatternColor(UIColor *col) {
    if (!col) return YES;
    CGFloat r = 0.0f, g = 0.0f, b = 0.0f, a = 0.0f;
    if ([col getRed:&r green:&g blue:&b alpha:&a]) {
        if (a < 0.05f) return NO;
        return ((r + g + b) > 0.75f);
    }
    CGFloat w = 0.0f;
    if ([col getWhite:&w alpha:&a]) {
        if (a < 0.05f) return NO;
        return (w > 0.25f);
    }
    // Pattern colors (iOS 6 grouped pinstripe backgroundColor!) fail both getRed and getWhite -> YES!
    return YES;
}

%hook UITableView

- (void)setBackgroundColor:(UIColor *)color {
    %orig([UIColor blackColor]);
}

- (void)setBackgroundView:(UIView *)backgroundView {
    if (backgroundView) {
        backgroundView.backgroundColor = [UIColor blackColor];
        for (UIView *sub in backgroundView.subviews) {
            if ([sub isKindOfClass:[UIImageView class]]) sub.hidden = YES;
            else sub.backgroundColor = [UIColor blackColor];
        }
    }
    %orig(backgroundView);
}

- (void)willMoveToSuperview:(UIView *)newSuperview {
    %orig;
    if (!newSuperview) {
        GlassFastScrollbarView *bar = (GlassFastScrollbarView *)objc_getAssociatedObject(self, &kGMScrollbarKey);
        if (bar) {
            [bar removeFromSuperview];
        }
    }
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window) {
        GlassFastScrollbarView *bar = (GlassFastScrollbarView *)objc_getAssociatedObject(self, &kGMScrollbarKey);
        if (bar) bar.hidden = YES;
        return;
    }
    GMApplyDarkAppearanceOnce();
    GMPatchAllCellConfigurationSubclassesOnce();
    self.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.separatorColor = [UIColor clearColor];
    self.showsVerticalScrollIndicator = NO;
    GMEnsureDarkOverscroll(self);
    GMInspectTableForAlbumHeader(self);
    if (self.tableFooterView) GMStyleTableFooterView(self.tableFooterView);
    GlassFastScrollbarView *bar = GMEnsureFastScrollbar(self);
    [bar syncWithTableView:NO];

    __weak UITableView *weakTV = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UITableView *stv = weakTV;
        if (stv && stv.window) {
            GMInspectTableForAlbumHeader(stv);
            GlassFastScrollbarView *b = GMEnsureFastScrollbar(stv);
            [b syncWithTableView:NO];
        }
    });
}

- (void)setContentOffset:(CGPoint)contentOffset {
    %orig;
    GlassFastScrollbarView *bar = (GlassFastScrollbarView *)objc_getAssociatedObject(self, &kGMScrollbarKey);
    if (bar && !bar.isScrubbing) {
        [bar syncWithTableView:YES];
    }
}

- (void)setContentSize:(CGSize)contentSize {
    %orig;
    GlassFastScrollbarView *bar = (GlassFastScrollbarView *)objc_getAssociatedObject(self, &kGMScrollbarKey);
    if (bar) {
        [bar syncWithTableView:NO];
    }
}

- (void)setTableHeaderView:(UIView *)tableHeaderView {
    %orig;
    if (tableHeaderView) {
        tableHeaderView.backgroundColor = [UIColor blackColor];
    }
    GMEnsureDarkOverscroll(self);
    __weak UITableView *weakTV = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UITableView *stv = weakTV;
        if (stv) GMInspectTableForAlbumHeader(stv);
    });
}

- (void)setTableFooterView:(UIView *)tableFooterView {
    %orig;
    if (tableFooterView) {
        GMStyleTableFooterView(tableFooterView);
    }
}

- (void)setSeparatorStyle:(UITableViewCellSeparatorStyle)style {
    %orig(UITableViewCellSeparatorStyleNone);
}

- (void)setSeparatorColor:(UIColor *)color {
    %orig([UIColor clearColor]);
}

- (void)didAddSubview:(UIView *)subview {
    %orig;
    if (!subview || [subview isKindOfClass:[UITableViewCell class]] || [subview isKindOfClass:[UISearchBar class]]) return;
    if (subview.tag == kGlassOverscrollTag) return;
    NSString *clsName = NSStringFromClass([subview class]);
    if ([clsName rangeOfString:@"Index"].location != NSNotFound) {
        subview.hidden = YES;
        subview.alpha = 0.0f;
        subview.userInteractionEnabled = NO;
        return;
    }

    // Style section headers & overscroll backdrops SYNCHRONOUSLY right inside didAddSubview
    // so there is ZERO 1-frame white/silver flash when scrolling or switching tabs rapidly!
    CGRect fNow = subview.frame;
    BOOL namedHeader = ([clsName rangeOfString:@"Header"].location != NSNotFound ||
                        [clsName rangeOfString:@"Section"].location != NSNotFound);
    BOOL looksLikeHeaderNow = (fNow.size.width >= 180.0f && fNow.size.height >= 16.0f && fNow.size.height <= 36.0f);
    if (fNow.origin.y < -2.0f) {
        subview.backgroundColor = [UIColor blackColor];
        if ([subview isKindOfClass:[UIImageView class]]) subview.hidden = YES;
        return;
    }
    if (looksLikeHeaderNow || namedHeader) {
        GMStyleSectionHeaderView(subview);
        return;
    }
    if ([subview isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)subview;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.textColor = GMSecondaryGrayColor();
        lbl.shadowColor = [UIColor clearColor];
        lbl.shadowOffset = CGSizeZero;
        return;
    }

    __weak UIView *weakSub = subview;
    __weak UITableView *weakTV = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *sv = weakSub;
        if (!sv || !sv.superview) return;
        CGRect f = sv.frame;
        if (f.origin.y < -2.0f) {
            sv.backgroundColor = [UIColor blackColor];
            if ([sv isKindOfClass:[UIImageView class]]) sv.hidden = YES;
            return;
        }
        if (f.size.width >= 240.0f && f.size.height >= 70.0f && f.size.height <= 220.0f) {
            GMStyleAlbumHeaderView(sv, weakTV);
            return;
        }
        BOOL looksLikeHeader = (f.size.width >= 180.0f && f.size.height >= 16.0f && f.size.height <= 36.0f);
        if (looksLikeHeader) {
            GMStyleSectionHeaderView(sv);
        }
    });
}

- (void)reloadData {
    self.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.separatorColor = [UIColor clearColor];
    self.showsVerticalScrollIndicator = NO;
    GMEnsureDarkOverscroll(self);
    if (self.tableFooterView) GMStyleTableFooterView(self.tableFooterView);
    %orig;
    __weak UITableView *weakTV = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UITableView *stv = weakTV;
        if (stv) {
            GMInspectTableForAlbumHeader(stv);
            GlassFastScrollbarView *b = GMEnsureFastScrollbar(stv);
            [b syncWithTableView:NO];
        }
    });
}

%end

%hook UISectionHeaderCell

- (void)didMoveToSuperview {
    %orig;
    if (self.superview) {
        GMStyleSectionHeaderView(self);
    }
}

- (void)layoutSubviews {
    %orig;
    GMStyleSectionHeaderView(self);
}

%end

static void GMStyleTableHeaderFooterView(UITableViewHeaderFooterView *hf) {
    if (!hf) return;
    static UIColor *sHdrCol = nil;
    static UIColor *sHdrLine = nil;
    if (!sHdrCol) {
        sHdrCol = [UIColor colorWithRed:0.09f green:0.09f blue:0.10f alpha:0.98f];
        sHdrLine = [UIColor colorWithWhite:0.16f alpha:1.0f];
    }
    if (!hf.backgroundView || hf.backgroundView.tag != kGlassHeaderBgTag) {
        UIView *bg = [[UIView alloc] initWithFrame:hf.bounds];
        bg.tag = kGlassHeaderBgTag;
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        bg.backgroundColor = sHdrCol;
        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0.0f, MAX(0.0f, hf.bounds.size.height - 0.5f), hf.bounds.size.width, 0.5f)];
        line.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        line.backgroundColor = sHdrLine;
        [bg addSubview:line];
        hf.backgroundView = bg;
    }
    hf.contentView.backgroundColor = [UIColor clearColor];
    if (hf.textLabel) {
        hf.textLabel.backgroundColor = [UIColor clearColor];
        hf.textLabel.textColor = GMSecondaryGrayColor();
        hf.textLabel.shadowColor = [UIColor clearColor];
        hf.textLabel.shadowOffset = CGSizeZero;
    }
    GMStyleHeaderLabelsRecursive(hf);
}

%hook UITableViewHeaderFooterView

- (void)didMoveToSuperview {
    %orig;
    if (self.superview) {
        GMStyleTableHeaderFooterView(self);
    }
}

- (void)prepareForReuse {
    %orig;
    GMStyleTableHeaderFooterView(self);
}

- (void)setBackgroundView:(UIView *)backgroundView {
    if (backgroundView && backgroundView.tag != kGlassHeaderBgTag) {
        backgroundView.backgroundColor = [UIColor colorWithRed:0.09f green:0.09f blue:0.10f alpha:0.98f];
        for (UIView *sub in backgroundView.subviews) {
            if ([sub isKindOfClass:[UIImageView class]]) sub.hidden = YES;
        }
    }
    %orig(backgroundView);
}

- (void)layoutSubviews {
    %orig;
    GMStyleTableHeaderFooterView(self);
}

%end

static void GMStyleStandardTableCell(UITableViewCell *cell) {
    static Class sMediaCellCls = Nil;
    if (!sMediaCellCls) sMediaCellCls = NSClassFromString(@"IUMediaTableCell");
    if (sMediaCellCls && [cell isKindOfClass:sMediaCellCls]) return;
    if ([cell.contentView viewWithTag:kGlassSongRowTag] != nil || [cell viewWithTag:kGlassSongRowTag] != nil) {
        GMEnsureCellEdgeMasks(cell, NO);
        return;
    }

    cell.backgroundColor = [UIColor blackColor];
    cell.contentView.backgroundColor = [UIColor clearColor];
    if (cell.backgroundView) {
        cell.backgroundView.backgroundColor = [UIColor blackColor];
        for (UIView *sub in cell.backgroundView.subviews) {
            if ([sub isKindOfClass:[UIImageView class]]) sub.hidden = YES;
            else sub.backgroundColor = [UIColor blackColor];
        }
    }
    if (!cell.selectedBackgroundView || cell.selectedBackgroundView.tag != kGlassSelBgTag) {
        UIView *selBg = [[UIView alloc] initWithFrame:cell.bounds];
        selBg.tag = kGlassSelBgTag;
        selBg.backgroundColor = GMDarkSurfaceColor();
        cell.selectedBackgroundView = selBg;
    }
    if (cell.textLabel && ![cell.textLabel.textColor isEqual:GMAppleMusicRed()]) {
        cell.textLabel.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.shadowColor = [UIColor clearColor];
        cell.textLabel.shadowOffset = CGSizeZero;
    }
    if (cell.detailTextLabel) {
        cell.detailTextLabel.backgroundColor = [UIColor clearColor];
        cell.detailTextLabel.textColor = GMSecondaryGrayColor();
        cell.detailTextLabel.shadowColor = [UIColor clearColor];
        cell.detailTextLabel.shadowOffset = CGSizeZero;
    }
    // Style any custom UILabels added directly inside standard cell contentView
    for (UIView *sub in cell.contentView.subviews) {
        if ([sub isKindOfClass:[UILabel class]] && sub != cell.textLabel && sub != cell.detailTextLabel) {
            UILabel *lbl = (UILabel *)sub;
            lbl.backgroundColor = [UIColor clearColor];
            lbl.shadowColor = [UIColor clearColor];
            lbl.shadowOffset = CGSizeZero;
            if (![lbl.textColor isEqual:GMAppleMusicRed()] && ![lbl.textColor isEqual:GMSecondaryGrayColor()]) {
                lbl.textColor = [UIColor whiteColor];
            }
        }
    }
    // Replace legacy dark-gray iOS 6 disclosure arrow with crisp modern chevron
    if (cell.accessoryType == UITableViewCellAccessoryDisclosureIndicator &&
        (!cell.accessoryView || cell.accessoryView.tag == kGlassChevronTag)) {
        if (!cell.accessoryView) {
            UIImageView *chevIV = [[UIImageView alloc] initWithImage:GMModernChevronImage()];
            chevIV.tag = kGlassChevronTag;
            chevIV.contentMode = UIViewContentModeCenter;
            cell.accessoryView = chevIV;
        }
    } else if (cell.accessoryType != UITableViewCellAccessoryDisclosureIndicator &&
               cell.accessoryView && cell.accessoryView.tag == kGlassChevronTag) {
        cell.accessoryView = nil;
    }
    if (cell.textLabel && cell.textLabel.text.length > 0) {
        UIImage *redIcon = GMIconForTitle(cell.textLabel.text);
        if (redIcon && cell.imageView) {
            if (cell.imageView.image != redIcon) cell.imageView.image = redIcon;
        }
    }
    if (cell.imageView && cell.imageView.image) {
        UIImage *img = cell.imageView.image;
        if (!objc_getAssociatedObject(img, &kGMTintedIconKey)) {
            CGSize sz = img.size;
            if (sz.width > 0.0f && sz.height > 0.0f && sz.width <= 38.0f && sz.height <= 38.0f) {
                cell.imageView.image = GMTintMaskImage(img, GMAppleMusicRed());
            }
        }
    }
    GMEnsureCellEdgeMasks(cell, YES);
    if (!(cell.textLabel && cell.textLabel.text.length > 0)) {
        GMApplyButtonStripToCell(cell);
    }
}

%hook UITableViewCell

- (void)didMoveToSuperview {
    %orig;
    if (!self.superview) return;
    GMStyleStandardTableCell(self);
}

- (void)layoutSubviews {
    %orig;
    static Class sMediaCellCls = Nil;
    if (!sMediaCellCls) sMediaCellCls = NSClassFromString(@"IUMediaTableCell");
    if (sMediaCellCls && [self isKindOfClass:sMediaCellCls]) return;
    UIView *songRow = [self.contentView viewWithTag:kGlassSongRowTag];
    if (songRow != nil) {
        GMEnsureCellEdgeMasks(self, NO);
        GMDarkenCellSeparators(self);
        if (!CGRectEqualToRect(songRow.frame, self.contentView.bounds)) {
            songRow.frame = self.contentView.bounds;
        }
        return;
    }
    
    GMStyleStandardTableCell(self);
    GMDarkenCellSeparators(self);

    // Bắt và che các nút "Sửa/Xóa" sinh ra trễ cho các TableCell thường
    __weak UITableViewCell *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UITableViewCell *strongSelf = weakSelf;
        if (strongSelf && !(strongSelf.textLabel && strongSelf.textLabel.text.length > 0)) {
            GMApplyButtonStripToCell(strongSelf);
        }
    });
}

%end

%hook UINavigationBar

- (void)setBackgroundImage:(UIImage *)backgroundImage forBarMetrics:(UIBarMetrics)barMetrics {
    %orig(GMBlackNavBgImage(), barMetrics);
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    GMApplyDarkAppearanceOnce();
    self.barStyle = UIBarStyleBlack;
    self.translucent = NO;
    self.backgroundColor = [UIColor blackColor];
    self.titleTextAttributes = GMNavTitleAttrs();
    [self setBackgroundImage:GMBlackNavBgImage() forBarMetrics:UIBarMetricsDefault];
}

- (void)layoutSubviews {
    %orig;
    if (!objc_getAssociatedObject(self, &kGMNavBarStyledKey)) {
        objc_setAssociatedObject(self, &kGMNavBarStyledKey, [NSNumber numberWithBool:YES], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        self.barStyle = UIBarStyleBlack;
        self.translucent = NO;
        self.backgroundColor = [UIColor blackColor];
        self.titleTextAttributes = GMNavTitleAttrs();
        [self setBackgroundImage:GMBlackNavBgImage() forBarMetrics:UIBarMetricsDefault];
    }
    for (UIView *sub in self.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"BarBackground"].location != NSNotFound) {
            sub.backgroundColor = [UIColor blackColor];
            if ([sub isKindOfClass:[UIImageView class]]) {
                ((UIImageView *)sub).image = GMBlackNavBgImage();
            }
        } else if ([clsName rangeOfString:@"NavigationItemButtonView"].location != NSNotFound) {
            sub.opaque = NO;
            sub.clearsContextBeforeDrawing = YES;
            sub.backgroundColor = [UIColor clearColor];
            for (UIView *s2 in sub.subviews) {
                if (!s2.hidden) s2.hidden = YES;
            }
            [sub setNeedsDisplay];
        } else if ([clsName rangeOfString:@"NavigationItemView"].location != NSNotFound) {
            for (UIView *s2 in sub.subviews) {
                if ([s2 isKindOfClass:[UILabel class]]) {
                    UILabel *lbl = (UILabel *)s2;
                    lbl.textColor = [UIColor whiteColor];
                    lbl.shadowColor = [UIColor clearColor];
                }
            }
        } else if ([clsName rangeOfString:@"NavigationButton"].location != NSNotFound && [sub isKindOfClass:[UIButton class]]) {
            GMStyleFlatRedNavButton((UIButton *)sub);
        } else if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)sub;
            lbl.textColor = [UIColor whiteColor];
            lbl.shadowColor = [UIColor clearColor];
        }
    }
}

%end

%hook UITabBar

- (void)setBackgroundImage:(UIImage *)backgroundImage {
    %orig(GMBlackTabBgImage());
}

- (void)setSelectedItem:(UITabBarItem *)selectedItem {
    %orig;
    GMUpdateTabBarButtonLabels(self);
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    GMApplyDarkAppearanceOnce();
    self.backgroundColor = [UIColor blackColor];
    [self setBackgroundImage:GMBlackTabBgImage()];
    [self setSelectionIndicatorImage:GMClearPixelImage()];
    GMStyleTabBarItems(self);
}

- (void)setItems:(NSArray *)items animated:(BOOL)animated {
    %orig;
    GMStyleTabBarItems(self);
}

- (void)layoutSubviews {
    %orig;
    if (!objc_getAssociatedObject(self, &kGMTabBarStyledKey)) {
        objc_setAssociatedObject(self, &kGMTabBarStyledKey, [NSNumber numberWithBool:YES], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        self.backgroundColor = [UIColor blackColor];
        [self setBackgroundImage:GMBlackTabBgImage()];
        [self setSelectionIndicatorImage:GMClearPixelImage()];
        GMStyleTabBarItems(self);
    }
    for (UIView *sub in self.subviews) {
        if (sub.frame.size.width <= 3.0f && sub.frame.size.height >= 20.0f) {
            if (!sub.hidden) sub.hidden = YES;
        }
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"TabBarBackground"].location != NSNotFound) {
            sub.backgroundColor = [UIColor blackColor];
            if ([sub isKindOfClass:[UIImageView class]]) {
                ((UIImageView *)sub).image = GMBlackTabBgImage();
            }
        }
    }
    GMUpdateTabBarButtonLabels(self);
}

%end

%hook UITabBarButtonLabel

- (void)setShadowColor:(UIColor *)color {
    %orig([UIColor clearColor]);
}

- (void)setShadowOffset:(CGSize)offset {
    %orig(CGSizeZero);
}

- (void)setTextColor:(UIColor *)color {
    UIView *p = self.superview;
    UITabBar *tb = (p && [p.superview isKindOfClass:[UITabBar class]]) ? (UITabBar *)p.superview : nil;
    if (tb && tb.selectedItem && tb.selectedItem.title && self.text) {
        BOOL isSel = [self.text isEqualToString:tb.selectedItem.title];
        %orig(isSel ? GMAppleMusicRed() : GMSecondaryGrayColor());
        return;
    }
    %orig(color);
}

%end

// ============================================================================
// Dark Mode for "Cấu hình" (UITabBarCustomizeView when tapping Sửa in Thêm)
// ============================================================================
static void GMStyleCustomizeSubviews(UIView *root) {
    UIColor *lightIconCol = [UIColor colorWithWhite:0.88f alpha:1.0f];
    for (UIView *sub in root.subviews) {
        if (sub.tag == kGlassCustomizeBgTag || [sub isKindOfClass:[UINavigationBar class]]) continue;
        if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)sub;
            lbl.backgroundColor = [UIColor clearColor];
            lbl.textColor = [UIColor whiteColor];
            lbl.shadowColor = [UIColor clearColor];
            lbl.shadowOffset = CGSizeZero;
        } else if ([sub isKindOfClass:[UIImageView class]]) {
            UIImageView *iv = (UIImageView *)sub;
            if (iv.frame.size.width > 140.0f) {
                iv.hidden = YES;
            } else if (iv.image && !objc_getAssociatedObject(iv.image, &kGMTintedIconKey)) {
                CGSize sz = iv.image.size;
                if (sz.width > 0.0f && sz.height > 0.0f && sz.width <= 56.0f && sz.height <= 56.0f) {
                    iv.image = GMTintMaskImage(iv.image, lightIconCol);
                }
            }
        } else {
            if (sub.frame.size.width > 200.0f && sub.frame.size.height > 200.0f) {
                sub.backgroundColor = [UIColor blackColor];
            } else {
                sub.backgroundColor = [UIColor clearColor];
            }
            GMStyleCustomizeSubviews(sub);
        }
    }
}

%hook UITabBarCustomizeView

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
    CGContextFillRect(ctx, rect);
}

- (void)layoutSubviews {
    %orig;
    self.backgroundColor = [UIColor blackColor];
    if (self.superview && ![self.superview isKindOfClass:[UIWindow class]]) {
        self.superview.backgroundColor = [UIColor blackColor];
    }
    UIView *bg = [self viewWithTag:kGlassCustomizeBgTag];
    if (!bg) {
        bg = [[UIView alloc] initWithFrame:self.bounds];
        bg.tag = kGlassCustomizeBgTag;
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        bg.backgroundColor = [UIColor blackColor];
        bg.userInteractionEnabled = NO;
        [self insertSubview:bg atIndex:0];
    } else {
        if (!CGRectEqualToRect(bg.frame, self.bounds)) bg.frame = self.bounds;
        if (self.subviews.count > 0 && [self.subviews objectAtIndex:0] != bg) {
            [self sendSubviewToBack:bg];
        }
    }
    GMStyleCustomizeSubviews(self);
}

%end

%hook UINavigationItemButtonView

- (void)drawRect:(CGRect)rect {
    CGContextRef c = UIGraphicsGetCurrentContext();
    if (!c) return;
    CGContextClearRect(c, rect);

    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    // Collapsed back button (e.g. playlist edit mode hides it) -> draw nothing (no "-.-" ghost)
    if (w < 26.0f || h < 14.0f || self.hidden) return;

    UINavigationBar *navBar = [self.superview isKindOfClass:[UINavigationBar class]] ? (UINavigationBar *)self.superview : nil;
    NSString *title = nil;
    if ([self respondsToSelector:@selector(title)]) {
        title = [self title];
    }
    if (title.length == 0 && navBar && navBar.backItem) {
        if (navBar.backItem.backBarButtonItem && navBar.backItem.backBarButtonItem.title.length > 0) {
            title = navBar.backItem.backBarButtonItem.title;
        } else {
            title = navBar.backItem.title;
        }
    }
    if (title.length == 0) {
        for (UIView *sub in self.subviews) {
            if ([sub isKindOfClass:[UILabel class]] && ((UILabel *)sub).text.length > 0) {
                title = ((UILabel *)sub).text;
                break;
            }
        }
    }

    BOOL isPressed = ([self respondsToSelector:@selector(pressed)] && [self pressed]);
    UIColor *ink = isPressed
        ? [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.45f]
        : GMAppleMusicRed();

    // Crisp iOS 18 red back chevron
    CGFloat midY = floorf((float)(h * 0.5f)) + 0.5f;
    [ink setStroke];
    [ink setFill];
    CGContextSetLineWidth(c, 2.2f);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextMoveToPoint(c, 10.5f, midY - 6.5f);
    CGContextAddLineToPoint(c, 3.5f, midY);
    CGContextAddLineToPoint(c, 10.5f, midY + 6.5f);
    CGContextStrokePath(c);

    // Clean flat red back title (auto-fits width cleanly without iOS 6 glossy pill)
    if (title.length > 0 && w > 24.0f) {
        CGFloat textX = 15.0f;
        CGFloat availW = MAX(8.0f, w - textX);
        UIFont *font = [UIFont fontWithName:@"HelveticaNeue" size:15.5f];
        if (!font) font = [UIFont systemFontOfSize:15.5f];
        CGSize tsz = [title sizeWithFont:font];
        if (tsz.width > availW) {
            font = [UIFont fontWithName:@"HelveticaNeue" size:14.0f];
            if (!font) font = [UIFont systemFontOfSize:14.0f];
            tsz = [title sizeWithFont:font];
        }
        if (tsz.width > availW) {
            font = [UIFont fontWithName:@"HelveticaNeue" size:13.0f];
            if (!font) font = [UIFont systemFontOfSize:13.0f];
            tsz = [title sizeWithFont:font];
        }
        CGFloat ty = floorf((float)((h - tsz.height) * 0.5f));
        CGRect tr = CGRectMake(textX, ty, availW, ceilf((float)tsz.height) + 1.0f);
        [title drawInRect:tr withFont:font lineBreakMode:NSLineBreakByTruncatingTail];
    }
}

- (void)didMoveToSuperview {
    %orig;
    self.opaque = NO;
    self.clearsContextBeforeDrawing = YES;
    self.backgroundColor = [UIColor clearColor];
    for (UIView *sub in self.subviews) {
        if (!sub.hidden) sub.hidden = YES;
    }
    [self setNeedsDisplay];
}

- (void)layoutSubviews {
    %orig;
    self.opaque = NO;
    self.clearsContextBeforeDrawing = YES;
    self.backgroundColor = [UIColor clearColor];
    for (UIView *sub in self.subviews) {
        if (!sub.hidden) sub.hidden = YES;
    }
    [self setNeedsDisplay];
}

- (void)setPressed:(BOOL)pressed {
    %orig;
    [self setNeedsDisplay];
}

- (void)setFrame:(CGRect)frame {
    %orig;
    [self setNeedsDisplay];
}

- (void)setBounds:(CGRect)bounds {
    %orig;
    [self setNeedsDisplay];
}

%end

%hook UISearchBar

- (void)setBackgroundImage:(UIImage *)backgroundImage {
    %orig(GMSolidBarImage([UIColor blackColor], 44.0f, nil, NO));
}

- (void)setScopeBarBackgroundImage:(UIImage *)backgroundImage {
    %orig(GMSolidBarImage([UIColor blackColor], 44.0f, nil, NO));
}

- (void)setSearchFieldBackgroundImage:(UIImage *)backgroundImage forState:(UIControlState)state {
    %orig(GMRoundedFieldImage(GMDarkSurfaceColor(), 30.0f, 9.0f), state);
}

- (void)layoutSubviews {
    %orig;
    self.barStyle = UIBarStyleBlack;
    self.backgroundColor = [UIColor blackColor];
    GMStyleSearchBarRecursive(self);

    // Mask out iOS 6 UISearchBar's thin 1px white top border line cleanly
    UIView *topMask = [self viewWithTag:kGlassSearchTopMask];
    CGRect mf = CGRectMake(0.0f, -1.0f, self.bounds.size.width, 3.0f);
    if (!topMask) {
        topMask = [[UIView alloc] initWithFrame:mf];
        topMask.tag = kGlassSearchTopMask;
        topMask.backgroundColor = [UIColor blackColor];
        topMask.userInteractionEnabled = NO;
        [self addSubview:topMask];
    } else if (!CGRectEqualToRect(topMask.frame, mf)) {
        topMask.frame = mf;
    }
    if ([self.subviews lastObject] != topMask) {
        [self bringSubviewToFront:topMask];
    }
}

%end

%hook UINavigationButton

- (void)setBackgroundImage:(UIImage *)image forState:(UIControlState)state {
    %orig(GMClearPixelImage(), state);
}

- (void)setTitleColor:(UIColor *)color forState:(UIControlState)state {
    if (state == UIControlStateHighlighted) {
        %orig([UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.55f], state);
    } else if (state == UIControlStateDisabled) {
        %orig([UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.45f], state);
    } else {
        %orig(GMAppleMusicRed(), state);
    }
}

- (void)setTitleShadowColor:(UIColor *)color forState:(UIControlState)state {
    %orig([UIColor clearColor], state);
}

- (void)didMoveToSuperview {
    %orig;
    if (self.superview) {
        GMStyleFlatRedNavButton((UIButton *)self);
    }
}

- (void)setEnabled:(BOOL)enabled {
    %orig;
    GMStyleFlatRedNavButton((UIButton *)self);
}

- (void)setHighlighted:(BOOL)highlighted {
    %orig;
    GMStyleFlatRedNavButton((UIButton *)self);
}

- (void)layoutSubviews {
    %orig;
    GMStyleFlatRedNavButton((UIButton *)self);
}

%end

%hook IUNowPlayingNavigationButton

- (void)setBackgroundImage:(UIImage *)image forState:(UIControlState)state {
    %orig(GMClearPixelImage(), state);
}

- (void)layoutSubviews {
    %orig;
    GMStyleFlatRedNavButton((UIButton *)self);
    for (UIView *sub in self.subviews) {
        if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)sub;
            lbl.textColor = GMAppleMusicRed();
            lbl.shadowColor = [UIColor clearColor];
            lbl.shadowOffset = CGSizeZero;
        }
    }
}

%end

%hook UIToolbar

- (void)setBackgroundImage:(UIImage *)backgroundImage forToolbarPosition:(UIToolbarPosition)topOrBottom barMetrics:(UIBarMetrics)barMetrics {
    %orig(GMBlackTabBgImage(), topOrBottom, barMetrics);
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    self.barStyle = UIBarStyleBlack;
    self.translucent = NO;
    self.backgroundColor = [UIColor blackColor];
    [self setBackgroundImage:GMBlackTabBgImage() forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
}

- (void)layoutSubviews {
    %orig;
    self.barStyle = UIBarStyleBlack;
    self.translucent = NO;
    self.backgroundColor = [UIColor blackColor];
    for (UIView *sub in self.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"ToolbarBackground"].location != NSNotFound) {
            sub.backgroundColor = [UIColor blackColor];
            if ([sub isKindOfClass:[UIImageView class]]) {
                ((UIImageView *)sub).image = GMBlackTabBgImage();
            }
        } else if ([sub isKindOfClass:[UIButton class]]) {
            GMStyleFlatRedNavButton((UIButton *)sub);
        }
    }
}

%end

%hook UISegmentedControl

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    static UIImage *sSegNorm = nil;
    static UIImage *sSegSel = nil;
    static UIImage *sSegDiv = nil;
    if (!sSegNorm) {
        sSegNorm = GMRoundedFieldImage(GMDarkSurfaceColor(), 28.0f, 7.0f);
        sSegSel  = GMRoundedFieldImage(GMAppleMusicRed(), 28.0f, 7.0f);
        sSegDiv  = GMSolidBarImage([UIColor colorWithWhite:0.22f alpha:1.0f], 28.0f, nil, NO);
    }
    [self setBackgroundImage:sSegNorm forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [self setBackgroundImage:sSegSel  forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    [self setDividerImage:sSegDiv forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
}

%end

// ============================================================================
// Playlist Stats Header + A-Z Alphabet Grouped View (Vietnamese-Aware)
// ============================================================================
static NSString *const kGMPlaylistAZPrefKey = @"Music18PlaylistAZEnabled";

static BOOL GMIsPlaylistAZEnabled(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if ([ud objectForKey:kGMPlaylistAZPrefKey] == nil) return YES;
    return [ud boolForKey:kGMPlaylistAZPrefKey];
}

static void GMSetPlaylistAZEnabled(BOOL enabled) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:enabled forKey:kGMPlaylistAZPrefKey];
    [ud synchronize];
}

static NSString *GMBucketLetterForTitle(NSString *title) {
    if (title.length == 0) return @"#";
    NSString *trimmed = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return @"#";
    unichar ch0 = [trimmed characterAtIndex:0];
    if (ch0 == 0x0110 || ch0 == 0x0111) return @"D"; // Vietnamese Đ / đ -> D
    NSString *first = [trimmed substringToIndex:1];
    NSString *folded = [first stringByFoldingWithOptions:(NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch)
                                                  locale:[NSLocale currentLocale]];
    if (folded.length == 0) return @"#";
    unichar fc = [[folded uppercaseString] characterAtIndex:0];
    if (fc >= 'A' && fc <= 'Z') {
        return [NSString stringWithCharacters:&fc length:1];
    }
    return @"#";
}

static MPMediaPlaylist *GMMatchingPlaylistForVC(UIViewController *vc) {
    if (!vc || !vc.navigationController) return nil;
    NSArray *stack = vc.navigationController.viewControllers;
    if (stack.count < 2) return nil;
    UIViewController *rootVC = [stack objectAtIndex:0];
    NSString *rootCls = NSStringFromClass([rootVC class]);
    NSString *rootTabTitle = rootVC.tabBarItem.title ? rootVC.tabBarItem.title : @"";
    BOOL inPlaylistsTab = ([rootCls rangeOfString:@"Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                           [rootTabTitle rangeOfString:@"DS bài" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                           [rootTabTitle rangeOfString:@"Playlist" options:NSCaseInsensitiveSearch].location != NSNotFound);
    if (!inPlaylistsTab) return nil;

    NSString *vcCls = NSStringFromClass([vc class]);
    if ([vcCls rangeOfString:@"Album" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [vcCls rangeOfString:@"Artist" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [vcCls rangeOfString:@"NowPlaying" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return nil;
    }

    NSString *navTitle = vc.navigationItem.title;
    if (navTitle.length == 0) navTitle = vc.title;
    if (navTitle.length == 0) return nil;

    MPMediaQuery *q = [MPMediaQuery playlistsQuery];
    for (MPMediaPlaylist *pl in q.collections) {
        NSString *name = [pl valueForProperty:MPMediaPlaylistPropertyName];
        if (name && [name isEqualToString:navTitle]) {
            return pl;
        }
    }
    return nil;
}

@interface GlassAZEntry : NSObject
@property (nonatomic, strong) MPMediaItem *item;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, assign) NSInteger origIndex;
@end

@implementation GlassAZEntry
@end

@interface GlassPlaylistAZOverlayView : UIView <UITableViewDataSource, UITableViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, assign) UIViewController *ownerVC;
@property (nonatomic, assign) UITableView *nativeTableView;
@property (nonatomic, copy) NSString *playlistName;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIImageView *heroAmbientBgView;
@property (nonatomic, strong) UIView *heroCoverShadow;
@property (nonatomic, strong) UIImageView *heroCollageView;
@property (nonatomic, strong) UIButton *coverPickerBadge;
@property (nonatomic, strong) UIView *coverMenuOverlay;
@property (nonatomic, strong) UILabel *heroTitleLabel;
@property (nonatomic, strong) UILabel *statsLabel;
@property (nonatomic, strong) UIButton *azToggleBtn;
@property (nonatomic, strong) UIButton *editBtn;
@property (nonatomic, strong) UIButton *shuffleBtn;
@property (nonatomic, strong) UIButton *playBtn;
@property (nonatomic, strong) NSMutableArray *sectionTitles;
@property (nonatomic, strong) NSMutableArray *sectionEntries;
@property (nonatomic, assign) NSInteger totalItemCount;
@property (nonatomic, assign) NSUInteger heroLoadGen;
@property (nonatomic, assign) BOOL inNativeEditMode;
@property (nonatomic, copy) NSString *statsSummaryText;
- (id)initWithFrame:(CGRect)frame ownerVC:(UIViewController *)vc nativeTable:(UITableView *)nativeTV playlistName:(NSString *)name;
- (void)reloadFromPlaylist:(MPMediaPlaylist *)pl;
- (void)syncVisibilityAndNativeHeader;
@end

@implementation GlassPlaylistAZOverlayView

- (UIButton *)makeHeroCircleButtonAt:(CGRect)frame image:(UIImage *)img title:(NSString *)title action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = frame;
    btn.backgroundColor = [UIColor colorWithRed:0.13f green:0.13f blue:0.15f alpha:1.0f];
    btn.layer.cornerRadius = frame.size.height * 0.5f;
    btn.layer.borderWidth = 0.5f;
    btn.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.10f].CGColor;
    if (img) {
        [btn setImage:img forState:UIControlStateNormal];
    }
    if (title.length > 0) {
        btn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:11.0f];
        [btn setTitle:title forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithWhite:0.86f alpha:1.0f] forState:UIControlStateNormal];
    }
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (id)initWithFrame:(CGRect)frame ownerVC:(UIViewController *)vc nativeTable:(UITableView *)nativeTV playlistName:(NSString *)name {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kGlassAZOverlayTag;
        self.ownerVC = vc;
        self.nativeTableView = nativeTV;
        self.playlistName = name;
        self.backgroundColor = [UIColor blackColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.sectionTitles = [NSMutableArray array];
        self.sectionEntries = [NSMutableArray array];

        self.tableView = [[UITableView alloc] initWithFrame:self.bounds style:UITableViewStylePlain];
        self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.tableView.backgroundColor = [UIColor blackColor];
        self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
        self.tableView.rowHeight = 54.0f;
        self.tableView.dataSource = self;
        self.tableView.delegate = self;
        self.tableView.contentInset = UIEdgeInsetsMake(0.0f, 0.0f, 64.0f, 0.0f);
        [self addSubview:self.tableView];

        // Spotify-style Square Cover Hero Header: Ambient Gradient + Centered Square Cover + Left-Aligned Title/Stats + Circular Controls
        CGFloat w = MAX(320.0f, frame.size.width);
        CGFloat coverSide = 162.0f;
        CGFloat coverTop = 14.0f;
        CGFloat totalHdrH = 314.0f;
        UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, totalHdrH)];
        hdr.tag = kGlassPlaylistHdrTag;
        hdr.backgroundColor = [UIColor blackColor];

        // Soft blurred ambient color backdrop fading smoothly down to pure black
        self.heroAmbientBgView = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, 250.0f)];
        self.heroAmbientBgView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.heroAmbientBgView.contentMode = UIViewContentModeScaleAspectFill;
        self.heroAmbientBgView.clipsToBounds = YES;
        self.heroAmbientBgView.alpha = 0.62f;
        self.heroAmbientBgView.userInteractionEnabled = NO;
        [hdr addSubview:self.heroAmbientBgView];

        CAGradientLayer *fade = [CAGradientLayer layer];
        fade.frame = self.heroAmbientBgView.bounds;
        fade.colors = [NSArray arrayWithObjects:
            (id)[UIColor colorWithWhite:0.0f alpha:0.20f].CGColor,
            (id)[UIColor colorWithWhite:0.0f alpha:0.55f].CGColor,
            (id)[UIColor colorWithWhite:0.0f alpha:0.92f].CGColor,
            (id)[UIColor blackColor].CGColor,
            nil];
        fade.locations = [NSArray arrayWithObjects:
            [NSNumber numberWithFloat:0.0f],
            [NSNumber numberWithFloat:0.48f],
            [NSNumber numberWithFloat:0.84f],
            [NSNumber numberWithFloat:1.0f],
            nil];
        [self.heroAmbientBgView.layer addSublayer:fade];

        // Centered Square Rounded Playlist Cover (1:1 aspect ratio, soft drop shadow, tappable to change photo)
        CGFloat coverX = floorf((float)((w - coverSide) * 0.5f));
        self.heroCoverShadow = [[UIView alloc] initWithFrame:CGRectMake(coverX, coverTop, coverSide, coverSide)];
        self.heroCoverShadow.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
        self.heroCoverShadow.backgroundColor = [UIColor clearColor];
        self.heroCoverShadow.layer.shadowColor = [UIColor blackColor].CGColor;
        self.heroCoverShadow.layer.shadowOpacity = 0.55f;
        self.heroCoverShadow.layer.shadowRadius = 14.0f;
        self.heroCoverShadow.layer.shadowOffset = CGSizeMake(0.0f, 8.0f);
        self.heroCoverShadow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.heroCoverShadow.bounds cornerRadius:8.0f].CGPath;
        [hdr addSubview:self.heroCoverShadow];

        self.heroCollageView = [[UIImageView alloc] initWithFrame:self.heroCoverShadow.bounds];
        self.heroCollageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.heroCollageView.contentMode = UIViewContentModeScaleAspectFill;
        self.heroCollageView.layer.cornerRadius = 8.0f;
        self.heroCollageView.clipsToBounds = YES;
        self.heroCollageView.userInteractionEnabled = YES;
        self.heroCollageView.backgroundColor = [UIColor colorWithRed:0.12f green:0.12f blue:0.14f alpha:1.0f];
        UITapGestureRecognizer *heroTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onHeroCoverTapped)];
        [self.heroCollageView addGestureRecognizer:heroTap];
        [self.heroCoverShadow addSubview:self.heroCollageView];

        // Subtle translucent camera badge tucked at bottom-right inside square cover
        self.coverPickerBadge = [UIButton buttonWithType:UIButtonTypeCustom];
        self.coverPickerBadge.frame = CGRectMake(coverSide - 32.0f, coverSide - 32.0f, 26.0f, 26.0f);
        self.coverPickerBadge.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.52f];
        self.coverPickerBadge.layer.cornerRadius = 13.0f;
        self.coverPickerBadge.layer.borderWidth = 0.5f;
        self.coverPickerBadge.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.24f].CGColor;
        [self.coverPickerBadge setImage:GMCameraBadgeIcon([UIColor colorWithWhite:0.95f alpha:1.0f]) forState:UIControlStateNormal];
        [self.coverPickerBadge addTarget:self action:@selector(onHeroCoverTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.heroCollageView addSubview:self.coverPickerBadge];

        // Left-aligned bold white Playlist title right below square cover (Spotify style)
        CGFloat titleY = coverTop + coverSide + 14.0f;
        self.heroTitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, titleY, w - 32.0f, 28.0f)];
        self.heroTitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.heroTitleLabel.backgroundColor = [UIColor clearColor];
        self.heroTitleLabel.textColor = [UIColor whiteColor];
        self.heroTitleLabel.textAlignment = NSTextAlignmentLeft;
        self.heroTitleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:22.0f];
        if (!self.heroTitleLabel.font) self.heroTitleLabel.font = [UIFont boldSystemFontOfSize:22.0f];
        self.heroTitleLabel.adjustsFontSizeToFitWidth = YES;
        self.heroTitleLabel.minimumScaleFactor = 0.70f;
        self.heroTitleLabel.text = name ? name : @"";
        [hdr addSubview:self.heroTitleLabel];

        // Left-aligned stats subtitle ("306 bài hát · 20 giờ 32 phút")
        self.statsLabel = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, titleY + 30.0f, w - 32.0f, 18.0f)];
        self.statsLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.statsLabel.backgroundColor = [UIColor clearColor];
        self.statsLabel.textColor = GMSecondaryGrayColor();
        self.statsLabel.textAlignment = NSTextAlignmentLeft;
        self.statsLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:12.5f];
        [hdr addSubview:self.statsLabel];

        // Keep exact Action Row: 3 dark circular buttons on left (Shuffle, Edit, A-Z) + 1 large white Play circle on right
        CGFloat rowMidY = titleY + 84.0f;
        UIColor *whiteInk = [UIColor colorWithWhite:0.94f alpha:1.0f];

        self.shuffleBtn = [self makeHeroCircleButtonAt:CGRectMake(16.0f, rowMidY - 19.0f, 38.0f, 38.0f)
                                                 image:GMShuffleIcon(whiteInk)
                                                 title:nil
                                                action:@selector(onAZShuffleTapped)];
        [hdr addSubview:self.shuffleBtn];

        self.editBtn = [self makeHeroCircleButtonAt:CGRectMake(66.0f, rowMidY - 19.0f, 38.0f, 38.0f)
                                              image:GMPencilIcon(whiteInk)
                                              title:nil
                                             action:@selector(onOpenNativeEdit)];
        [hdr addSubview:self.editBtn];

        self.azToggleBtn = [self makeHeroCircleButtonAt:CGRectMake(116.0f, rowMidY - 19.0f, 38.0f, 38.0f)
                                                  image:nil
                                                  title:@"A–Z"
                                                 action:@selector(onToggleAZMode)];
        [hdr addSubview:self.azToggleBtn];

        self.playBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        self.playBtn.frame = CGRectMake(w - 16.0f - 50.0f, rowMidY - 25.0f, 50.0f, 50.0f);
        self.playBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        self.playBtn.backgroundColor = [UIColor whiteColor];
        self.playBtn.layer.cornerRadius = 25.0f;
        [self.playBtn setImage:GMPlayIconTinted(19.0f, [UIColor colorWithWhite:0.06f alpha:1.0f]) forState:UIControlStateNormal];
        [self.playBtn addTarget:self action:@selector(onAZPlayTapped) forControlEvents:UIControlEventTouchUpInside];
        [hdr addSubview:self.playBtn];

        UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0.0f, totalHdrH - 0.5f, w, 0.5f)];
        sep.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        sep.backgroundColor = [UIColor colorWithWhite:0.14f alpha:1.0f];
        [hdr addSubview:sep];

        [self updateAZToggleVisual];
        self.tableView.tableHeaderView = hdr;
    }
    return self;
}

- (void)dealloc {
    if (self.nativeTableView && objc_getAssociatedObject(self.nativeTableView, &kGMPlaylistOverlayKey) == self) {
        objc_setAssociatedObject(self.nativeTableView, &kGMPlaylistOverlayKey, nil, OBJC_ASSOCIATION_ASSIGN);
    }
    self.tableView.dataSource = nil;
    self.tableView.delegate = nil;
}

- (void)updateAZToggleVisual {
    BOOL azOn = GMIsPlaylistAZEnabled();
    if (azOn) {
        self.azToggleBtn.backgroundColor = [UIColor colorWithRed:0.98f green:0.14f blue:0.24f alpha:0.24f];
        self.azToggleBtn.layer.borderColor = [GMAppleMusicRed() colorWithAlphaComponent:0.60f].CGColor;
        [self.azToggleBtn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
    } else {
        self.azToggleBtn.backgroundColor = [UIColor colorWithRed:0.13f green:0.13f blue:0.15f alpha:1.0f];
        self.azToggleBtn.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.10f].CGColor;
        [self.azToggleBtn setTitleColor:[UIColor colorWithWhite:0.84f alpha:1.0f] forState:UIControlStateNormal];
    }
}

- (void)loadHeroCollageForPlaylist:(MPMediaPlaylist *)pl {
    GMInitThumbPipelineOnce();
    NSNumber *plPID = pl ? [pl valueForProperty:MPMediaPlaylistPropertyPersistentID] : nil;
    NSString *plName = pl ? [pl valueForProperty:MPMediaPlaylistPropertyName] : self.playlistName;
    NSInteger cnt = pl ? (NSInteger)pl.items.count : 0;
    NSString *idPart = [NSString stringWithFormat:@"%@_%ld_%lu", (plPID ? plPID : (plName ? plName : @"0")), (long)cnt, (unsigned long)gPlaylistCoverRevision];
    NSString *cacheKey = [@"PLSQ_" stringByAppendingString:idPart];
    NSString *blurKey = [@"PLAMB_" stringByAppendingString:idPart];
    UIImage *cached = [gSongThumbCache objectForKey:cacheKey];
    UIImage *cachedBlur = [gSongThumbCache objectForKey:blurKey];
    if (cached) {
        self.heroCollageView.image = cached;
        if (cachedBlur) self.heroAmbientBgView.image = cachedBlur;
        return;
    }

    self.heroLoadGen += 1;
    NSUInteger myGen = self.heroLoadGen;
    CGSize targetSz = CGSizeMake(162.0f, 162.0f);

    __weak GlassPlaylistAZOverlayView *weakSelf = self;
    dispatch_async(gThumbQueue, ^{
        GlassPlaylistAZOverlayView *checkSelf = weakSelf;
        if (!checkSelf || checkSelf.heroLoadGen != myGen) return;
        UIImage *collage = GMRenderPlaylistCollage(pl, targetSz, 0.0f, NO);
        if (!collage) return;
        UIImage *ambient = GMBlurredBackgroundImage(collage);
        [gSongThumbCache setObject:collage forKey:cacheKey];
        if (ambient) [gSongThumbCache setObject:ambient forKey:blurKey];
        dispatch_async(dispatch_get_main_queue(), ^{
            GlassPlaylistAZOverlayView *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.heroLoadGen != myGen) return;
            strongSelf.heroCollageView.image = collage;
            if (ambient) strongSelf.heroAmbientBgView.image = ambient;
        });
    });
}

- (void)refreshRootPlaylistsTab {
    UINavigationController *nav = self.ownerVC ? self.ownerVC.navigationController : nil;
    if (nav && nav.viewControllers.count > 0) {
        UIViewController *rootVC = [nav.viewControllers objectAtIndex:0];
        if (rootVC && rootVC.isViewLoaded) {
            UITableView *rootTV = GMFindFirstTableViewInView(rootVC.view);
            if (rootTV) [rootTV reloadData];
        }
    }
}

- (void)dismissCoverMenuAnimated:(BOOL)animated {
    UIView *ov = self.coverMenuOverlay;
    if (!ov) return;
    self.coverMenuOverlay = nil;
    if (!animated) {
        [ov removeFromSuperview];
        return;
    }
    UIView *card = [ov viewWithTag:9801];
    GMFluidAnimate(0.22, ^{
        ov.alpha = 0.0f;
        if (card) card.transform = CGAffineTransformMakeTranslation(0.0f, card.bounds.size.height + 24.0f);
    }, ^(BOOL finished) {
        [ov removeFromSuperview];
    });
}

- (void)onCoverMenuBackdropTapped {
    [self dismissCoverMenuAnimated:YES];
}

- (void)openSystemPhotoPicker {
    [self dismissCoverMenuAnimated:NO];
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) return;
    UIViewController *presenter = (self.ownerVC && self.ownerVC.tabBarController)
        ? (UIViewController *)self.ownerVC.tabBarController
        : self.ownerVC;
    if (!presenter) return;

    UIImagePickerController *picker = [[UIImagePickerController alloc] init];
    picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    picker.allowsEditing = YES;
    picker.delegate = self;
    [presenter presentViewController:picker animated:YES completion:nil];
}

- (void)onResetCustomCoverTapped {
    [self dismissCoverMenuAnimated:YES];
    MPMediaPlaylist *pl = GMMatchingPlaylistForVC(self.ownerVC);
    GMDeleteCustomPlaylistCover(pl, self.playlistName);
    [self loadHeroCollageForPlaylist:pl];
    [self refreshRootPlaylistsTab];
}

- (void)onHeroCoverTapped {
    MPMediaPlaylist *pl = GMMatchingPlaylistForVC(self.ownerVC);
    UIImage *existing = GMLoadCustomPlaylistCover(pl, self.playlistName);
    if (!existing) {
        [self openSystemPhotoPicker];
        return;
    }

    [self dismissCoverMenuAnimated:NO];
    CGRect b = self.bounds;
    UIView *ov = [[UIView alloc] initWithFrame:b];
    ov.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.56f];
    ov.alpha = 0.0f;
    UIButton *bg = [UIButton buttonWithType:UIButtonTypeCustom];
    bg.frame = b;
    [bg addTarget:self action:@selector(onCoverMenuBackdropTapped) forControlEvents:UIControlEventTouchUpInside];
    [ov addSubview:bg];

    CGFloat pad = 12.0f;
    CGFloat cardW = b.size.width - pad * 2.0f;
    CGFloat cardH = 198.0f;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(pad, b.size.height - cardH - 12.0f, cardW, cardH)];
    card.tag = 9801;
    card.backgroundColor = [UIColor colorWithRed:0.11f green:0.11f blue:0.13f alpha:0.97f];
    card.layer.cornerRadius = 18.0f;
    card.layer.borderWidth = 0.5f;
    card.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.16f].CGColor;
    card.clipsToBounds = YES;
    card.transform = CGAffineTransformMakeTranslation(0.0f, cardH + 24.0f);
    [ov addSubview:card];

    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 14.0f, cardW - 32.0f, 22.0f)];
    hdr.backgroundColor = [UIColor clearColor];
    hdr.textColor = [UIColor whiteColor];
    hdr.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:15.5f];
    hdr.text = @"Ảnh bìa danh sách phát";
    [card addSubview:hdr];

    CGFloat padX = 14.0f;
    UIButton *pickBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    pickBtn.frame = CGRectMake(padX, 46.0f, cardW - padX * 2.0f, 40.0f);
    pickBtn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
    pickBtn.layer.cornerRadius = 11.0f;
    pickBtn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.5f];
    [pickBtn setTitle:@"Chọn ảnh khác từ Thư viện" forState:UIControlStateNormal];
    [pickBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [pickBtn addTarget:self action:@selector(openSystemPhotoPicker) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:pickBtn];

    UIButton *resetBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    resetBtn.frame = CGRectMake(padX, 94.0f, cardW - padX * 2.0f, 40.0f);
    resetBtn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
    resetBtn.layer.cornerRadius = 11.0f;
    resetBtn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.5f];
    [resetBtn setTitle:@"Khôi phục ảnh ghép 2×2" forState:UIControlStateNormal];
    [resetBtn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
    [resetBtn addTarget:self action:@selector(onResetCustomCoverTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:resetBtn];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    closeBtn.frame = CGRectMake(padX, 144.0f, cardW - padX * 2.0f, 38.0f);
    closeBtn.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.04f];
    closeBtn.layer.cornerRadius = 11.0f;
    closeBtn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:14.0f];
    [closeBtn setTitle:@"Đóng" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor colorWithWhite:0.74f alpha:1.0f] forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(onCoverMenuBackdropTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:closeBtn];

    [self addSubview:ov];
    self.coverMenuOverlay = ov;
    GMFluidAnimate(0.26, ^{
        ov.alpha = 1.0f;
        card.transform = CGAffineTransformIdentity;
    }, nil);
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *picked = [info objectForKey:UIImagePickerControllerEditedImage];
    if (!picked) picked = [info objectForKey:UIImagePickerControllerOriginalImage];
    if (picked) {
        MPMediaPlaylist *pl = GMMatchingPlaylistForVC(self.ownerVC);
        if (GMSaveCustomPlaylistCover(picked, pl, self.playlistName)) {
            [self loadHeroCollageForPlaylist:pl];
            [self refreshRootPlaylistsTab];
        }
    }
    [picker dismissViewControllerAnimated:YES completion:nil];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}

- (void)reloadFromPlaylist:(MPMediaPlaylist *)pl {
    [self.sectionTitles removeAllObjects];
    [self.sectionEntries removeAllObjects];

    NSString *plName = pl ? [pl valueForProperty:MPMediaPlaylistPropertyName] : nil;
    if (plName.length > 0) {
        self.playlistName = plName;
        self.heroTitleLabel.text = plName;
    }

    NSArray *items = pl ? pl.items : nil;
    self.totalItemCount = (NSInteger)items.count;
    BOOL azOn = GMIsPlaylistAZEnabled();

    double totalDur = 0.0;
    NSMutableArray *allEntries = [NSMutableArray arrayWithCapacity:items.count];
    NSMutableDictionary *buckets = azOn ? [NSMutableDictionary dictionary] : nil;

    for (NSUInteger i = 0; i < items.count; i++) {
        MPMediaItem *it = [items objectAtIndex:i];
        double dur = [[it valueForProperty:MPMediaItemPropertyPlaybackDuration] doubleValue];
        totalDur += dur;
        NSString *t = [it valueForProperty:MPMediaItemPropertyTitle];
        NSString *a = [it valueForProperty:MPMediaItemPropertyArtist];
        if (!t) t = @"";
        if (!a) a = @"";

        GlassAZEntry *entry = [[GlassAZEntry alloc] init];
        entry.item = it;
        entry.title = t;
        entry.artist = a;
        entry.origIndex = (NSInteger)i;
        NSString *durText = (dur > 0.5) ? GMFormatTime(dur, NO) : @"";
        if (a.length > 0 && durText.length > 0) {
            entry.subtitle = [NSString stringWithFormat:@"%@ · %@", a, durText];
        } else if (a.length > 0) {
            entry.subtitle = a;
        } else {
            entry.subtitle = durText;
        }

        if (azOn) {
            NSString *letter = GMBucketLetterForTitle(t);
            NSMutableArray *arr = [buckets objectForKey:letter];
            if (!arr) {
                arr = [NSMutableArray array];
                [buckets setObject:arr forKey:letter];
            }
            [arr addObject:entry];
        } else {
            [allEntries addObject:entry];
        }
    }

    NSString *durStr = GMFormatDurationSummary(totalDur);
    if (self.totalItemCount > 0 && durStr.length > 0) {
        self.statsSummaryText = [NSString stringWithFormat:@"%ld bài hát · %@", (long)self.totalItemCount, durStr];
    } else if (self.totalItemCount > 0) {
        self.statsSummaryText = [NSString stringWithFormat:@"%ld bài hát", (long)self.totalItemCount];
    } else {
        self.statsSummaryText = @"0 bài hát";
    }
    self.statsLabel.text = self.statsSummaryText;

    if (azOn) {
        NSArray *sortedKeys = [[buckets allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
            BOOL aHash = [a isEqualToString:@"#"];
            BOOL bHash = [b isEqualToString:@"#"];
            if (aHash && !bHash) return NSOrderedDescending;
            if (!aHash && bHash) return NSOrderedAscending;
            return [a compare:b];
        }];
        for (NSString *key in sortedKeys) {
            NSMutableArray *arr = [buckets objectForKey:key];
            [arr sortUsingComparator:^NSComparisonResult(GlassAZEntry *e1, GlassAZEntry *e2) {
                return [e1.title localizedCaseInsensitiveCompare:e2.title];
            }];
            [self.sectionTitles addObject:key];
            [self.sectionEntries addObject:arr];
        }
    } else if (allEntries.count > 0) {
        [self.sectionTitles addObject:@""];
        [self.sectionEntries addObject:allEntries];
    }

    [self updateAZToggleVisual];
    [self loadHeroCollageForPlaylist:pl];
    [self.tableView reloadData];
    [self syncVisibilityAndNativeHeader];
}

- (void)installNativeStatsHeader {
    UITableView *ntv = self.nativeTableView;
    if (!ntv) return;
    if (ntv.tableHeaderView && ntv.tableHeaderView.tag != kGlassPlaylistHdrTag) return;

    CGFloat w = MAX(320.0f, ntv.bounds.size.width);
    UIView *hdr = ntv.tableHeaderView;
    if (!hdr || hdr.tag != kGlassPlaylistHdrTag) {
        hdr = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, 34.0f)];
        hdr.tag = kGlassPlaylistHdrTag;
        hdr.backgroundColor = [UIColor blackColor];

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14.0f, 6.0f, w - 116.0f, 22.0f)];
        lbl.tag = 301;
        lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.textColor = GMSecondaryGrayColor();
        lbl.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:12.5f];
        [hdr addSubview:lbl];

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.tag = 302;
        btn.frame = CGRectMake(w - 96.0f, 4.0f, 84.0f, 26.0f);
        btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        btn.backgroundColor = GMDarkSurfaceColor();
        btn.layer.cornerRadius = 13.0f;
        btn.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:12.0f];
        [btn setTitle:@"Quay lại" forState:UIControlStateNormal];
        [btn setTitleColor:GMAppleMusicRed() forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(onReturnFromNativeEdit) forControlEvents:UIControlEventTouchUpInside];
        [hdr addSubview:btn];

        ntv.tableHeaderView = hdr;
    }
    UILabel *lbl = (UILabel *)[hdr viewWithTag:301];
    if (lbl) lbl.text = self.statsSummaryText ? self.statsSummaryText : @"";
}

- (void)syncVisibilityAndNativeHeader {
    [self installNativeStatsHeader];
    BOOL editingNative = self.inNativeEditMode || (self.nativeTableView && self.nativeTableView.editing);
    BOOL wantHero = (self.totalItemCount > 0) && !editingNative;
    self.hidden = !wantHero;
    if (self.nativeTableView) {
        GlassFastScrollbarView *nativeBar = (GlassFastScrollbarView *)objc_getAssociatedObject(self.nativeTableView, &kGMScrollbarKey);
        if (nativeBar) {
            if (wantHero) nativeBar.hidden = YES;
            else [nativeBar syncWithTableView:NO];
        }
    }
    if (wantHero && self.superview) {
        [self.superview bringSubviewToFront:self];
    }
}

- (void)onReturnFromNativeEdit {
    self.inNativeEditMode = NO;
    UITableView *ntv = self.nativeTableView;
    BOOL wasEditing = (ntv && ntv.editing);
    if (wasEditing) {
        BOOL clickedDone = NO;
        for (UITableViewCell *cell in ntv.visibleCells) {
            GlassButtonStripView *strip = (GlassButtonStripView *)[cell viewWithTag:kGlassBtnStripTag];
            if (!strip) continue;
            for (UIView *sub in strip.subviews) {
                if ([sub isKindOfClass:[UIButton class]]) {
                    UIButton *b = (UIButton *)sub;
                    NSString *t = [b titleForState:UIControlStateNormal];
                    if (t && ([t rangeOfString:@"Xong" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                              [t rangeOfString:@"Done" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
                        [b sendActionsForControlEvents:UIControlEventTouchUpInside];
                        clickedDone = YES;
                        break;
                    }
                }
            }
            if (clickedDone) break;
        }
        if (!clickedDone) {
            [ntv setEditing:NO animated:NO];
        }
    }

    __weak GlassPlaylistAZOverlayView *weakSelf = self;
    void (^finishReturn)(void) = ^{
        GlassPlaylistAZOverlayView *strongSelf = weakSelf;
        if (!strongSelf) return;
        MPMediaPlaylist *pl = GMMatchingPlaylistForVC(strongSelf.ownerVC);
        if (pl) {
            [strongSelf reloadFromPlaylist:pl];
        } else {
            [strongSelf syncVisibilityAndNativeHeader];
        }
    };
    if (wasEditing) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), finishReturn);
    } else {
        finishReturn();
    }
}

- (void)onToggleAZMode {
    BOOL next = !GMIsPlaylistAZEnabled();
    GMSetPlaylistAZEnabled(next);
    MPMediaPlaylist *pl = GMMatchingPlaylistForVC(self.ownerVC);
    if (pl) {
        [self reloadFromPlaylist:pl];
    } else {
        [self updateAZToggleVisual];
    }
}

- (void)onOpenNativeEdit {
    self.inNativeEditMode = YES;
    [self syncVisibilityAndNativeHeader];
    UITableView *ntv = self.nativeTableView;
    if (!ntv) return;
    objc_setAssociatedObject(ntv, &kGMPlaylistOverlayKey, self, OBJC_ASSOCIATION_ASSIGN);
    [ntv setContentOffset:CGPointZero animated:NO];
    for (UITableViewCell *cell in ntv.visibleCells) {
        GlassPlayShuffleRowView *psRow = (GlassPlayShuffleRowView *)[cell viewWithTag:kGlassPlayShuffleTag];
        if (psRow) [psRow syncModeForParentTable];
    }
}

- (NSInteger)totalNativeRows {
    UITableView *ntv = self.nativeTableView;
    if (!ntv) return 0;
    NSInteger secs = [ntv numberOfSections];
    NSInteger total = 0;
    for (NSInteger s = 0; s < secs; s++) {
        total += [ntv numberOfRowsInSection:s];
    }
    return total;
}

- (NSIndexPath *)nativeIndexPathForFlatIndex:(NSInteger)flatIdx {
    UITableView *ntv = self.nativeTableView;
    if (!ntv || flatIdx < 0) return nil;
    NSInteger secs = [ntv numberOfSections];
    NSInteger running = 0;
    for (NSInteger s = 0; s < secs; s++) {
        NSInteger rows = [ntv numberOfRowsInSection:s];
        if (flatIdx < running + rows) {
            return [NSIndexPath indexPathForRow:(flatIdx - running) inSection:s];
        }
        running += rows;
    }
    return nil;
}

- (NSInteger)nativeSongRowOffset {
    NSInteger totalRows = [self totalNativeRows];
    if (totalRows > self.totalItemCount) {
        return totalRows - self.totalItemCount;
    }
    return 0;
}

- (void)playNativeOrigIndex:(NSInteger)origIdx {
    UITableView *ntv = self.nativeTableView;
    if (!ntv || ![ntv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) return;
    [ntv layoutIfNeeded];
    NSInteger offset = [self nativeSongRowOffset];
    NSIndexPath *targetIP = [self nativeIndexPathForFlatIndex:(offset + origIdx)];
    if (!targetIP) return;
    @try {
        [ntv scrollToRowAtIndexPath:targetIP atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
        [ntv selectRowAtIndexPath:targetIP animated:NO scrollPosition:UITableViewScrollPositionNone];
        [ntv.delegate tableView:ntv didSelectRowAtIndexPath:targetIP];
    } @catch (NSException *e) {}
}

- (void)onAZPlayTapped {
    MPAVController *player = GMGetPlayer(nil);
    if (player && [player respondsToSelector:@selector(setShuffleType:)]) {
        [player setShuffleType:0];
    }
    if (self.sectionEntries.count > 0) {
        NSArray *firstSec = [self.sectionEntries objectAtIndex:0];
        if (firstSec.count > 0) {
            GlassAZEntry *first = [firstSec objectAtIndex:0];
            [self playNativeOrigIndex:first.origIndex];
        }
    }
}

- (void)onAZShuffleTapped {
    UITableView *ntv = self.nativeTableView;
    if (!ntv || ![ntv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) return;
    [ntv layoutIfNeeded];
    NSInteger offset = [self nativeSongRowOffset];
    NSIndexPath *shufIP = (offset >= 1) ? [self nativeIndexPathForFlatIndex:(offset - 1)] : nil;
    if (shufIP) {
        @try {
            [ntv scrollToRowAtIndexPath:shufIP atScrollPosition:UITableViewScrollPositionTop animated:NO];
            [ntv.delegate tableView:ntv didSelectRowAtIndexPath:shufIP];
        } @catch (NSException *e) {}
    } else {
        MPAVController *player = GMGetPlayer(nil);
        if (player && [player respondsToSelector:@selector(setShuffleType:)]) [player setShuffleType:1];
        [self playNativeOrigIndex:0];
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.sectionTitles.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section < 0 || (NSUInteger)section >= self.sectionEntries.count) return 0;
    NSArray *arr = [self.sectionEntries objectAtIndex:(NSUInteger)section];
    return (NSInteger)arr.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (!GMIsPlaylistAZEnabled()) return 0.0f;
    if (section < 0 || (NSUInteger)section >= self.sectionTitles.count) return 0.0f;
    NSString *t = [self.sectionTitles objectAtIndex:(NSUInteger)section];
    return (t.length > 0) ? 24.0f : 0.0f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (!GMIsPlaylistAZEnabled()) return nil;
    if (section < 0 || (NSUInteger)section >= self.sectionTitles.count) return nil;
    NSString *title = [self.sectionTitles objectAtIndex:(NSUInteger)section];
    if (title.length == 0) return nil;

    CGFloat w = MAX(320.0f, tableView.bounds.size.width);
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, 24.0f)];
    hdr.backgroundColor = [UIColor colorWithRed:0.09f green:0.09f blue:0.10f alpha:0.98f];

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14.0f, 2.0f, w - 28.0f, 20.0f)];
    lbl.backgroundColor = [UIColor clearColor];
    lbl.textColor = GMSecondaryGrayColor();
    lbl.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.0f];
    if (!lbl.font) lbl.font = [UIFont boldSystemFontOfSize:14.0f];
    lbl.text = title;
    [hdr addSubview:lbl];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 23.5f, w, 0.5f)];
    line.backgroundColor = [UIColor colorWithWhite:0.16f alpha:1.0f];
    [hdr addSubview:line];
    return hdr;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *kCellID = @"GlassAZSongCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kCellID];
        cell.backgroundColor = [UIColor blackColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.clipsToBounds = YES;
        GlassSongRowView *row = [[GlassSongRowView alloc] initWithFrame:cell.contentView.bounds];
        [cell.contentView addSubview:row];
    }
    GlassSongRowView *row = (GlassSongRowView *)[cell.contentView viewWithTag:kGlassSongRowTag];
    if (row && indexPath.section >= 0 && (NSUInteger)indexPath.section < self.sectionEntries.count) {
        NSArray *arr = [self.sectionEntries objectAtIndex:(NSUInteger)indexPath.section];
        if (indexPath.row >= 0 && (NSUInteger)indexPath.row < arr.count) {
            GlassAZEntry *entry = [arr objectAtIndex:(NSUInteger)indexPath.row];
            [row configureWithMediaItem:entry.item isAlbum:NO fallbackTitle:entry.title fallbackSubtitle:entry.artist];
            if (entry.subtitle.length > 0) {
                row.artistLabel.text = entry.subtitle;
            }
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    if (indexPath.section < 0 || (NSUInteger)indexPath.section >= self.sectionEntries.count) return;
    NSArray *arr = [self.sectionEntries objectAtIndex:(NSUInteger)indexPath.section];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= arr.count) return;
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
    GlassSongRowView *row = cell ? (GlassSongRowView *)[cell.contentView viewWithTag:kGlassSongRowTag] : nil;
    if (row) {
        [row setHighlightedState:YES];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.14 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [row setHighlightedState:NO];
        });
    }
    GlassAZEntry *entry = [arr objectAtIndex:(NSUInteger)indexPath.row];
    [self playNativeOrigIndex:entry.origIndex];
}

@end

static void GMSetupPlaylistOverlayForVC(UIViewController *vc) {
    if (!vc || !vc.isViewLoaded || !vc.view) return;
    MPMediaPlaylist *pl = GMMatchingPlaylistForVC(vc);
    if (!pl) return;
    UITableView *ntv = GMFindFirstTableViewInView(vc.view);
    if (!ntv) return;

    GlassPlaylistAZOverlayView *ov = (GlassPlaylistAZOverlayView *)[vc.view viewWithTag:kGlassAZOverlayTag];
    if (!ov) {
        NSString *plName = [pl valueForProperty:MPMediaPlaylistPropertyName];
        ov = [[GlassPlaylistAZOverlayView alloc] initWithFrame:vc.view.bounds
                                                       ownerVC:vc
                                                   nativeTable:ntv
                                                  playlistName:(plName ? plName : @"")];
        [vc.view addSubview:ov];
    } else {
        ov.nativeTableView = ntv;
        if (!ntv.editing) ov.inNativeEditMode = NO;
        if (!CGRectEqualToRect(ov.frame, vc.view.bounds)) ov.frame = vc.view.bounds;
    }
    objc_setAssociatedObject(ntv, &kGMPlaylistOverlayKey, ov, OBJC_ASSOCIATION_ASSIGN);
    [ov reloadFromPlaylist:pl];
}

%hook UIViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (GMIsNowPlayingVC(self)) return;
    if ([self isKindOfClass:[UINavigationController class]] || [self isKindOfClass:[UITabBarController class]]) return;
    if (!self.isViewLoaded || !self.view) return;
    if (GMIsLightOrPatternColor(self.view.backgroundColor)) {
        self.view.backgroundColor = [UIColor blackColor];
    }
    for (UIView *sub in self.view.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName rangeOfString:@"NoContent"].location != NSNotFound ||
            [clsName rangeOfString:@"Empty"].location != NSNotFound ||
            [clsName rangeOfString:@"Placeholder"].location != NSNotFound) {
            GMStyleDarkFooterOrEmptyRecursive(sub, 0);
        }
    }
    __weak UIViewController *weakVC = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *svc = weakVC;
        if (svc) GMSetupPlaylistOverlayForVC(svc);
    });
}

%end

%ctor {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserverForName:UIApplicationDidFinishLaunchingNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
        GMInitThumbPipelineOnce();
        GMApplyDarkAppearanceOnce();
        GMPatchAllCellConfigurationSubclassesOnce();
    }];
    // Free cached thumbnails & backdrop snapshot immediately on low-memory warning or backgrounding
    [nc addObserverForName:UIApplicationDidReceiveMemoryWarningNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
        [gSongThumbCache removeAllObjects];
        if (!gNowPlayingVisible) {
            gLibraryBackdropImage = nil;
            gCachedNPItemPtr = NULL;
            gCachedNPArtwork = nil;
            gCachedNPBlur = nil;
        }
    }];
    [nc addObserverForName:UIApplicationDidEnterBackgroundNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
        [gSongThumbCache removeAllObjects];
        if (!gNowPlayingVisible) {
            gLibraryBackdropImage = nil;
        }
    }];
}
