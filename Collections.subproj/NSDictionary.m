/*
 * Copyright (C) 2026, Samuel Zormeister.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSDictionary.h>
#import <Foundation/NSException.h>
#import <Foundation/NSURL.h>
#import "../URL.subproj/NSURLInternal.h"
#import <Foundation/NSError.h>
#import <Foundation/NSString.h>
#import <Foundation/NSCoder.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSEnumerator.h>
#include <CoreFoundation/CFDictionary.h>
#include <CoreFoundation/CFPropertyList.h>
#include <CoreFoundation/CFURL.h>
#include <CoreFoundation/CFData.h>
#include <CoreFoundation/CFStream.h>
#include <CoreFoundation/ForFoundationOnly.h>
#include <objc/runtime.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>

#if __has_feature(objc_arc)
#define NSDICT_ID(value) ((__bridge_transfer id)(value))
#define NSDICT_BORROWED(value) ((__bridge id)(value))
#define NSDICT_CF(type, value) ((__bridge type)(value))
#else
#define NSDICT_ID(value) ((id)(value))
#define NSDICT_BORROWED(value) ((id)(value))
#define NSDICT_CF(type, value) ((type)(value))
#endif

static CFDictionaryRef NSNSDictionaryCreate(const id *objects, const id *keys,
                                             NSUInteger count) {
    const void **objectValues = count == 0 ? NULL : malloc(count * sizeof(*objectValues));
    const void **keyValues = count == 0 ? NULL : malloc(count * sizeof(*keyValues));
    if ((count != 0 && objectValues == NULL) || (count != 0 && keyValues == NULL)) {
        free(objectValues);
        free(keyValues);
        return NULL;
    }
    for (NSUInteger index = 0; index < count; index++) {
        objectValues[index] = NSDICT_CF(const void *, objects[index]);
        keyValues[index] = NSDICT_CF(const void *, keys[index]);
    }
    CFDictionaryRef result = CFDictionaryCreate(kCFAllocatorDefault, keyValues, objectValues,
                                                (CFIndex)count,
                                                &kCFTypeDictionaryKeyCallBacks,
                                                &kCFTypeDictionaryValueCallBacks);
    free(objectValues);
    free(keyValues);
    return result;
}

/* Read a whole file into a CFData. CFReadStream would do, but plists are small
 * and stdio keeps this independent of the stream machinery. */
static CFDataRef pd_read_file(CFStringRef path) {
    char buf[1024];
    if (!CFStringGetCString(path, buf, sizeof(buf), kCFStringEncodingUTF8)) {
        return NULL;
    }

    FILE *f = fopen(buf, "rb");
    if (f == NULL) {
        return NULL;
    }
    if (fseek(f, 0, SEEK_END) != 0) {
        fclose(f);
        return NULL;
    }
    long size = ftell(f);
    if (size < 0) {
        fclose(f);
        return NULL;
    }
    rewind(f);

    UInt8 *bytes = malloc((size_t)size);
    if (bytes == NULL) {
        fclose(f);
        return NULL;
    }
    size_t got = fread(bytes, 1, (size_t)size, f);
    fclose(f);

    CFDataRef data = CFDataCreate(kCFAllocatorDefault, bytes, (CFIndex)got);
    free(bytes);
    return data;
}

static CFPropertyListRef pd_plist_from_path(CFStringRef path) {
    CFDataRef data = pd_read_file(path);
    if (data == NULL) {
        return NULL;
    }
    CFPropertyListRef plist = CFPropertyListCreateWithData(
        kCFAllocatorDefault, data, kCFPropertyListImmutable, NULL, NULL);
    CFRelease(data);

    if (plist != NULL && CFGetTypeID(plist) != CFDictionaryGetTypeID()) {
        CFRelease(plist);
        return NULL;
    }
    return plist;
}

static Class NSDictionaryLocalClass = Nil;

