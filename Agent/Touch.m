// A finger's tap on SwiftUI's own gesture recognizers. Without a display UIKit's gesture environment
// delivers no touch to them, and accessibility lists no SwiftUI button inside a ScrollView: this hands
// the touch to each SwiftUI recognizer of the hosting view, which hit-tests its own buttons.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface UITouch (Swiftshot)
- (void)setWindow:(UIWindow *)window;
- (void)setView:(UIView *)view;
- (void)setTapCount:(NSUInteger)count;
- (void)setPhase:(UITouchPhase)phase;
- (void)setTimestamp:(NSTimeInterval)timestamp;
- (void)_setLocationInWindow:(CGPoint)point resetPrevious:(BOOL)reset;
@end

@interface UIApplication (Swiftshot)
- (UIEvent *)_touchesEventForWindow:(UIWindow *)window;
@end

@interface UIView (Swiftshot)
- (NSArray *)_childGestureRecognizerContainers;
@end

@interface UIEvent (Swiftshot)
- (void)_clearTouches;
- (void)_addTouch:(UITouch *)touch forDelayedDelivery:(BOOL)delayed;
@end

// SwiftUI's recognizers hang in UIKit's gesture recognizer containers under the hosting view, not on views.
static void collect(id container, UIView *host, NSMutableArray<UIGestureRecognizer *> *out) {
    for (UIGestureRecognizer *g in [container gestureRecognizers])
        if (g.view == host && strstr(class_getName([g class]), "UIKitResponderGestureRecognizer")) [out addObject:g];
    for (id child in [container _childGestureRecognizerContainers]) collect(child, host, out);
}

// True when a SwiftUI recognizer took the tap at the point in the window.
bool swiftshot_swiftui_tap(UIWindow *window, CGPoint point) {
    if (![UIView instancesRespondToSelector:@selector(_childGestureRecognizerContainers)]
        || ![UIApplication.sharedApplication respondsToSelector:@selector(_touchesEventForWindow:)]
        || ![UITouch instancesRespondToSelector:@selector(_setLocationInWindow:resetPrevious:)]) return false;
    UIView *hit = [window hitTest:point withEvent:nil];
    UIView *host = hit;
    while (host && !strstr(class_getName([host class]), "_UIHostingView")) host = host.superview;
    if (!host) return false;
    NSMutableArray<UIGestureRecognizer *> *recognizers = [NSMutableArray array];
    collect(host, host, recognizers);
    UIEvent *event = [UIApplication.sharedApplication _touchesEventForWindow:window];
    if (![event respondsToSelector:@selector(_addTouch:forDelayedDelivery:)]) return false;
    UITouch *touch = [UITouch new];
    [touch setWindow:window];
    [touch setView:hit];
    [touch setTapCount:1];
    [touch _setLocationInWindow:point resetPrevious:YES];
    [touch setPhase:UITouchPhaseBegan];
    [touch setTimestamp:NSProcessInfo.processInfo.systemUptime];
    [event _clearTouches];
    [event _addTouch:touch forDelayedDelivery:NO];
    NSSet *touches = [NSSet setWithObject:touch];
    for (UIGestureRecognizer *g in recognizers) [g touchesBegan:touches withEvent:event];
    [touch setPhase:UITouchPhaseEnded];
    [touch setTimestamp:NSProcessInfo.processInfo.systemUptime];
    bool took = false;
    for (UIGestureRecognizer *g in recognizers) {
        [g touchesEnded:touches withEvent:event];
        took |= g.state == UIGestureRecognizerStateEnded;
    }
    [event _clearTouches];
    return took;
}
