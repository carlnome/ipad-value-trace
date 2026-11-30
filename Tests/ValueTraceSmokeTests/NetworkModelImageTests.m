@import XCTest;

@interface NetworkModelImageTests : XCTestCase
@end

@implementation NetworkModelImageTests
- (void)evidence:(NSString *)name {
    XCTAttachment *item = [XCTAttachment attachmentWithScreenshot:XCUIScreen.mainScreen.screenshot];
    item.name = name;
    item.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:item];
}

- (void)waitForLabel:(NSString *)label element:(XCUIElement *)element {
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"label == %@", label];
    XCTNSPredicateExpectation *expectation = [[XCTNSPredicateExpectation alloc] initWithPredicate:predicate object:element];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[expectation] timeout:15], XCTWaiterResultCompleted,
                   @"Expected %@, got %@", label, element.label);
}

- (void)testHTTPModelImageKeepsNewestProvenanceAndRejectsInvalidPayload {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    [app launch];
    XCUIElement *open = app.buttons[@"network.open"];
    XCTAssertTrue([open waitForExistenceWithTimeout:10]);
    [open tap];
    XCUIElement *summary = app.staticTexts[@"network.summary"];
    XCUIElement *overlay = app.buttons[@"network.overlay"];

    [app.buttons[@"network.start"] tap];
    [self waitForLabel:@"B applied" element:summary];
    XCTAssertEqualObjects(overlay.label, @"75%");
    XCTAssertTrue(app.images[@"network.image.dusk"].exists);
#if VT_PUBLIC_BLOCK_DEMO
    [overlay tap];
    XCTAssertTrue(app.staticTexts[@"B • HTTP 200 • points=45, total=60"].exists);
    XCTAssertTrue(app.staticTexts[@"round(45 / 60 × 100) = 75%"].exists);
    XCTAssertTrue(app.staticTexts[@"ScoreCardModel(B, dusk) → image overlay"].exists);
#else
    XCTAssertFalse(overlay.isEnabled);
#endif
    [self evidence:@"network-01-newer-model-on-image"];

    [app.buttons[@"network.release"] tap];
    [self waitForLabel:@"A ignored: stale" element:summary];
    XCTAssertEqualObjects(summary.label, @"A ignored: stale");
    XCTAssertEqualObjects(overlay.label, @"75%");
    XCTAssertTrue(app.images[@"network.image.dusk"].exists);
    XCTAssertFalse(app.images[@"network.image.dawn"].exists);
#if VT_PUBLIC_BLOCK_DEMO
    XCTAssertTrue(app.staticTexts[@"A decoded (3/4 → 75%) but was not applied"].exists);
    XCTAssertTrue(app.staticTexts[@"B • HTTP 200 • points=45, total=60"].exists);
#endif
    [self evidence:@"network-02-stale-same-value"];

    [app.buttons[@"network.invalid"] tap];
    [self waitForLabel:@"C rejected: invalid total" element:summary];
    XCTAssertTrue(app.images[@"network.image.dusk"].exists);
    XCTAssertEqualObjects(overlay.label, @"75%");
#if VT_PUBLIC_BLOCK_DEMO
    XCTAssertTrue(app.staticTexts[@"B • HTTP 200 • points=45, total=60"].exists);
#else
    XCTAssertFalse(app.staticTexts[@"B • HTTP 200 • points=45, total=60"].exists);
#endif
    [self evidence:@"network-03-invalid-response"];
}
@end
