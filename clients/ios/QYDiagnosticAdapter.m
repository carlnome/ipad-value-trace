#import "QYDiagnosticAdapter.h"

static NSError *QYError(NSInteger code, NSString *reason) {
    return [NSError errorWithDomain:@"QYDiagnosticAdapter" code:code userInfo:@{NSLocalizedDescriptionKey:reason}];
}
static BOOL QYString(id value) {
    return [value isKindOfClass:[NSString class]] && [(NSString *)value length] > 0;
}
static BOOL QYVersion(id value) {
    if (![value isKindOfClass:[NSNumber class]]) return NO;
    double version = [(NSNumber *)value doubleValue];
    return version >= 1 && version <= 9999999999.0 &&
        version == (double)[(NSNumber *)value unsignedLongLongValue];
}

@interface QYDiagnosticAdapter ()
@property(nonatomic,copy) QYDiagnosticTransport transport;
@property(nonatomic,copy,nullable) NSDictionary *target;
@property(nonatomic,strong) NSObject *selectionToken;
@property(nonatomic,strong,nullable) NSObject *shortcutToken;
@property(nonatomic) BOOL published;
@end

@implementation QYDiagnosticAdapter
- (instancetype)initWithTransport:(QYDiagnosticTransport)transport {
    self=[super init];
    if (self) {
        _transport=[transport copy];
        _selectionToken=[NSObject new];
    }
    return self;
}
+ (NSDictionary *)readBuildIdentityFromBundle:(NSBundle *)bundle {
    NSURL *url=[bundle URLForResource:@"BuildIdentity" withExtension:@"plist"];
    NSDictionary *identity=url ? [NSDictionary dictionaryWithContentsOfURL:url] : nil;
    id build=identity[@"buildID"], origin=identity[@"origin"], bundleID=identity[@"bundleID"];
    if (![identity[@"schema"] isEqual:@1] || !QYString(build) ||
        ![[NSUUID alloc] initWithUUIDString:build] || !QYString(bundleID) ||
        ![bundleID isEqual:bundle.bundleIdentifier] ||
        !([origin isEqual:@"ci"] || [origin isEqual:@"local"])) return nil;
    return @{@"schema":@1,@"buildID":build,@"origin":origin,@"bundleID":bundleID};
}
- (void)clearSelection {
    NSAssert(NSThread.isMainThread, @"Use on main thread");
    self.selectionToken=[NSObject new];
    self.shortcutToken=nil;
    self.target=nil;
    self.published=NO;
}
- (void)selectSnapshot:(NSDictionary *)snapshot completion:(QYDiagnosticReply)completion {
    [self clearSelection];
    id diagnostic=snapshot[@"diagnosticId"], version=snapshot[@"evidenceVersion"], card=snapshot[@"cardId"];
    id render=snapshot[@"currentRender"];
    id renderID=[render isKindOfClass:[NSDictionary class]] ? render[@"id"] : NSNull.null;
    if (!QYString(diagnostic) || !QYVersion(version) || !QYString(card) ||
        (!QYString(renderID) && renderID!=NSNull.null)) {
        completion(nil,QYError(1,@"缺少当前控件的诊断证据身份。"));
        return;
    }
    self.target=@{@"diagnosticId":[diagnostic copy],@"evidenceVersion":version,
                  @"cardId":[card copy],@"renderId":[renderID copy]};
    [self send:@"POST" route:@"/v1/diagnostics" body:snapshot intent:nil publish:YES completion:completion];
}
- (void)shortcut:(QYDiagnosticShortcut)intent completion:(QYDiagnosticReply)completion {
    NSAssert(NSThread.isMainThread, @"Use on main thread");
    NSString *value=nil;
    switch(intent) {
        case QYDiagnosticShortcutWhy: value=@"why"; break;
        case QYDiagnosticShortcutMissing: value=@"missing"; break;
        case QYDiagnosticShortcutCode: value=@"code"; break;
        case QYDiagnosticShortcutSource: value=@"source"; break;
        case QYDiagnosticShortcutCalculation: value=@"calculation"; break;
        case QYDiagnosticShortcutBranch: value=@"branch"; break;
    }
    if (!value) { completion(nil,QYError(2,@"不支持的诊断入口。")); return; }
    [self run:@"GET" suffix:[@"shortcut-" stringByAppendingString:value] intent:value completion:completion];
}
- (void)startAnalysis:(QYDiagnosticReply)completion {
    [self run:@"POST" suffix:@"analysis" intent:nil completion:completion];
}
- (void)analysisStatus:(QYDiagnosticReply)completion {
    [self run:@"GET" suffix:@"analysis" intent:nil completion:completion];
}
- (void)run:(NSString *)method suffix:(NSString *)suffix intent:(NSString * _Nullable)intent completion:(QYDiagnosticReply)completion {
    NSAssert(NSThread.isMainThread, @"Use on main thread");
    if (!self.published) { completion(nil,QYError(3,@"当前证据尚未提交。")); return; }
    NSCharacterSet *allowed=[NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"];
    NSString *encoded=[self.target[@"diagnosticId"] stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    if (!encoded) { completion(nil,QYError(1,@"无效诊断标识。")); return; }
    NSString *route=[NSString stringWithFormat:@"/v1/diagnostics/%@/evidence/%@/%@",
                     encoded,self.target[@"evidenceVersion"],suffix];
    [self send:method route:route body:nil intent:intent publish:NO completion:completion];
}
- (void)send:(NSString *)method route:(NSString *)route body:(NSDictionary * _Nullable)body
      intent:(NSString * _Nullable)intent publish:(BOOL)publish completion:(QYDiagnosticReply)completion {
    NSObject *selection=self.selectionToken;
    NSObject *shortcut=intent ? [NSObject new] : nil;
    if (shortcut) self.shortcutToken=shortcut;
    NSDictionary *expected=self.target;
    __weak typeof(self) weakSelf=self;
    __block BOOL delivered=NO;
    self.transport(method,route,body,^(NSDictionary *reply,NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            QYDiagnosticAdapter *adapter=weakSelf;
            if (!adapter || selection!=adapter.selectionToken ||
                (shortcut && shortcut!=adapter.shortcutToken) || delivered) return;
            delivered=YES;
            if (error) { completion(nil,error); return; }
            if (![reply isKindOfClass:[NSDictionary class]]) {
                completion(nil,QYError(4,@"诊断响应格式无效。")); return;
            }
            id incoming=intent ? reply[@"target"] : reply;
            if (![incoming isKindOfClass:[NSDictionary class]] ||
                ![expected[@"diagnosticId"] isEqual:incoming[@"diagnosticId"]] ||
                ![expected[@"evidenceVersion"] isEqual:incoming[@"evidenceVersion"]] ||
                (intent && (![intent isEqual:reply[@"intent"]] ||
                   ![expected[@"cardId"] isEqual:incoming[@"cardId"]] ||
                   ![expected[@"renderId"] isEqual:incoming[@"renderId"]]))) {
                completion(nil,QYError(5,@"诊断响应与当前证据不匹配。")); return;
            }
            if (publish) adapter.published=YES;
            completion(reply,nil);
        });
    });
}
@end