static BOOL
__NSDictionaryIsCFDictionary(id object)
{
    if (object == nil) {
        return NO;
    }
    for (Class cls = object_getClass(object); cls != Nil; cls = class_getSuperclass(cls)) {
        if (cls == NSDictionaryLocalClass) {
            return NO;
        }
    }
    return CFGetTypeID((__bridge CFTypeRef)object) == CFDictionaryGetTypeID();
}

static NSDictionary *
__NSDictionaryCreateImmutableCopy(id dictionary)
{
    if (__NSDictionaryIsCFDictionary(dictionary)) {
        return NSDICT_ID(CFDictionaryCreateCopy(kCFAllocatorDefault,
            NSDICT_CF(CFDictionaryRef, dictionary)));
    }

    NSMutableDictionary *copy = [NSMutableDictionary dictionaryWithCapacity:[dictionary count]];
    NSEnumerator *enumerator = [dictionary keyEnumerator];
    for (id key = [enumerator nextObject]; key != nil; key = [enumerator nextObject]) {
        [copy setObject:[dictionary objectForKey:key] forKey:key];
    }
    return NSDICT_ID(CFDictionaryCreateCopy(kCFAllocatorDefault,
        NSDICT_CF(CFDictionaryRef, copy)));
}

@implementation NSDictionary

+ (void)load {
    NSDictionaryLocalClass = self;
}

/* CoreFoundation owns every dictionary this Foundation hands out, so -class
 * names __NSDictionaryI and isKindOfClass: walks the CF chain.  Report CF's
 * class so both agree; on a host with no colliding Foundation the lookup
 * returns this class and the override is a no-op.  See NSString.m. */
+ (Class)class {
    return self == NSDictionaryLocalClass ? objc_getClass("NSDictionary") : self;
}

- (BOOL)isKindOfClass:(Class)aClass {
    if (aClass == objc_getClass("NSDictionary")) {
        return YES;
    }
    return [super isKindOfClass:aClass];
}

+ (instancetype)dictionary {
    return NSDICT_ID(CFDictionaryCreate(kCFAllocatorDefault, NULL, NULL, 0,
                                        &kCFTypeDictionaryKeyCallBacks,
                                        &kCFTypeDictionaryValueCallBacks));
}

+ (instancetype)dictionaryWithDictionary:(NSDictionary *)otherDictionary {
    if (otherDictionary == nil) {
        return [self dictionary];
    }
    return NSDICT_ID(CFDictionaryCreateCopy(kCFAllocatorDefault,
        NSDICT_CF(CFDictionaryRef, otherDictionary)));
}

+ (instancetype)dictionaryWithObject:(id)object forKey:(id)key {
    return [self dictionaryWithObjects:&object forKeys:&key count:1];
}

/* CFDictionaryCreate takes keys first, the ObjC spelling takes objects first. */
+ (instancetype)dictionaryWithObjects:(const id *)objects
                              forKeys:(const id *)keys
                                count:(NSUInteger)count {
    return NSDICT_ID(NSNSDictionaryCreate(objects, keys, count));
}

/* The (value, key, ...) nil-terminated varargs spelling.  A nil key mid-list
 * is the same programmer error Apple rejects with NSInvalidArgumentException. */
+ (instancetype)dictionaryWithObjectsAndKeys:(id)firstObject, ... {
    const void **objectValues = NULL;
    const void **keyValues = NULL;
    NSUInteger capacity = 0, count = 0;
    va_list args;
    va_start(args, firstObject);
    id value = firstObject;
    while (value != nil) {
        id key = va_arg(args, id);
        if (key == nil) {
            [NSException raise:NSInvalidArgumentException
                        format:@"dictionaryWithObjectsAndKeys: second object of each key/value pair must be non-nil"];
        }
        if (count == capacity) {
            capacity = capacity == 0 ? 8 : capacity * 2;
            objectValues = realloc(objectValues, capacity * sizeof(*objectValues));
            keyValues = realloc(keyValues, capacity * sizeof(*keyValues));
        }
        objectValues[count] = NSDICT_CF(const void *, value);
        keyValues[count] = NSDICT_CF(const void *, key);
        count++;
        value = va_arg(args, id);
    }
    va_end(args);
    CFDictionaryRef cf = CFDictionaryCreate(kCFAllocatorDefault, keyValues, objectValues,
                                            (CFIndex)count,
                                            &kCFTypeDictionaryKeyCallBacks,
                                            &kCFTypeDictionaryValueCallBacks);
    free(objectValues);
    free(keyValues);
    return NSDICT_ID(cf);
}

