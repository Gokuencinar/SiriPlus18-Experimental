#import "SP18ResponseText.h"

static NSString *VisibleEntity(NSString *body) {
    NSArray *fields=[body componentsSeparatedByString:@"\uE202"];
    if (![fields.firstObject isEqualToString:@"entity"] || fields.count<2) return @"";
    NSData *data=[fields.lastObject dataUsingEncoding:NSUTF8StringEncoding];
    id value=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
    if ([value isKindOfClass:NSArray.class] && [value count]>1 && [value[1] isKindOfClass:NSString.class]) return value[1];
    return @"";
}

NSString *SP18ReadableResponse(NSString *text) {
    if (![text isKindOfClass:NSString.class]) return nil;
    NSMutableString *result=[[text precomposedStringWithCanonicalMapping] mutableCopy];
    NSRegularExpression *tokens=[NSRegularExpression regularExpressionWithPattern:@"\uE200([^\uE201]*)\uE201" options:0 error:NULL];
    NSArray<NSTextCheckingResult *> *matches=[tokens matchesInString:result options:0 range:NSMakeRange(0,result.length)];
    // Work backwards: replacement lengths cannot invalidate preceding ranges.
    for (NSTextCheckingResult *match in matches.reverseObjectEnumerator) {
        NSString *body=[result substringWithRange:[match rangeAtIndex:1]];
        [result replaceCharactersInRange:match.range withString:VisibleEntity(body)];
    }
    // A provider can truncate a trailing renderer token mid-reference.
    NSRegularExpression *tail=[NSRegularExpression regularExpressionWithPattern:@"\uE200(?:cite|navlist|image_group|entity)\uE202[^\uE201]*$" options:0 error:NULL];
    [tail replaceMatchesInString:result options:0 range:NSMakeRange(0,result.length) withTemplate:@""];
    NSRegularExpression *trailingSpace=[NSRegularExpression regularExpressionWithPattern:@"[ \\t]+(?=\\r?$)" options:NSRegularExpressionAnchorsMatchLines error:NULL];
    [trailingSpace replaceMatchesInString:result options:0 range:NSMakeRange(0,result.length) withTemplate:@""];
    NSRegularExpression *blankLines=[NSRegularExpression regularExpressionWithPattern:@"(?:\\r?\\n[ \\t]*){3,}" options:0 error:NULL];
    [blankLines replaceMatchesInString:result options:0 range:NSMakeRange(0,result.length) withTemplate:@"\n\n"];
    return [result stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
