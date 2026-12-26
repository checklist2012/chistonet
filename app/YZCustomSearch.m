#import "YZSettings.h"
#include <string.h>

@implementation YZSettings (CustomSearch)

+ (NSString *)customSearchTemplate {
    return [[NSUserDefaults standardUserDefaults]
        stringForKey:@"ChistoCustomSearchTemplate"];
}

+ (BOOL)setCustomSearchTemplate:(NSString *)value {
    value = [value stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSUserDefaults *defaults =
        [NSUserDefaults standardUserDefaults];

    if (![value length]) {
        [defaults removeObjectForKey:@"ChistoCustomSearchTemplate"];
    } else {
        if ([value length] > 2048)
            return NO;

        if ([value rangeOfCharacterFromSet:
                [NSCharacterSet whitespaceAndNewlineCharacterSet]]
                .location != NSNotFound)
            return NO;

        if ([value rangeOfCharacterFromSet:
                [NSCharacterSet controlCharacterSet]]
                .location != NSNotFound)
            return NO;

        NSRange marker = [value rangeOfString:@"%s"];

        if (marker.location == NSNotFound)
            return NO;

        NSUInteger end = NSMaxRange(marker);

        if ([value rangeOfString:@"%s"
                options:0
                range:NSMakeRange(end, [value length] - end)]
                .location != NSNotFound)
            return NO;

        NSCharacterSet *hex =
            [NSCharacterSet characterSetWithCharactersInString:
                @"0123456789abcdefABCDEF"];

        for (NSUInteger i = 0; i < [value length]; ++i) {
            if ([value characterAtIndex:i] != '%')
                continue;

            if (i == marker.location) {
                ++i;
                continue;
            }

            if (i + 2 >= [value length] ||
                ![hex characterIsMember:[value characterAtIndex:i + 1]] ||
                ![hex characterIsMember:[value characterAtIndex:i + 2]])
                return NO;

            i += 2;
        }

        NSRange separator = [value rangeOfString:@"://"];

        if (separator.location == NSNotFound)
            return NO;

        NSUInteger start = NSMaxRange(separator);

        NSRange authorityEnd =
            [value rangeOfCharacterFromSet:
                [NSCharacterSet characterSetWithCharactersInString:@"/?"]
                options:0
                range:NSMakeRange(start, [value length] - start)];

        if (authorityEnd.location == NSNotFound ||
            marker.location < authorityEnd.location)
            return NO;

        NSRange fragment = [value rangeOfString:@"#"];

        if (fragment.location != NSNotFound &&
            marker.location > fragment.location)
            return NO;

        NSString *probe =
            [value stringByReplacingOccurrencesOfString:@"%s"
                                             withString:@"chistoquery"];

        NSURL *url = [NSURL URLWithString:probe];
        NSString *scheme = [[url scheme] lowercaseString];

        if ((! [scheme isEqualToString:@"https"] &&
             ! [scheme isEqualToString:@"http"]) ||
            ![[url host] length] ||
            [url user] != nil ||
            [url password] != nil)
            return NO;

        [defaults setObject:value
                     forKey:@"ChistoCustomSearchTemplate"];
    }

    [defaults synchronize];

    [[NSNotificationCenter defaultCenter]
        postNotificationName:YZSettingsDidChangeNotification
                       object:self];

    return YES;
}

+ (yozora_address_kind)resolveAddressText:(NSString *)text
        into:(char *)address capacity:(size_t)capacity {
    if (!text || !address || !capacity)
        return YOZORA_ADDRESS_INVALID;

    yozora_address_kind kind =
        yozora_address_resolve([text UTF8String],
                              [self searchEngine],
                              address, capacity);

    if (kind == YOZORA_ADDRESS_INVALID ||
        kind == YOZORA_ADDRESS_URL)
        return kind;

    NSString *format = [self customSearchTemplate];

    if (![format length])
        return kind;

    NSString *query = [text stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSData *utf8 = [query dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *bytes = [utf8 bytes];

    NSMutableString *encoded =
        [NSMutableString stringWithCapacity:[utf8 length] * 3];

    for (NSUInteger i = 0; i < [utf8 length]; ++i) {
        unsigned char c = bytes[i];

        if ((c >= 'a' && c <= 'z') ||
            (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') ||
            c == '-' || c == '_' || c == '.' || c == '~')
            [encoded appendFormat:@"%c", c];
        else
            [encoded appendFormat:@"%%%02X", (unsigned int)c];
    }

    NSString *url =
        [format stringByReplacingOccurrencesOfString:@"%s"
                                         withString:encoded];

    const char *result = [url UTF8String];

    if (!result || strlen(result) >= capacity) {
        address[0] = '\0';
        return YOZORA_ADDRESS_INVALID;
    }

    memcpy(address, result, strlen(result) + 1);
    return kind;
}

@end
