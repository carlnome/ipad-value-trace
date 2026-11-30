#import "NetworkStateLab.h"

// A binding owns the evidence of the render that actually occurred, not the latest attempt.
@interface VTStateBinding : NSObject
@property (nonatomic, strong, readonly) VTScoreCardModel *model;
@property (nonatomic, copy, readonly) NSString *attemptID;
@property (nonatomic, copy, readonly) NSURLRequest *request;
@property (nonatomic, copy, readonly) NSURL *responseURL;
- (instancetype)initWithModel:(VTScoreCardModel *)model attempt:(NSString *)attempt
                      request:(NSURLRequest *)request responseURL:(NSURL *)responseURL;
@end

@implementation VTStateBinding
- (instancetype)initWithModel:(VTScoreCardModel *)model attempt:(NSString *)attempt
                      request:(NSURLRequest *)request responseURL:(NSURL *)responseURL {
    if ((self = [super init])) {
        _model = model;
        _attemptID = [attempt copy];
        _request = [request copy];
        _responseURL = [responseURL copy];
    }
    return self;
}
@end

@interface VTStateCard : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic) NSUInteger generation;
@property (nonatomic, strong) VTStateBinding *binding;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UIImageView *image;
@property (nonatomic, strong) UIButton *value;
#if VT_PUBLIC_BLOCK_DEMO
@property (nonatomic, strong) UILabel *proof;
@property (nonatomic, strong) UILabel *endpoint;
@property (nonatomic, strong) UILabel *attempt;
#endif
@end
@implementation VTStateCard
@end

@implementation VTNetworkStateLabController {
    NSURLSession *_session;
    VTStateCard *_left;
    VTStateCard *_right;
    NSString *_heldRun;
    NSString *_heldCard;
    UILabel *_last;
    NSMutableDictionary<NSString *, UIButton *> *_controls;
}