- (instancetype)init {
    if (object_getClass(self) != NSDictionaryLocalClass) {
        return self;
    }
    return NSDICT_ID(CFDictionaryCreate(kCFAllocatorDefault, NULL, NULL, 0,
                                        &kCFTypeDictionaryKeyCallBacks,
                                        &kCFTypeDictionaryValueCallBacks));
}

- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary {
    if (otherDictionary == nil) {
        return [self init];
    }
    return __NSDictionaryCreateImmutableCopy(otherDictionary);
}

/* A dictionary is written as two parallel lists, keys then objects, so the
 * pairing survives the round trip without either side being walked twice.  The
 * order the two lists are read back in is the order the archive holds them. */
- (void)encodeWithCoder:(NSCoder *)coder {
    NSArray *keys = [self allKeys];
    NSUInteger count = [keys count];
    NSMutableArray *objects = [NSMutableArray arrayWithCapacity:count];
    for (NSUInteger i = 0; i < count; i++) {
        id key = [keys objectAtIndex:i];
        [objects addObject:[self objectForKey:key]];
    }
    if ([coder allowsKeyedCoding]) {
        [coder encodeObject:keys forKey:@"NS.keys"];
        [coder encodeObject:objects forKey:@"NS.objects"];
    } else {
        [coder encodeValueOfObjCType:@encode(NSUInteger) at:&count];
        for (NSUInteger i = 0; i < count; i++) {
            [coder encodeObject:[keys objectAtIndex:i]];
            [coder encodeObject:[objects objectAtIndex:i]];
        }
    }
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    NSArray *keys = nil;
    NSArray *objects = nil;
    if ([coder allowsKeyedCoding]) {
        keys = [coder decodeObjectForKey:@"NS.keys"];
        objects = [coder decodeObjectForKey:@"NS.objects"];
    } else {
        NSUInteger count = 0;
        [coder decodeValueOfObjCType:@encode(NSUInteger) at:&count];
        NSMutableArray *readKeys = [NSMutableArray arrayWithCapacity:count];
        NSMutableArray *readObjects = [NSMutableArray arrayWithCapacity:count];
        for (NSUInteger i = 0; i < count; i++) {
            id key = [coder decodeObject];
            id object = [coder decodeObject];
            if (key == nil || object == nil) {
                return nil;
            }
            [readKeys addObject:key];
            [readObjects addObject:object];
        }
        keys = readKeys;
        objects = readObjects;
    }
    if (![keys isKindOfClass:[NSArray class]] || ![objects isKindOfClass:[NSArray class]]) {
        return nil;
    }
    NSUInteger count = [keys count];
    if (count != [objects count]) {
        return nil;
    }
    NSMutableDictionary *decoded =
        [NSMutableDictionary dictionaryWithCapacity:count];
    for (NSUInteger i = 0; i < count; i++) {
        [decoded setObject:[objects objectAtIndex:i] forKey:[keys objectAtIndex:i]];
    }
    return decoded;
}

