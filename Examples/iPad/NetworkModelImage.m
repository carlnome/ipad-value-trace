#import "NetworkModelImage.h"
#import "NetworkStateLab.h"
#import <math.h>
#import <CoreFoundation/CoreFoundation.h>

@implementation VTScoreCardModel
@end

static BOOL VTValidNumber(id value) {
    return [value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
        isfinite([value doubleValue]);
}

VTScoreCardModel *VTParseScore(NSData *data, NSInteger status, NSString *requestID,
                                    NSString **problem) {
    return VTParseScoreObserved(data, status, requestID, problem, NULL);
}

VTScoreCardModel *VTParseScoreObserved(NSData *data, NSInteger status, NSString *requestID,
                                      NSString **problem, BOOL *missingTotal) {
    if (missingTotal) *missingTotal = NO;
    if (status != 200 || !data) { *problem = @"HTTP error"; return nil; }
    id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![parsed isKindOfClass:NSDictionary.class]) { *problem = @"invalid JSON"; return nil; }
    NSDictionary *json = parsed;
    id total = json[@"total"], points = json[@"points"], image = json[@"image"];
    if (missingTotal) *missingTotal = total == nil;
    if (!VTValidNumber(total) || [total doubleValue] <= 0) { *problem = @"invalid total"; return nil; }
    if (!VTValidNumber(points) || [points doubleValue] < 0 || [points doubleValue] > [total doubleValue]) {
        *problem = @"invalid points"; return nil;
    }
    if (![image isEqual:@"dusk"] && ![image isEqual:@"dawn"]) { *problem = @"invalid image"; return nil; }
    VTScoreCardModel *model = [VTScoreCardModel new];
    model.points = [points doubleValue];
    model.total = [total doubleValue];
    model.requestID = requestID;
    model.imageKey = image;
    model.httpStatus = status;
    model.displayValue = [NSString stringWithFormat:@"%ld%%", lround(model.points / model.total * 100.0)];
    return model;
}

UIImage *VTScoreImage(NSString *key) {
    BOOL dusk = [key isEqualToString:@"dusk"];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(640, 260)]
        imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[UIColor colorWithRed:dusk ? 0.15 : 0.38 green:dusk ? 0.19 : 0.64 blue:dusk ? 0.38 : 0.76 alpha:1] setFill];
        [context fillRect:CGRectMake(0, 0, 640, 260)];
        [[UIColor colorWithRed:1 green:0.76 blue:0.42 alpha:1] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(dusk ? 475 : 100, 33, 100, 100)] fill];
        [[UIColor colorWithRed:0.08 green:0.18 blue:0.29 alpha:1] setFill];
        UIBezierPath *hills = [UIBezierPath bezierPath];
        [hills moveToPoint:CGPointMake(0, 222)];
        [hills addLineToPoint:CGPointMake(195, 111)];
        [hills addLineToPoint:CGPointMake(340, 207)];
        [hills addLineToPoint:CGPointMake(499, 142)];
        [hills addLineToPoint:CGPointMake(640, 211)];
        [hills addLineToPoint:CGPointMake(640, 260)];
        [hills addLineToPoint:CGPointMake(0, 260)];
        [hills closePath];
        [hills fill];
    }];
}

@implementation VTNetworkModelImageController {
    UIImageView *_image;
    UIButton *_overlay;
    UILabel *_summary;
    UIButton *_start;
    UIButton *_release;
    UIButton *_invalid;
    NSURLSession *_session;
    NSString *_run;
    NSUInteger _latestRequest;
    VTScoreCardModel *_displayed;
#if VT_PUBLIC_BLOCK_DEMO
    UIStackView *_details;
    UILabel *_source;
    UILabel *_rule;
    UILabel *_mapping;
    UILabel *_endpoint;
    UILabel *_discarded;
#endif
}

- (UIButton *)button:(NSString *)title identifier:(NSString *)identifier action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.accessibilityIdentifier = identifier;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    if (action) [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (UILabel *)line {
    UILabel *label = [UILabel new];
    label.numberOfLines = 0;
    return label;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Network → model → image";
    UIBarButtonItem *state = [[UIBarButtonItem alloc] initWithTitle:@"State cases"
        style:UIBarButtonItemStylePlain target:self action:@selector(openStateLab)];
    state.accessibilityIdentifier = @"state.open";
    self.navigationItem.rightBarButtonItem = state;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeExperiment)];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _session = [NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration];
    _summary = [self line];
    _summary.text = @"Start two fixture requests";
    _summary.accessibilityIdentifier = @"network.summary";
    _start = [self button:@"Start A then B" identifier:@"network.start" action:@selector(start)];
    _release = [self button:@"Release delayed A" identifier:@"network.release" action:@selector(releaseOlder)];
    _invalid = [self button:@"Request invalid payload" identifier:@"network.invalid" action:@selector(requestInvalid)];
    _release.enabled = NO;
    _invalid.enabled = NO;

    UIView *hero = [UIView new];
    hero.backgroundColor = UIColor.secondarySystemBackgroundColor;
    _image = [UIImageView new];
    _image.translatesAutoresizingMaskIntoConstraints = NO;
    _image.contentMode = UIViewContentModeScaleAspectFill;
    _image.clipsToBounds = YES;
    _image.isAccessibilityElement = YES;
    [hero addSubview:_image];

    _overlay = [self button:@"—" identifier:@"network.overlay" action:NULL];
    _overlay.translatesAutoresizingMaskIntoConstraints = NO;
    _overlay.titleLabel.font = [UIFont boldSystemFontOfSize:30];
    _overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.78];
    [_overlay setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [_overlay setTitleColor:UIColor.whiteColor forState:UIControlStateDisabled];
    _overlay.layer.cornerRadius = 14;
    _overlay.enabled = NO;
#if VT_PUBLIC_BLOCK_DEMO
    [_overlay addTarget:self action:@selector(showWhy) forControlEvents:UIControlEventTouchUpInside];
#endif
    [hero addSubview:_overlay];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_start, _release, _invalid, _summary, hero]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-24],
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:16],
        [hero.heightAnchor constraintEqualToConstant:220],
        [_image.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor],
        [_image.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [_image.topAnchor constraintEqualToAnchor:hero.topAnchor],
        [_image.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor],
        [_overlay.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-16],
        [_overlay.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor constant:-16],
        [_overlay.widthAnchor constraintEqualToConstant:100],
    ]];
