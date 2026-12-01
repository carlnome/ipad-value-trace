#import <UIKit/UIKit.h>
#import "QYDiagnosticAdapter.h"

@interface QYVerificationApp : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) QYDiagnosticAdapter *adapter;
@end

@implementation QYVerificationApp
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    UIViewController *root = [UIViewController new];
    root.view.backgroundColor = UIColor.systemBackgroundColor;
    self.status = [UILabel new];
    self.status.accessibilityIdentifier = @"query-result";
    self.status.numberOfLines = 0;
    self.status.text = @"loading";
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.status]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 18;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSString *intent in @[@"source", @"calculation", @"branch"]) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        [button setTitle:intent forState:UIControlStateNormal];
        button.accessibilityIdentifier = intent;
        [button addTarget:self action:@selector(query:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:button];
    }
    [root.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:root.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:root.view.centerYAnchor]
    ]];
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = root;
    [self.window makeKeyAndVisible];

    NSDictionary *snapshot = @{@"diagnosticId":@"synthetic", @"evidenceVersion":@1,
        @"cardId":@"card-a", @"currentRender":@{@"id":@"render-a"}};
    BOOL wrongRender = [NSProcessInfo.processInfo.arguments containsObject:@"--wrong-render"];
    self.adapter = [[QYDiagnosticAdapter alloc] initWithTransport:^(NSString *method, NSString *route,
        NSDictionary *body, QYDiagnosticReply complete) {
        if ([method isEqualToString:@"POST"] && [route isEqualToString:@"/v1/diagnostics"] &&
            [body isEqualToDictionary:snapshot]) {
            complete(@{@"diagnosticId":@"synthetic", @"evidenceVersion":@1}, nil);
            return;
        }
        NSDictionary *answers = @{@"source":@{@"responseEventId":@"reqA"},
            @"calculation":@{@"formula":@"round(done / total * 100)"}, @"branch":@{@"branchId":@"retained-value"}};
        for (NSString *intent in answers) {
            NSString *expectedRoute = [@"/v1/diagnostics/synthetic/evidence/1/shortcut-" stringByAppendingString:intent];
            if ([method isEqualToString:@"GET"] && [route isEqualToString:expectedRoute] && !body) {
                complete(@{@"intent":intent, @"facts":answers[intent], @"status":@"observed", @"target":
                    @{@"diagnosticId":@"synthetic", @"evidenceVersion":@1, @"cardId":@"card-a",
                      @"renderId":wrongRender ? @"old-render" : @"render-a"}}, nil);
                return;
            }
        }
        complete(nil, [NSError errorWithDomain:@"VerificationFixture" code:1 userInfo:nil]);
    }];
    __weak typeof(self) weakSelf = self;
    [self.adapter selectSnapshot:snapshot completion:^(NSDictionary *reply, NSError *error) {
        weakSelf.status.text = error ? @"setup failed" : @"ready";
    }];
    return YES;
}
- (void)query:(UIButton *)sender {
    NSDictionary<NSString *, NSNumber *> *actions = @{@"source":@(QYDiagnosticShortcutSource),
        @"calculation":@(QYDiagnosticShortcutCalculation), @"branch":@(QYDiagnosticShortcutBranch)};
    NSNumber *action = actions[sender.accessibilityIdentifier ?: @""];
    if (!action) return;
    __weak typeof(self) weakSelf = self;
    [self.adapter shortcut:action.integerValue completion:^(NSDictionary *reply, NSError *error) {
        if (error) {
            weakSelf.status.text = [NSString stringWithFormat:@"%@:%ld", error.domain, (long)error.code];
        } else {
            NSString *intent = reply[@"intent"];
            NSString *key = @{@"source":@"responseEventId", @"calculation":@"formula", @"branch":@"branchId"}[intent];
            weakSelf.status.text = [NSString stringWithFormat:@"%@:%@", intent, reply[@"facts"][key]];
        }
    }];
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(QYVerificationApp.class));
    }
}