- (void)enumerateKeysAndObjectsUsingBlock:(void (^)(id, id, BOOL *))block {
    CFIndex n = CFDictionaryGetCount(NSDICT_CF(CFDictionaryRef, self));
    if (n <= 0 || block == NULL) {
        return;
    }
    const void **keys = malloc((size_t)n * sizeof(*keys));
    const void **values = malloc((size_t)n * sizeof(*values));
    if (keys == NULL || values == NULL) {
        free(keys);
        free(values);
        return;
    }
    /* Snapshot first: the block is allowed to mutate a mutable receiver. */
    CFDictionaryGetKeysAndValues(NSDICT_CF(CFDictionaryRef, self), keys, values);
    BOOL stop = NO;
    for (CFIndex i = 0; i < n && !stop; i++) {
        block(NSDICT_BORROWED(keys[i]), NSDICT_BORROWED(values[i]), &stop);
    }
    free(keys);
    free(values);
}

+ (nullable instancetype)dictionaryWithContentsOfURL:(NSURL *)url
                                               error:(NSError **)error {
    if (error != NULL) {
        *error = nil;
    }
    if (url == nil) {
        return nil;
    }

    CFURLRef backing = NSURLBackingCFURL(url);
    if (backing == NULL) {
        return nil;
    }

    CFStringRef path = CFURLCopyFileSystemPath(backing, kCFURLPOSIXPathStyle);
    if (path == NULL) {
        return nil;
    }
    CFPropertyListRef plist = pd_plist_from_path(path);
    CFRelease(path);
    return NSDICT_ID(plist);
}

+ (nullable instancetype)dictionaryWithContentsOfFile:(NSString *)path {
    if (path == nil) {
        return nil;
    }
    return NSDICT_ID(pd_plist_from_path(NSDICT_CF(CFStringRef, path)));
}

- (NSUInteger)count {
    return (NSUInteger)CFDictionaryGetCount(NSDICT_CF(CFDictionaryRef, self));
}

- (nullable id)objectForKey:(id)key {
    return NSDICT_BORROWED(CFDictionaryGetValue(NSDICT_CF(CFDictionaryRef, self),
                                                NSDICT_CF(const void *, key)));
}

- (nullable id)valueForKey:(NSString *)key {
    return [self objectForKey:key];
}

- (nullable id)objectForKeyedSubscript:(id)key {
    return [self objectForKey:key];
}

- (BOOL)isEqualToDictionary:(NSDictionary *)dictionary {
    return dictionary != nil && CFEqual(NSDICT_CF(CFTypeRef, self),
                                        NSDICT_CF(CFTypeRef, dictionary));
}

- (NSUInteger)hash {
    return (NSUInteger)CFHash(NSDICT_CF(CFTypeRef, self));
}

- (id)copyWithZone:(NSZone *)zone {
    (void)zone;
    return __NSDictionaryCreateImmutableCopy(self);
}

- (id)mutableCopyWithZone:(NSZone *)zone {
    (void)zone;
    if (__NSDictionaryIsCFDictionary(self)) {
        return NSDICT_ID(CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0,
                                                        NSDICT_CF(CFDictionaryRef, self)));
    }
    NSMutableDictionary *copy = [NSMutableDictionary dictionaryWithCapacity:[self count]];
    NSEnumerator *enumerator = [self keyEnumerator];
    for (id key = [enumerator nextObject]; key != nil; key = [enumerator nextObject]) {
        [copy setObject:[self objectForKey:key] forKey:key];
    }
    return copy;
}

- (NSEnumerator *)keyEnumerator {
    return [[self allKeys] objectEnumerator];
}

- (NSEnumerator *)objectEnumerator {
    NSArray *keys = [self allKeys];
    NSMutableArray *values = [NSMutableArray arrayWithCapacity:[keys count]];
    for (id key in keys) {
        [values addObject:[self objectForKey:key]];
    }
    return [values objectEnumerator];
}

