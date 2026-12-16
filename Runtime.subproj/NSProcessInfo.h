/*
 * Copyright (C) 2026, PureDarwin Project.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#ifndef NSProcessInfo_h
#define NSProcessInfo_h

#import <Foundation/NSObject.h>
#import <Foundation/NSObjCRuntime.h>

#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSString.h>

typedef NS_OPTIONS(uint64_t, NSActivityOptions) {
    NSActivityIdleDisplaySleepDisabled = (1ULL << 40),
    NSActivityIdleSystemSleepDisabled = (1ULL << 20),
    NSActivitySuddenTerminationDisabled = (1ULL << 14),
    NSActivityAutomaticTerminationDisabled = (1ULL << 15),
    NSActivityAnimationTrackingEnabled = (1ULL << 45),
    NSActivityTrackingEnabled = (1ULL << 46),
    NSActivityUserInitiated = (0x00FFFFFFULL | NSActivityIdleSystemSleepDisabled),
    NSActivityUserInitiatedAllowingIdleSystemSleep = (NSActivityUserInitiated & ~NSActivityIdleSystemSleepDisabled),
    NSActivityBackground = 0x000000FFULL,
    NSActivityLatencyCritical = 0xFF00000000ULL,
    NSActivityUserInteractive = (NSActivityUserInitiated | NSActivityLatencyCritical),
};

typedef struct {
    NSInteger majorVersion;
    NSInteger minorVersion;
    NSInteger patchVersion;
} NSOperatingSystemVersion;

/*
 * Properties, as Foundation declares them, rather than methods: the
 * Objective-C calls are the same either way, but Swift imports a class
 * method returning the class as an initializer, so +processInfo came
 * through as an unusable init() and ProcessInfo.processInfo did not
 * exist.  And nonnull, as Foundation's are: without it environment is
 * an Optional in Swift, and environment["X"] does not compile.
 */
@interface NSProcessInfo : NSObject

@property (class, readonly, strong, nonnull) NSProcessInfo *processInfo;

@property (readonly, copy, nonnull) NSDictionary<NSString *, NSString *> *environment;
@property (readonly, copy, nonnull) NSArray<NSString *> *arguments;
@property (readonly, copy, nonnull) NSString *hostName;
@property (copy, nonnull) NSString *processName;
@property (readonly) int processIdentifier;
@property (readonly) NSUInteger processorCount;
@property (readonly) unsigned long long physicalMemory;
@property (readonly) NSOperatingSystemVersion operatingSystemVersion;
@property (readonly, copy) NSString *operatingSystemVersionString;
@property (readonly, copy) NSString *globallyUniqueString;

- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)version;
- (void)disableSuddenTermination;
- (void)enableSuddenTermination;
- (void)disableAutomaticTermination:(NSString *)reason;
- (void)enableAutomaticTermination:(NSString *)reason;
- (id<NSObject>)beginActivityWithOptions:(NSActivityOptions)options reason:(NSString *)reason;
- (void)endActivity:(id<NSObject>)activity;
- (void)performActivityWithOptions:(NSActivityOptions)options
                            reason:(NSString *)reason
                        usingBlock:(void (^)(void))block;

@end

#endif /* NSProcessInfo_h */
