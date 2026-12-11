#import <Foundation/Foundation.h>

/// Plain Siri text. Preserves Unicode; removes ChatGPT renderer control tokens.
NSString *SP18ReadableResponse(NSString *text);