- (NSArray *)allKeys {
    if (!__NSDictionaryIsCFDictionary(self)) {
        NSMutableArray *keys = [NSMutableArray arrayWithCapacity:[self count]];
        NSEnumerator *enumerator = [self keyEnumerator];
        for (id key = [enumerator nextObject]; key != nil; key = [enumerator nextObject]) {
            [keys addObject:key];
        }
        return keys;
    }
    CFIndex n = CFDictionaryGetCount(NSDICT_CF(CFDictionaryRef, self));
    const void **keys = malloc(sizeof(void *) * (size_t)(n > 0 ? n : 1));
    if (keys == NULL) {
        return nil;
    }
    CFDictionaryGetKeysAndValues(NSDICT_CF(CFDictionaryRef, self), keys, NULL);
    CFArrayRef array = CFArrayCreate(kCFAllocatorDefault, keys, n,
                                     &kCFTypeArrayCallBacks);
    free(keys);
    return NSDICT_ID(array);
}

/* Fast enumeration walks the keys.  A dictionary instance is a bare
 * CFDictionary (bridged, not a laid-out ObjC object), so the once-per-loop
 * keys snapshot cannot live in an ivar; it is parked in an associated object,
 * which works on bridged instances and is released at the end of the loop.
 * Like NSArray, the cursor rides in state->state and mutationsPtr points at
 * state->extra[0], which is never written. */
static const void *NSDICT_FastEnumerationKeysKey = &NSDICT_FastEnumerationKeysKey;

- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state
                                 objects:(id __unsafe_unretained _Nullable[_Nonnull])stackbuf
                                   count:(NSUInteger)len {
    NSUInteger index = state->state;
    NSArray *keys;
    if (index == 0) {
        keys = [self allKeys];
        if (keys == nil) {
            return 0;
        }
        objc_setAssociatedObject(self, NSDICT_FastEnumerationKeysKey, keys,
                                 OBJC_ASSOCIATION_RETAIN);
    } else {
        keys = objc_getAssociatedObject(self, NSDICT_FastEnumerationKeysKey);
        if (keys == nil) {
            return 0;
        }
    }
    NSUInteger total = keys.count;
    if (index >= total) {
        objc_setAssociatedObject(self, NSDICT_FastEnumerationKeysKey, nil,
                                 OBJC_ASSOCIATION_RETAIN);
        return 0;
    }
    state->mutationsPtr = &state->extra[0];
    state->itemsPtr = stackbuf;
    NSUInteger filled = 0;
    while (index < total && filled < len) {
        stackbuf[filled++] = [keys objectAtIndex:index];
        index++;
    }
    state->state = index;
    return filled;
}

@end

static Class NSMutableDictionaryLocalClass = Nil;

@implementation NSMutableDictionary

+ (void)load {
    NSMutableDictionaryLocalClass = self;
}

+ (Class)class {
    return self == NSMutableDictionaryLocalClass ? objc_getClass("NSMutableDictionary") : self;
}

- (BOOL)isKindOfClass:(Class)aClass {
    if (aClass == objc_getClass("NSDictionary") ||
        aClass == objc_getClass("NSMutableDictionary")) {
        return YES;
    }
    return [super isKindOfClass:aClass];
}

+ (instancetype)dictionary {
    return [self dictionaryWithCapacity:0];
}

+ (instancetype)dictionaryWithCapacity:(NSUInteger)capacity {
    return NSDICT_ID(CFDictionaryCreateMutable(kCFAllocatorDefault, (CFIndex)capacity,
                                               &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks));
}

+ (instancetype)dictionaryWithDictionary:(NSDictionary *)otherDictionary {
    return [[self alloc] initWithDictionary:otherDictionary];
}

+ (instancetype)dictionaryWithObject:(id)object forKey:(id)key {
    NSMutableDictionary *dictionary = [self dictionaryWithCapacity:1];
    [dictionary setObject:object forKey:key];
    return dictionary;
}

