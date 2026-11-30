@import XCTest;
@interface NetworkStateTests : XCTestCase
@end

@implementation NetworkStateTests
- (XCUIApplication *)openLab {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    [app launch];
    XCTAssertTrue([app.buttons[@"network.open"] waitForExistenceWithTimeout:10]);
    [app.buttons[@"network.open"] tap];
    [app.buttons[@"state.open"] tap];
    XCTAssertTrue([app.buttons[@"state.parallel"] waitForExistenceWithTimeout:10]);
    return app;
}
- (void)expect:(NSString *)expected element:(XCUIElement *)element {
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"label == %@", expected];
    XCTNSPredicateExpectation *test = [[XCTNSPredicateExpectation alloc] initWithPredicate:predicate object:element];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[test] timeout:18], XCTWaiterResultCompleted,
                   @"Expected %@, got %@", expected, element.label);
}
- (void)keep:(NSString *)name {
    XCTAttachment *attachment = [XCTAttachment attachmentWithScreenshot:XCUIScreen.mainScreen.screenshot];
    attachment.name = name;
    attachment.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:attachment];
}
- (void)shown:(NSString *)value card:(NSString *)card image:(NSString *)image app:(XCUIApplication *)app {
    XCTAssertEqualObjects(app.buttons[[card stringByAppendingString:@".value"]].label, value);
    NSString *identifier = [NSString stringWithFormat:@"%@.image.%@", card, image];
    XCTAssertTrue(app.images[identifier].exists);
}
- (void)proof:(NSString *)proof card:(NSString *)card app:(XCUIApplication *)app {
#if VT_PUBLIC_BLOCK_DEMO
    XCUIElement *source = app.staticTexts[[card stringByAppendingString:@".proof"]];
    XCTAssertEqualObjects(source.label, proof);
#else
    XCTAssertFalse(app.staticTexts[[card stringByAppendingString:@".proof"]].exists);
#endif
}
- (void)endpoint:(NSString *)key card:(NSString *)card app:(XCUIApplication *)app {
#if VT_PUBLIC_BLOCK_DEMO
    NSString *identifier = [card stringByAppendingString:@".endpoint"];
    NSString *label = app.staticTexts[identifier].label;
    NSArray<NSString *> *parts = [label componentsSeparatedByString:@" → "];
    XCTAssertEqual(parts.count, 2);
    NSString *request = parts.firstObject;
    XCTAssertTrue([request hasPrefix:@"GET /score/"]);
    XCTAssertTrue([request hasSuffix:[@"/" stringByAppendingString:key]]);
    XCTAssertEqualObjects([request substringFromIndex:4], parts.lastObject);
#endif
}
- (void)testParallelCardsKeepSeparateLinksEvenWhenBothShow75 {
    XCUIApplication *app = [self openLab];
    [app.buttons[@"state.parallel"] tap];
    [self expect:@"Ready B" element:app.staticTexts[@"right.status"]];
    [self expect:@"Loading A" element:app.staticTexts[@"left.status"]];
    XCTAssertEqualObjects(app.buttons[@"left.value"].label, @"—");
    [self proof:@"No rendered value" card:@"left" app:app];
    [self shown:@"75%" card:@"right" image:@"dusk" app:app];
    [self proof:@"B: 45/60 → 75%" card:@"right" app:app];
    [self keep:@"state-01-parallel-pending"];
    [app.buttons[@"state.release"] tap];
    [self expect:@"Ready A" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dawn" app:app];
    [self shown:@"75%" card:@"right" image:@"dusk" app:app];
    [self proof:@"A: 3/4 → 75%" card:@"left" app:app];
    [self proof:@"B: 45/60 → 75%" card:@"right" app:app];
    [self endpoint:@"A" card:@"left" app:app];
    [self endpoint:@"B" card:@"right" app:app];
    [self keep:@"state-02-parallel-both-bound"];
}
- (void)testDoubleRefreshReplacesOnlyTheWinningSnapshot {
    XCUIApplication *app = [self openLab];
    [app.buttons[@"state.seed"] tap];
    [self expect:@"Ready D" element:app.staticTexts[@"left.status"]];
    [app.buttons[@"state.slow"] tap];
    [self expect:@"Refreshing A" element:app.staticTexts[@"left.status"]];
    [self shown:@"50%" card:@"left" image:@"dawn" app:app];
    [self proof:@"D: 1/2 → 50%" card:@"left" app:app];
    [self endpoint:@"D" card:@"left" app:app];
    [self keep:@"state-03-refresh-retains-source"];
    [app.buttons[@"state.win"] tap];
    [self expect:@"Ready B" element:app.staticTexts[@"left.status"]];
    [app.buttons[@"state.release"] tap];
    [self expect:@"Ignored A" element:app.staticTexts[@"state.last"]];
    [self expect:@"Ready B" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dusk" app:app];
    [self proof:@"B: 45/60 → 75%" card:@"left" app:app];
    [self keep:@"state-04-newer-response-wins"];
}
- (void)testFailedRefreshKeepsPriorSnapshotWhenAnOlderSuccessArrives {
    XCUIApplication *app = [self openLab];
    [app.buttons[@"state.seed"] tap];
    [self expect:@"Ready D" element:app.staticTexts[@"left.status"]];
    [app.buttons[@"state.slow"] tap];
    [app.buttons[@"state.fail"] tap];
    [self expect:@"Failed F: HTTP 503" element:app.staticTexts[@"left.status"]];
    [self shown:@"50%" card:@"left" image:@"dawn" app:app];
    [self proof:@"D: 1/2 → 50%" card:@"left" app:app];
    [app.buttons[@"state.release"] tap];
    [self expect:@"Ignored A" element:app.staticTexts[@"state.last"]];
    [self expect:@"Failed F: HTTP 503" element:app.staticTexts[@"left.status"]];
    [self shown:@"50%" card:@"left" image:@"dawn" app:app];
    [self proof:@"D: 1/2 → 50%" card:@"left" app:app];
    [self endpoint:@"D" card:@"left" app:app];
    [self keep:@"state-05-error-retains-source"];
    [app.buttons[@"state.round"] tap];
    [self expect:@"Ready E" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dusk" app:app];
    [self proof:@"E: 149/200 → 75%" card:@"left" app:app];
}
- (void)testInvalidFieldsCannotReplaceBoundModelAndHalfRoundsUp {
    XCUIApplication *app = [self openLab];
    [app.buttons[@"state.round"] tap];
    [self expect:@"Ready E" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dusk" app:app];
    [app.buttons[@"state.missing"] tap];
    [self expect:@"Failed G: invalid total" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dusk" app:app];
    [self proof:@"E: 149/200 → 75%" card:@"left" app:app];
    [app.buttons[@"state.type"] tap];
    [self expect:@"Failed H: invalid points" element:app.staticTexts[@"left.status"]];
    [self shown:@"75%" card:@"left" image:@"dusk" app:app];
    [self proof:@"E: 149/200 → 75%" card:@"left" app:app];
    [self keep:@"state-06-invalid-fields"];
}
@end
