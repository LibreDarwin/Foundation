/*
 * Copyright (C) 2026, PureDarwin Project.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSUserDefaults.h>
#import <Foundation/NSData.h>
#import <Foundation/NSNumber.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSKeyedArchiver.h>
#include <CoreFoundation/CFPreferences.h>
#include <CoreFoundation/CFNumber.h>
#include <CoreFoundation/CFPropertyList.h>

NSString *const NSArgumentDomain = @"NSArgumentDomain";
NSString *const NSGlobalDomain = @"NSGlobalDomain";
NSString *const NSRegistrationDomain = @"NSRegistrationDomain";

/* Backed by CFPreferences for the current application; -registerDefaults keeps
 * its own volatile layer, consulted only when CFPreferences has no value. */

@implementation NSUserDefaults {
    NSMutableDictionary *_registered;
    NSMutableDictionary *_volatileDomains;
}

+ (NSUserDefaults *)standardUserDefaults {
    static NSUserDefaults *shared = nil;
    if (shared == nil) {
        shared = [[self alloc] init];
    }
    return shared;
}

+ (void)resetStandardUserDefaults {
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);
}

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        _registered = [NSMutableDictionary dictionaryWithCapacity:0];
        _volatileDomains = [NSMutableDictionary dictionaryWithCapacity:0];
    }
    return self;
}

- (id)objectForKey:(NSString *)key {
    if (key == nil) {
        return nil;
    }
    NSDictionary *arguments = [_volatileDomains objectForKey:NSArgumentDomain];
    id value = [arguments objectForKey:key];
    if (value != nil) {
        return value;
    }
    CFPropertyListRef propertyList = CFPreferencesCopyAppValue((CFStringRef)key,
                                                              kCFPreferencesCurrentApplication);
    if (propertyList != NULL) {
        return CFBridgingRelease(propertyList);
    }
    for (NSDictionary *domain in [_volatileDomains allValues]) {
        if (domain == arguments) {
            continue;
        }
        value = [domain objectForKey:key];
        if (value != nil) {
            return value;
        }
    }
    return [_registered objectForKey:key];
}


- (void)setObject:(id)value forKey:(NSString *)key {
    CFPreferencesSetAppValue((CFStringRef)key, (__bridge CFPropertyListRef)value,
                             kCFPreferencesCurrentApplication);
}

- (void)removeObjectForKey:(NSString *)key {
    CFPreferencesSetAppValue((CFStringRef)key, NULL, kCFPreferencesCurrentApplication);
}

- (NSString *)stringForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

- (NSArray *)arrayForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value isKindOfClass:[NSArray class]] ? value : nil;
}

- (NSArray *)stringArrayForKey:(NSString *)key {
    NSArray *array = [self arrayForKey:key];
    if (array == nil) {
        return nil;
    }
    for (id value in array) {
        if (![value isKindOfClass:[NSString class]]) {
            return nil;
        }
    }
    return array;
}

- (NSDictionary *)dictionaryForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}

- (NSData *)dataForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value isKindOfClass:[NSData class]] ? value : nil;
}

- (NSURL *)URLForKey:(NSString *)key {
    id value = [self objectForKey:key];
    if ([value isKindOfClass:[NSURL class]]) {
        return value;
    }
    if ([value isKindOfClass:[NSString class]]) {
        NSURL *url = [NSURL URLWithString:value];
        if (url != nil) {
            return url;
        }
        return [NSURL fileURLWithPath:value];
    }
    if ([value isKindOfClass:[NSData class]]) {
        return [NSKeyedUnarchiver unarchiveObjectWithData:value];
    }
    return nil;
}

- (NSInteger)integerForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value respondsToSelector:@selector(integerValue)] ? [value integerValue] : 0;
}

- (float)floatForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value respondsToSelector:@selector(floatValue)] ? [value floatValue] : 0;
}

- (double)doubleForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : 0;
}

- (BOOL)boolForKey:(NSString *)key {
    id value = [self objectForKey:key];
    return [value respondsToSelector:@selector(boolValue)] ? [value boolValue] : NO;
}

- (void)setInteger:(NSInteger)value forKey:(NSString *)key {
    [self setObject:[NSNumber numberWithLongLong:(long long)value] forKey:key];
}

- (void)setFloat:(float)value forKey:(NSString *)key {
    [self setObject:[NSNumber numberWithDouble:(double)value] forKey:key];
}

- (void)setDouble:(double)value forKey:(NSString *)key {
    [self setObject:[NSNumber numberWithDouble:value] forKey:key];
}

- (void)setBool:(BOOL)value forKey:(NSString *)key {
    [self setObject:[NSNumber numberWithBool:value] forKey:key];
}

- (void)setURL:(NSURL *)url forKey:(NSString *)key {
    if (url == nil) {
        [self removeObjectForKey:key];
        return;
    }
    [self setObject:[url absoluteString] forKey:key];
}

- (void)registerDefaults:(NSDictionary *)defaults {
    [_registered addEntriesFromDictionary:defaults];
}

- (NSDictionary *)dictionaryRepresentation {
    NSMutableDictionary *result = [NSMutableDictionary dictionaryWithDictionary:_registered];
    for (NSDictionary *domain in [_volatileDomains allValues]) {
        [result addEntriesFromDictionary:domain];
    }
    CFArrayRef keys = CFPreferencesCopyKeyList(kCFPreferencesCurrentApplication,
                                               kCFPreferencesCurrentUser,
                                               kCFPreferencesCurrentHost);
    if (keys != NULL) {
        for (CFIndex index = 0; index < CFArrayGetCount(keys); index++) {
            CFStringRef key = (CFStringRef)CFArrayGetValueAtIndex(keys, index);
            CFPropertyListRef value = CFPreferencesCopyAppValue(key,
                                                               kCFPreferencesCurrentApplication);
            if (value != NULL) {
                [result setObject:CFBridgingRelease(value) forKey:(__bridge NSString *)key];
            }
        }
        CFRelease(keys);
    }
    return result;
}

- (NSArray *)volatileDomainNames {
    NSMutableArray *names = [NSMutableArray arrayWithObject:NSRegistrationDomain];
    [names addObjectsFromArray:[_volatileDomains allKeys]];
    return names;
}

- (NSDictionary *)volatileDomainForName:(NSString *)name {
    if (name == nil) {
        return nil;
    }
    if ([name isEqualToString:NSRegistrationDomain]) {
        return _registered;
    }
    return [_volatileDomains objectForKey:name];
}

- (void)setVolatileDomain:(NSDictionary *)domain forName:(NSString *)name {
    if (name == nil) {
        return;
    }
    if (domain == nil) {
        [_volatileDomains removeObjectForKey:name];
        return;
    }
    [_volatileDomains setObject:[domain copy] forKey:name];
}

- (void)removeVolatileDomainForName:(NSString *)name {
    if (name != nil) {
        [_volatileDomains removeObjectForKey:name];
    }
}

- (BOOL)synchronize {
    return CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication) ? YES : NO;
}

@end