+ (instancetype)dictionaryWithObjects:(const id *)objects
                               forKeys:(const id *)keys
                                 count:(NSUInteger)count {
    CFDictionaryRef source = NSNSDictionaryCreate(objects, keys, count);

    CFMutableDictionaryRef result = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, source);
    CFRelease(source);
    return NSDICT_ID(result);
}

+ (instancetype)dictionaryWithObjectsAndKeys:(id)firstObject, ... {
    const void **objectValues = NULL;
    const void **keyValues = NULL;
    NSUInteger capacity = 0, count = 0;
    va_list args;
    va_start(args, firstObject);
    id value = firstObject;
    while (value != nil) {
        id key = va_arg(args, id);
        if (key == nil) {
            [NSException raise:NSInvalidArgumentException
                        format:@"dictionaryWithObjectsAndKeys: second object of each key/value pair must be non-nil"];
        }
        if (count == capacity) {
            capacity = capacity == 0 ? 8 : capacity * 2;
            objectValues = realloc(objectValues, capacity * sizeof(*objectValues));
            keyValues = realloc(keyValues, capacity * sizeof(*keyValues));
        }
        objectValues[count] = NSDICT_CF(const void *, value);
        keyValues[count] = NSDICT_CF(const void *, key);
        count++;
        value = va_arg(args, id);
    }
    va_end(args);
    CFDictionaryRef source = CFDictionaryCreate(kCFAllocatorDefault, keyValues, objectValues,
                                                (CFIndex)count,
                                                &kCFTypeDictionaryKeyCallBacks,
                                                &kCFTypeDictionaryValueCallBacks);
    free(objectValues);
    free(keyValues);
    CFMutableDictionaryRef result = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, source);
    CFRelease(source);
    return NSDICT_ID(result);
}

- (instancetype)init {
    if (object_getClass(self) != NSMutableDictionaryLocalClass) {
        return self;
    }
    return [self initWithCapacity:0];
}

- (instancetype)initWithObjectsAndKeys:(id)firstObject, ... {
    self = [self initWithCapacity:0];
    if (self != nil) {
        va_list args;
        va_start(args, firstObject);
        id object = firstObject;
        while (object != nil) {
            id key = va_arg(args, id);
            if (key == nil) {
                va_end(args);
                [NSException raise:NSInvalidArgumentException
                            format:@"initWithObjectsAndKeys: second object of each key/value pair must be non-nil"];
            }
            [self setObject:object forKey:key];
            object = va_arg(args, id);
        }
        va_end(args);
    }
    return self;
}

- (instancetype)initWithCapacity:(NSUInteger)capacity {
    if (object_getClass(self) != NSMutableDictionaryLocalClass) {
        return self;
    }
    return NSDICT_ID(CFDictionaryCreateMutable(kCFAllocatorDefault, (CFIndex)capacity,
                                               &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks));
}

- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary {
    return [self initWithDictionary:otherDictionary copyItems:NO];
}

- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary copyItems:(BOOL)flag {
    self = [self initWithCapacity:otherDictionary.count];
    if (self != nil) {
        [otherDictionary enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            (void)stop;
            [self setObject:flag ? [obj copy] : obj forKey:key];
        }];
    }
    return self;
}

- (void)setObject:(id)object forKey:(id)key {
    CFDictionarySetValue(NSDICT_CF(CFMutableDictionaryRef, self),
                         NSDICT_CF(const void *, key), NSDICT_CF(const void *, object));
}

- (void)setObject:(id)object forKeyedSubscript:(id)key {
    [self setObject:object forKey:key];
}

- (void)removeObjectForKey:(id)key {
    CFDictionaryRemoveValue(NSDICT_CF(CFMutableDictionaryRef, self),
                            NSDICT_CF(const void *, key));
}

@end

#if DEPLOYMENT_RUNTIME_OBJC
__attribute__((constructor))
static void __NSCFDictionaryBridgeInit(void) {
    _CFRuntimeBridgeClasses(CFDictionaryGetTypeID(), "NSDictionary");
}
#endif