#if VT_PUBLIC_BLOCK_DEMO
    _source = [self line]; _rule = [self line]; _mapping = [self line]; _discarded = [self line];
    _endpoint = [self line];
    _details = [[UIStackView alloc] initWithArrangedSubviews:@[_source, _rule, _mapping, _endpoint, _discarded]];
    _details.axis = UILayoutConstraintAxisVertical;
    _details.spacing = 6;
    _details.hidden = YES;
    [stack addArrangedSubview:_details];
#endif
}
- (void)openStateLab {
    [self.navigationController pushViewController:[VTNetworkStateLabController new] animated:NO];
}

- (void)closeExperiment { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)dealloc { [_session invalidateAndCancel]; }

- (void)start {
    _run = NSUUID.UUID.UUIDString;
    _start.enabled = NO;
    _summary.text = @"Waiting for A and B";
    [self request:@"A"];
    [self request:@"B"];
}

- (NSURL *)url:(NSString *)path {
    return [NSURL URLWithString:[@"http://127.0.0.1:18764" stringByAppendingString:path]];
}

- (void)releaseOlder {
    _release.enabled = NO;
    NSURL *url = [self url:[@"/release/" stringByAppendingString:_run]];
    __weak typeof(self) weakSelf = self;
    [[_session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error || [(NSHTTPURLResponse *)response statusCode] != 200) {
            dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf releaseFailed]; });
        }
    }] resume];
}

- (void)releaseFailed {
    _summary.text = @"Could not release A";
    _release.enabled = YES;
}

- (void)requestInvalid {
    _invalid.enabled = NO;
    [self request:@"C"];
}

- (void)request:(NSString *)key {
    // Capture immutable identity at dispatch; never infer it from matching percentages.
    NSUInteger generation = ++_latestRequest;
    NSURL *url = [self url:[NSString stringWithFormat:@"/score/%@/%@", _run, key]];
    __weak typeof(self) weakSelf = self;
    [[_session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSString *problem = nil;
        VTScoreCardModel *model = nil;
        if (error) problem = @"transport error";
        else model = VTParseScore(data, [(NSHTTPURLResponse *)response statusCode], key, &problem);
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf finish:model key:key generation:generation problem:problem];
        });
    }] resume];
}

- (void)finish:(VTScoreCardModel *)model key:(NSString *)key generation:(NSUInteger)generation problem:(NSString *)problem {
    if (generation != _latestRequest) {
        _summary.text = [NSString stringWithFormat:@"%@ ignored: stale", key];
        _invalid.enabled = YES;
#if VT_PUBLIC_BLOCK_DEMO
        if (model) _discarded.text = [NSString stringWithFormat:@"%@ decoded (%g/%g → %@) but was not applied",
                                       key, model.points, model.total, model.displayValue];
#endif
        return;
    }
    if (!model) {
        _summary.text = [NSString stringWithFormat:@"%@ rejected: %@", key, problem];
        return;
    }
    _displayed = model;
    _image.image = VTScoreImage(model.imageKey);
    _image.accessibilityIdentifier = [@"network.image." stringByAppendingString:model.imageKey];
    _image.accessibilityLabel = [model.imageKey capitalizedString];
    [_overlay setTitle:model.displayValue forState:UIControlStateNormal];
#if VT_PUBLIC_BLOCK_DEMO
    _overlay.enabled = YES;
    [self updateWhy];
#endif
    _summary.text = [key stringByAppendingString:@" applied"];
    _release.enabled = [key isEqualToString:@"B"];
}

#if VT_PUBLIC_BLOCK_DEMO
- (void)showWhy { _details.hidden = !_details.hidden; }

- (void)updateWhy {
    VTScoreCardModel *model = _displayed;
    _source.text = [NSString stringWithFormat:@"%@ • HTTP %ld • points=%g, total=%g",
                    model.requestID, (long)model.httpStatus, model.points, model.total];
    _rule.text = [NSString stringWithFormat:@"round(%g / %g × 100) = %@",
                  model.points, model.total, model.displayValue];
    _mapping.text = [NSString stringWithFormat:@"ScoreCardModel(%@, %@) → image overlay", model.requestID, model.imageKey];
    _endpoint.text = [NSString stringWithFormat:@"GET /score/%@/%@", _run, model.requestID];
}
#endif
@end
