//
//  URLFix.m
//  AutumnBoard
//
//  Created by Hailey on 30.12.2026.
//

#import <Foundation/Foundation.h>

// thank you livecontainer
// makes safari able to open data urls
@implementation NSURL(hack)
- (BOOL)safari_isHTTPFamilyURL {
    // Screw it, Apple
    return YES;
}
@end
