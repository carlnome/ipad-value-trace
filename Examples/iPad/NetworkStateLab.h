#import <UIKit/UIKit.h>

@interface VTScoreCardModel : NSObject
@property (nonatomic, copy) NSString *requestID;
@property (nonatomic, copy) NSString *imageKey;
@property (nonatomic, copy) NSString *displayValue;
@property (nonatomic) double points;
@property (nonatomic) double total;
@property (nonatomic) NSInteger httpStatus;
@end

VTScoreCardModel *VTParseScore(NSData *data, NSInteger status, NSString *requestID, NSString **problem);
VTScoreCardModel *VTParseScoreObserved(NSData *data, NSInteger status, NSString *requestID,
                                         NSString **problem, BOOL *missingTotal);
UIImage *VTScoreImage(NSString *key);

@interface VTNetworkStateLabController : UIViewController
@end
