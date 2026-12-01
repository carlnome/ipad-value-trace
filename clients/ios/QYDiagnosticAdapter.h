#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, QYDiagnosticShortcut) {
    QYDiagnosticShortcutWhy,
    QYDiagnosticShortcutMissing,
    QYDiagnosticShortcutCode,
    QYDiagnosticShortcutSource,
    QYDiagnosticShortcutCalculation,
    QYDiagnosticShortcutBranch
};
typedef void (^QYDiagnosticReply)(NSDictionary * _Nullable reply, NSError * _Nullable error);
/// Supply an authenticated host transport. Route starts with /v1/ and never contains an origin URL.
typedef void (^QYDiagnosticTransport)(NSString *method, NSString *route,
                                      NSDictionary * _Nullable body, QYDiagnosticReply completion);

/// Main-thread API. One adapter per diagnostic panel/scene. No UIKit hooks or automatic clicks.
@interface QYDiagnosticAdapter : NSObject
- (instancetype)initWithTransport:(QYDiagnosticTransport)transport NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
+ (nullable NSDictionary *)readBuildIdentityFromBundle:(NSBundle *)bundle;
/// Pass the actual app-owned evidence produced by the capture layer. Calling again invalidates old requests.
- (void)selectSnapshot:(NSDictionary *)snapshot completion:(QYDiagnosticReply)completion;
- (void)clearSelection;
- (void)shortcut:(QYDiagnosticShortcut)intent completion:(QYDiagnosticReply)completion;
/// Host may call from an explicit request; poll status separately. No automatic polling.
- (void)startAnalysis:(QYDiagnosticReply)completion;
- (void)analysisStatus:(QYDiagnosticReply)completion;
@end
NS_ASSUME_NONNULL_END
