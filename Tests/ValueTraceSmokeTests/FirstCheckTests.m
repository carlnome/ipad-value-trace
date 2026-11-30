@import XCTest;

@interface FirstCheckTests : XCTestCase
@end

@implementation FirstCheckTests
- (void)expect:(NSString *)value on:(XCUIElement *)element {
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"label == %@", value];
    XCTNSPredicateExpectation *test = [[XCTNSPredicateExpectation alloc] initWithPredicate:predicate object:element];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[test] timeout:18], XCTWaiterResultCompleted);
}
- (void)capture:(NSString *)name {
    XCTAttachment *snapshot = [XCTAttachment attachmentWithScreenshot:XCUIScreen.mainScreen.screenshot];
    snapshot.name = name;
    snapshot.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:snapshot];
}
- (void)testFirstCheckUsesObservedStageNotTheUnchangedValue {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    [app launch];
    XCTAssertTrue([app.buttons[@"network.open"] waitForExistenceWithTimeout:10]);
    [app.buttons[@"network.open"] tap];
    [app.buttons[@"state.open"] tap];
    XCTAssertTrue([app.buttons[@"state.seed"] waitForExistenceWithTimeout:10]);
    XCUIElement *summary = app.staticTexts[@"firstcheck.summary"];
    XCUIElement *next = app.buttons[@"firstcheck.next"];
    XCUIElement *evidence = app.staticTexts[@"firstcheck.evidence"];
    XCUIElement *left = app.buttons[@"left.value"];
#if VT_PUBLIC_BLOCK_DEMO
    [self expect:@"No request evidence" on:summary];
    XCTAssertFalse(next.isEnabled);
    [app.buttons[@"state.seed"] tap];
    [self expect:@"No issue observed" on:summary];
    XCTAssertEqualObjects(left.label, @"50%");

    [app.buttons[@"state.fail"] tap];
    [self expect:@"Start at HTTP" on:summary];
    XCTAssertEqualObjects(next.label, @"Inspect response");
    [next tap];
    [self expect:@"Observed response: HTTP 503" on:evidence];
    XCTAssertEqualObjects(left.label, @"50%");
    [self capture:@"firstcheck-http-503"];

    [app.buttons[@"state.missing"] tap];
    [self expect:@"Start at parsing" on:summary];
    XCTAssertEqualObjects(next.label, @"Inspect response field");
    [next tap];
    [self expect:@"HTTP 200; missing field: total" on:evidence];
    XCTAssertEqualObjects(left.label, @"50%");
    [self capture:@"firstcheck-missing-total"];

    [app.buttons[@"state.misbind"] tap];
    [self expect:@"Start at binding" on:summary];
    XCTAssertEqualObjects(next.label, @"Highlight target cards");
    [next tap];
    [self expect:@"Expected left; bound to right" on:evidence];
    XCTAssertEqualObjects(left.label, @"50%");
    XCTAssertEqualObjects(app.buttons[@"right.value"].label, @"75%");
    XCTAssertTrue(app.staticTexts[@"firstcheck.expected"].exists);
    XCTAssertTrue(app.staticTexts[@"firstcheck.actual"].exists);
    [self capture:@"firstcheck-wrong-card"];
#else
    XCTAssertFalse(summary.exists);
    XCTAssertFalse(next.exists);
    XCTAssertFalse(app.buttons[@"state.misbind"].exists);
    [app.buttons[@"state.seed"] tap];
    [self expect:@"Ready D" on:app.staticTexts[@"left.status"]];
    XCTAssertEqualObjects(left.label, @"50%");
    [self capture:@"firstcheck-release-no-diagnostics"];
#endif
}
@end
