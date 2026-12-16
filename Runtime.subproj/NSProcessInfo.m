/*
 * Copyright (C) 2026, PureDarwin Project.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSProcessInfo.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSString.h>
#include <CoreFoundation/CFString.h>
#include <crt_externs.h>
#include <sys/sysctl.h>
#include <unistd.h>
#include <string.h>
#include <sys/time.h>

@implementation NSProcessInfo

+ (NSProcessInfo *)processInfo {
    static NSProcessInfo *shared = nil;
    if (shared == nil) {
        shared = [[self alloc] init];
    }
    return shared;
}

static NSString *_string(const char *cString) {
    return (NSString *)CFStringCreateWithCString(kCFAllocatorDefault, cString,
                                                 kCFStringEncodingUTF8);
}

static NSOperatingSystemVersion _operatingSystemVersion(void) {
    NSOperatingSystemVersion version = {0, 0, 0};
    char buffer[256];
    size_t length = sizeof(buffer);
    if (sysctlbyname("kern.osproductversion", buffer, &length, NULL, 0) != 0) {
        return version;
    }
    buffer[sizeof(buffer) - 1] = '\0';
    char *cursor = buffer;
    version.majorVersion = (NSInteger)strtol(cursor, &cursor, 10);
    if (*cursor == '.') {
        cursor++;
        version.minorVersion = (NSInteger)strtol(cursor, &cursor, 10);
        if (*cursor == '.') {
            cursor++;
            version.patchVersion = (NSInteger)strtol(cursor, &cursor, 10);
        }
    }
    return version;
}

static NSString *_operatingSystemBuildVersion(void) {
    char buffer[256];
    size_t length = sizeof(buffer);
    if (sysctlbyname("kern.osversion", buffer, &length, NULL, 0) != 0) {
        return _string("");
    }
    buffer[sizeof(buffer) - 1] = '\0';
    return _string(buffer);
}

- (NSArray<NSString *> *)arguments {
    int argc = *_NSGetArgc();
    char **argv = *_NSGetArgv();
    NSMutableArray<NSString *> *args = [NSMutableArray arrayWithCapacity:(NSUInteger)argc];

    for (int i = 0; i < argc; i++) {
        [args addObject:_string(argv[i])];
    }
    return args;
}

- (NSDictionary<NSString *, NSString *> *)environment {
    NSMutableDictionary *env = [NSMutableDictionary dictionaryWithCapacity:0];

    for (char **entry = *_NSGetEnviron(); entry != NULL && *entry != NULL; entry++) {
        char *equals = strchr(*entry, '=');
        if (equals == NULL) {
            continue;
        }

        CFStringRef key = CFStringCreateWithBytes(kCFAllocatorDefault,
                                                  (const UInt8 *)*entry,
                                                  (CFIndex)(equals - *entry),
                                                  kCFStringEncodingUTF8, false);
        [env setObject:_string(equals + 1) forKey:(__bridge NSString *)key];
        CFRelease(key);
    }
    return env;
}

- (NSString *)processName {
    const char *argv0 = (*_NSGetArgv())[0];
    if (argv0 == NULL) {
        return _string("");
    }

    const char *slash = strrchr(argv0, '/');
    return _string(slash != NULL ? slash + 1 : argv0);
}

- (int)processIdentifier {
    return getpid();
}

- (NSString *)hostName {
    char buffer[256];
    if (gethostname(buffer, sizeof(buffer)) != 0) {
        return _string("localhost");
    }
    buffer[sizeof(buffer) - 1] = '\0';
    return _string(buffer);
}

- (NSUInteger)processorCount {
    int count = 0;
    size_t length = sizeof(count);
    if (sysctlbyname("hw.ncpu", &count, &length, NULL, 0) != 0 || count < 1) {
        return 1;
    }
    return (NSUInteger)count;
}

- (unsigned long long)physicalMemory {
    uint64_t bytes = 0;
    size_t length = sizeof(bytes);
    if (sysctlbyname("hw.memsize", &bytes, &length, NULL, 0) != 0) {
        return 0;
    }
    return bytes;
}

- (NSOperatingSystemVersion)operatingSystemVersion {
    return _operatingSystemVersion();
}

- (NSString *)operatingSystemVersionString {
    NSOperatingSystemVersion version = _operatingSystemVersion();
    NSString *build = _operatingSystemBuildVersion();
    if ([build length] == 0) {
        return [NSString stringWithFormat:@"Version %ld.%ld.%ld",
                (long)version.majorVersion, (long)version.minorVersion,
                (long)version.patchVersion];
    }
    return [NSString stringWithFormat:@"Version %ld.%ld.%ld (Build %@)",
            (long)version.majorVersion, (long)version.minorVersion,
            (long)version.patchVersion, build];
}

- (NSString *)globallyUniqueString {
    static unsigned long counter = 0;
    struct timeval now = {0, 0};
    gettimeofday(&now, NULL);
    unsigned long sequence = __sync_add_and_fetch(&counter, 1);
    return [NSString stringWithFormat:@"%@-%d-%ld%06d-%lu",
            [self hostName], getpid(), (long)now.tv_sec, (int)now.tv_usec, sequence];
}

- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)version {
    NSOperatingSystemVersion current = [self operatingSystemVersion];
    if (current.majorVersion != version.majorVersion) {
        return current.majorVersion > version.majorVersion;
    }
    if (current.minorVersion != version.minorVersion) {
        return current.minorVersion > version.minorVersion;
    }
    return current.patchVersion >= version.patchVersion;
}

- (void)disableSuddenTermination {
}

- (void)enableSuddenTermination {
}

- (void)disableAutomaticTermination:(NSString *)reason {
    (void)reason;
}

- (void)enableAutomaticTermination:(NSString *)reason {
    (void)reason;
}

- (id<NSObject>)beginActivityWithOptions:(NSActivityOptions)options reason:(NSString *)reason {
    (void)options;
    (void)reason;
    return [[[NSObject alloc] init] autorelease];
}

- (void)endActivity:(id<NSObject>)activity {
    (void)activity;
}

- (void)performActivityWithOptions:(NSActivityOptions)options
                            reason:(NSString *)reason
                        usingBlock:(void (^)(void))block {
    (void)options;
    (void)reason;
    if (block != nil) {
        block();
    }
}

@end