- (UILabel *)line:(NSString *)text identifier:(NSString *)identifier {
    UILabel *label = [UILabel new];
    label.text = text;
    label.accessibilityIdentifier = identifier;
    label.numberOfLines = 0;
    return label;
}
- (UIButton *)control:(NSString *)title key:(NSString *)key {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.accessibilityIdentifier = [@"state." stringByAppendingString:key];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [button addTarget:self action:@selector(command:) forControlEvents:UIControlEventTouchUpInside];
    _controls[key] = button;
    return button;
}
- (UIStackView *)row:(NSArray<UIView *> *)items {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:items];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 8;
    return row;
}
- (UIView *)cardView:(VTStateCard *)card key:(NSString *)key {
    card.key = key;
    UILabel *title = [self line:key.capitalizedString identifier:nil];
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    card.status = [self line:@"Idle" identifier:[key stringByAppendingString:@".status"]];
    UIView *plate = [UIView new];
    plate.backgroundColor = UIColor.secondarySystemBackgroundColor;
    card.image = [UIImageView new];
    card.image.clipsToBounds = YES;
    card.image.contentMode = UIViewContentModeScaleAspectFill;
    card.image.isAccessibilityElement = YES;
    card.image.translatesAutoresizingMaskIntoConstraints = NO;
    [plate addSubview:card.image];

    card.value = [UIButton buttonWithType:UIButtonTypeSystem];
    card.value.translatesAutoresizingMaskIntoConstraints = NO;
    card.value.accessibilityIdentifier = [key stringByAppendingString:@".value"];
    [card.value setTitle:@"—" forState:UIControlStateNormal];
    [card.value setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [card.value setTitleColor:UIColor.whiteColor forState:UIControlStateDisabled];
    card.value.titleLabel.font = [UIFont boldSystemFontOfSize:25];
    card.value.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75];
    card.value.enabled = NO;
    [plate addSubview:card.value];

    [NSLayoutConstraint activateConstraints:@[
        [plate.heightAnchor constraintEqualToConstant:150],
        [card.image.leadingAnchor constraintEqualToAnchor:plate.leadingAnchor],
        [card.image.trailingAnchor constraintEqualToAnchor:plate.trailingAnchor],
        [card.image.topAnchor constraintEqualToAnchor:plate.topAnchor],
        [card.image.bottomAnchor constraintEqualToAnchor:plate.bottomAnchor],
        [card.value.trailingAnchor constraintEqualToAnchor:plate.trailingAnchor constant:-8],
        [card.value.bottomAnchor constraintEqualToAnchor:plate.bottomAnchor constant:-8],
        [card.value.widthAnchor constraintEqualToConstant:74],
        [card.value.heightAnchor constraintEqualToConstant:44],
    ]];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[title, card.status, plate]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 6;
#if VT_PUBLIC_BLOCK_DEMO
    card.proof = [self line:@"No rendered value" identifier:[key stringByAppendingString:@".proof"]];
    card.endpoint = [self line:@"" identifier:[key stringByAppendingString:@".endpoint"]];
    card.attempt = [self line:@"" identifier:[key stringByAppendingString:@".attempt"]];
    card.endpoint.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    card.attempt.font = card.endpoint.font;
    [stack addArrangedSubview:card.proof];
    [stack addArrangedSubview:card.endpoint];
    [stack addArrangedSubview:card.attempt];
#endif
    return stack;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Parallel & refresh";
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.timeoutIntervalForRequest = 65;
    _session = [NSURLSession sessionWithConfiguration:config];
    _controls = [NSMutableDictionary new];
    _left = [VTStateCard new];
    _right = [VTStateCard new];
    _last = [self line:@"No completed attempt" identifier:@"state.last"];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self row:@[[self control:@"Load in parallel" key:@"parallel"], [self control:@"Release A" key:@"release"]]],
        [self row:@[[self control:@"Load baseline" key:@"seed"], [self control:@"Begin slow refresh" key:@"slow"]]],
        [self row:@[[self control:@"Newer refresh" key:@"win"], [self control:@"Fail refresh (503)" key:@"fail"]]],
        [self row:@[[self control:@"Rounding 74.5%" key:@"round"], [self control:@"Missing total" key:@"missing"],
                    [self control:@"Boolean points" key:@"type"]]],
        _last,
        [self row:@[[self cardView:_left key:@"left"], [self cardView:_right key:@"right"]]],
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
    ]];
    [self updateControls];
}
- (void)dealloc { [_session invalidateAndCancel]; }
- (void)updateControls {
    _controls[@"parallel"].enabled = _heldRun == nil;
    _controls[@"slow"].enabled = _heldRun == nil;
    _controls[@"release"].enabled = _heldRun != nil;
    _controls[@"win"].enabled = [_heldCard isEqualToString:@"left"];
}
- (NSURL *)url:(NSString *)path {
    return [NSURL URLWithString:[@"http://127.0.0.1:18764" stringByAppendingString:path]];
}
- (void)command:(UIButton *)sender {
    NSString *key = [sender.accessibilityIdentifier componentsSeparatedByString:@"."].lastObject;
    if ([key isEqualToString:@"parallel"] || [key isEqualToString:@"slow"]) {
        BOOL parallel = [key isEqualToString:@"parallel"];
        _heldRun = NSUUID.UUID.UUIDString;
        _heldCard = _left.key;
        [self updateControls];
        [self fetch:@"A" card:_left run:_heldRun];
        if (parallel) {
            _controls[@"win"].enabled = NO;
            [self fetch:@"B" card:_right run:_heldRun];
        }
        return;
    }
    if ([key isEqualToString:@"release"]) {
        _controls[@"release"].enabled = NO;
        NSURL *url = [self url:[@"/release/" stringByAppendingString:_heldRun]];
        __weak typeof(self) weakSelf = self;
        [[_session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            if (error || [(NSHTTPURLResponse *)response statusCode] != 200) {
                dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf releaseFailed]; });
            }
        }] resume];
        return;
    }
    NSDictionary *fixtures = @{@"seed": @"D", @"win": @"B", @"fail": @"F",
                               @"round": @"E", @"missing": @"G", @"type": @"H"};
    NSString *fixture = fixtures[key];
    if (!fixture) return;
    NSString *run = [key isEqualToString:@"win"] ? _heldRun : NSUUID.UUID.UUIDString;
    if ([key isEqualToString:@"win"]) _controls[@"win"].enabled = NO;
    [self fetch:fixture card:_left run:run];
}
- (void)releaseFailed {
    _last.text = @"Could not release A";
    [self updateControls];
}
- (void)fetch:(NSString *)key card:(VTStateCard *)card run:(NSString *)run {
    NSUInteger generation = ++card.generation;
    NSString *attempt = [NSString stringWithFormat:@"%@/%@/%lu", run, card.key, (unsigned long)generation];
    card.status.text = [NSString stringWithFormat:@"%@ %@", card.binding ? @"Refreshing" : @"Loading", key];
#if VT_PUBLIC_BLOCK_DEMO
    card.attempt.text = [NSString stringWithFormat:@"Active attempt: %@", attempt];
#endif
    NSURLRequest *request = [NSURLRequest requestWithURL:[self url:[NSString stringWithFormat:@"/score/%@/%@", run, key]]];
    __weak typeof(self) weakSelf = self;
    [[_session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSString *problem = nil;
        VTScoreCardModel *model = nil;
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (error) problem = @"transport";
        else if (status != 200) problem = [NSString stringWithFormat:@"HTTP %ld", (long)status];
        else model = VTParseScore(data, status, key, &problem);
        VTStateBinding *candidate = model ? [[VTStateBinding alloc] initWithModel:model attempt:attempt
                                                                          request:request responseURL:response.URL] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf finish:candidate key:key card:card run:run generation:generation problem:problem];
        });
    }] resume];
}
- (void)finish:(VTStateBinding *)candidate key:(NSString *)key card:(VTStateCard *)card run:(NSString *)run
    generation:(NSUInteger)generation problem:(NSString *)problem {
    if ([key isEqualToString:@"A"] && [run isEqualToString:_heldRun]) {
        _heldRun = nil; _heldCard = nil;
        [self updateControls];
    }
    if (generation != card.generation) {
        _last.text = [@"Ignored " stringByAppendingString:key];
        return;
    }
#if VT_PUBLIC_BLOCK_DEMO
    card.attempt.text = @"No active attempt";
#endif
    if (!candidate) {
        card.status.text = [NSString stringWithFormat:@"Failed %@: %@", key, problem];
        _last.text = card.status.text;
        return;
    }
    card.binding = candidate;
    VTScoreCardModel *model = candidate.model;
    card.image.image = VTScoreImage(model.imageKey);
    card.image.accessibilityIdentifier = [NSString stringWithFormat:@"%@.image.%@", card.key, model.imageKey];
    card.image.accessibilityLabel = model.imageKey;
    [card.value setTitle:model.displayValue forState:UIControlStateNormal];
#if VT_PUBLIC_BLOCK_DEMO
    card.proof.text = [NSString stringWithFormat:@"%@: %g/%g → %@", model.requestID, model.points, model.total, model.displayValue];
    NSString *endpoint = candidate.responseURL.path ?: @"(response path unavailable)";
    card.endpoint.text = [NSString stringWithFormat:@"%@ %@ → %@", candidate.request.HTTPMethod,
                          candidate.request.URL.path, endpoint];
#endif
    card.status.text = [@"Ready " stringByAppendingString:key];
    _last.text = card.status.text;
}
@end
