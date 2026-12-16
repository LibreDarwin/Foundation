/*
 * Copyright (C) 2026, Samuel Zormeister.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSString.h>
#import <Foundation/NSCharacterSet.h>
#import <Foundation/NSData.h>
#import <Foundation/NSException.h>
#include <CoreFoundation/CFString.h>
#include <CoreFoundation/CFData.h>
#include <CoreFoundation/CFCharacterSet.h>
#include <CoreFoundation/CFURL.h>
#include <objc/runtime.h>
#include <stdlib.h>
#include <stdarg.h>
#include <string.h>

/* NSStringEncoding and CFStringEncoding are separate numbering schemes; only
 * the two encodings NSString.h declares are mapped. */
static CFStringEncoding
__NSStringCFEncoding(NSStringEncoding encoding)
{
    return (encoding == NSUTF8StringEncoding) ? kCFStringEncodingUTF8
                                              : kCFStringEncodingASCII;
}

/* The file builds under both ARC and MRC. Every CF creation below returns a
 * +1 object; factories hand it to callers at +0 (autoreleased under MRC,
 * bridge-transferred under ARC), while initializers hand it over at +1. */
#if __has_feature(objc_arc)
#define NSSTRING_FACTORY(value)      ((__bridge_transfer id)(value))
#if __has_feature(objc_arc)
#define NSARRAY_FACTORY(value)       ((__bridge_transfer NSArray *)(value))
#else
#define NSARRAY_FACTORY(value)       [(id)(value) autorelease]
#endif
#define NSSTRING_INITIALIZED(value)  ((__bridge_transfer id)(value))
#else
#define NSSTRING_FACTORY(value)      [(id)(value) autorelease]
#if __has_feature(objc_arc)
#define NSARRAY_FACTORY(value) ((__bridge_transfer id)(value))
#else
#define NSARRAY_FACTORY(value) [(id)(value) autorelease]
#endif

#if __has_feature(objc_arc)
#define NSARRAY_FACTORY(value) ((__bridge_transfer NSArray *)(value))
#else
#define NSARRAY_FACTORY(value) [(NSArray *)(value) autorelease]
#endif
#if __has_feature(objc_arc)
#define NSARRAY_FACTORY(value) ((__bridge_transfer id)(value))
#else
#define NSARRAY_FACTORY(value) [(id)(value) autorelease]
#endif

#define NSSTRING_INITIALIZED(value)  ((id)(value))
#endif

/* NSStringCompareOptions carry the same bit values as the kCFCompare* flags,
 * so the two pass straight through. NSLiteralSearch (2) is the default state
 * and has no flag of its own; NSRegularExpressionSearch is accepted here but
 * not implemented. */
static CFStringCompareFlags
__NSStringCompareFlags(NSStringCompareOptions mask)
{
    return (CFStringCompareFlags)mask;
}

static NSComparisonResult
__NSStringFromCFResult(CFComparisonResult result)
{
    if (result == kCFCompareEqualTo) {
        return NSOrderedSame;
    }
    return (result == kCFCompareLessThan) ? NSOrderedAscending : NSOrderedDescending;
}

static void
__NSStringRaiseNil(NSString *method)
{
    [NSException raise:NSInvalidArgumentException
                format:@"%@ called with nil argument", method];
}

static Class NSStringLocalClass = Nil;

@implementation NSString

+ (void)load {
    NSStringLocalClass = self;
}

/* Report CoreFoundation's class, not this one.  This @implementation exists
 * only to host methods; every string the port hands out is a CFStringRef, so
 * -class names __NSCFConstantString and isKindOfClass: walks the CF chain.
 * Answering with the port's own class made both tests fail for every string
 * and forced the CFGetTypeID workarounds used by NSCoder and
 * NSKeyedArchiver.  On a host with no Foundation to collide with, the lookup
 * returns this class and the override is a no-op. */
+ (Class)class {
    return self == NSStringLocalClass ? objc_getClass("NSString") : self;
}

- (BOOL)isKindOfClass:(Class)aClass {
    if (aClass == objc_getClass("NSString")) {
        return YES;
    }
    return [super isKindOfClass:aClass];
}

/* -(substringWithRange:) is an NSCFString cluster primitive, so the index-based
 * substring accessors and the replacing API derive from it and from
 * -(stringByReplacingOccurrencesOfString:withString:) rather than calling down
 * through a second layer of massaging. */
 - (instancetype)init {
     if (object_getClass(self) != NSStringLocalClass) {
         return self;
     }
     CFStringRef result = CFStringCreateWithCString(kCFAllocatorDefault, "", kCFStringEncodingUTF8);
     return NSSTRING_INITIALIZED(result);
 }

 - (instancetype)initWithFormat:(NSString *)format, ... {
     va_list args;
     va_start(args, format);
     NSString *result = [self initWithFormat:format arguments:args];
     va_end(args);
     return result;
 }

 - (instancetype)initWithFormat:(NSString *)format arguments:(va_list)argList {
     if (format == nil) {
         __NSStringRaiseNil(@"initWithFormat:arguments:");
     }
     CFStringRef result = CFStringCreateWithFormatAndArguments(kCFAllocatorDefault,
                                                               NULL,
                                                               (CFStringRef)format,
                                                               argList);
     return NSSTRING_INITIALIZED(result);
 }

+ (instancetype)stringWithFormat:(NSString *)format, ... {
    va_list args;
    va_start(args, format);
    CFStringRef result = CFStringCreateWithFormatAndArguments(kCFAllocatorDefault,
                                                              NULL,
                                                              (CFStringRef)format,
                                                              args);
    va_end(args);
    return NSSTRING_FACTORY(result);
}

- (NSString *)stringByAppendingFormat:(NSString *)format, ... {
    if (format == nil) {
        __NSStringRaiseNil(@"stringByAppendingFormat:");
    }
    va_list args;
    va_start(args, format);
    CFStringRef formatted = CFStringCreateWithFormatAndArguments(kCFAllocatorDefault,
                                                                  NULL,
                                                                  (CFStringRef)format,
                                                                  args);
    va_end(args);
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault,
                                                          0,
                                                          (CFStringRef)self);
    CFStringAppend(result, formatted);
    CFRelease(formatted);
    return NSSTRING_FACTORY(result);
}

- (NSArray *)componentsSeparatedByString:(NSString *)separator {
    if (separator == nil) {
        __NSStringRaiseNil(@"componentsSeparatedByString:");
    }
    CFArrayRef array = CFStringCreateArrayBySeparatingStrings(kCFAllocatorDefault,
                                                              (CFStringRef)self,
                                                              (CFStringRef)separator);
    /* The array and its elements are one +1 unit: CF's array callbacks retain
     * each element on insert in return for the separator call's +1, so a single
     * transfer hands the caller a fully-owned array. */
    return NSARRAY_FACTORY(array);
}

- (NSString *)stringByReplacingCharactersInRange:(NSRange)range
                                       withString:(NSString *)replacement {
    if (replacement == nil) {
        __NSStringRaiseNil(@"stringByReplacingCharactersInRange:withString:");
    }
    if (range.location > NSUIntegerMax - range.length ||
        range.location + range.length > [self length]) {
        [NSException raise:NSRangeException
                    format:@"*** -[NSString stringByReplacingCharactersInRange:withString:]: "
                           @"range {%lu, %lu} extends beyond the string's bounds {%lu, %lu}",
                           (unsigned long)range.location, (unsigned long)range.length,
                           (unsigned long)0, (unsigned long)[self length]];
    }
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault,
                                                          0,
                                                          (CFStringRef)self);
    CFStringReplace(result, CFRangeMake((CFIndex)range.location, (CFIndex)range.length),
                    (CFStringRef)replacement);
    return NSSTRING_FACTORY(result);
}

- (NSString *)substringFromIndex:(NSUInteger)from {
    return [self substringWithRange:NSMakeRange(from, [self length] - from)];
}

- (NSString *)substringToIndex:(NSUInteger)to {
    return [self substringWithRange:NSMakeRange(0, to)];
}

 + (instancetype)stringWithUTF8String:(const char *)utf8String {
    return [[self alloc] initWithUTF8String:utf8String];
}

+ (nullable instancetype)stringWithContentsOfFile:(NSString *)path
                                         encoding:(NSStringEncoding)encoding
                                            error:(NSError **)error {
    return [[self alloc] initWithContentsOfFile:path encoding:encoding error:error];
}

+ (instancetype)stringWithString:(NSString *)string {
    return [[self alloc] initWithString:string];
}

- (instancetype)initWithString:(NSString *)string {
    if (string == nil) {
        __NSStringRaiseNil(@"initWithString:");
    }
    CFStringRef result = CFStringCreateCopy(kCFAllocatorDefault, (CFStringRef)string);
    return NSSTRING_INITIALIZED(result);
}

+ (instancetype)stringWithCharacters:(const unichar *)characters length:(NSUInteger)length {
    if (characters == NULL && length != 0) {
        __NSStringRaiseNil(@"stringWithCharacters:length:");
    }
    CFStringRef result = CFStringCreateWithCharacters(kCFAllocatorDefault,
                                                       (const UniChar *)characters,
                                                       (CFIndex)length);
    return NSSTRING_FACTORY(result);
}


- (instancetype)initWithUTF8String:(const char *)utf8String {
    CFStringRef result = CFStringCreateWithCString(kCFAllocatorDefault, utf8String, kCFStringEncodingUTF8);
    return NSSTRING_INITIALIZED(result);
}

- (instancetype)initWithBytes:(const void *)bytes
                       length:(NSUInteger)length
                     encoding:(NSStringEncoding)encoding {
    /* Returns nil when the bytes are not valid in the encoding, which callers
     * decoding untrusted input rely on to detect a malformed string. */
    CFStringRef result = CFStringCreateWithBytes(kCFAllocatorDefault,
                                                 (const UInt8 *)bytes,
                                                 (CFIndex)length,
                                                 __NSStringCFEncoding(encoding),
                                                 false);
    return NSSTRING_INITIALIZED(result);
}

- (instancetype)initWithContentsOfFile:(NSString *)path
                               encoding:(NSStringEncoding)encoding
                                  error:(NSError **)error {
    NSData *data = [NSData dataWithContentsOfFile:path options:0 error:error];
    if (data == nil) {
        return nil;
    }
    return [self initWithData:data encoding:encoding];
}

- (instancetype)initWithData:(NSData *)data encoding:(NSStringEncoding)encoding {
    if (data == nil) {
        __NSStringRaiseNil(@"initWithData:encoding:");
    }
    CFStringRef result = CFStringCreateFromExternalRepresentation(kCFAllocatorDefault,
                                                                  (CFDataRef)data,
                                                                  __NSStringCFEncoding(encoding));
    return NSSTRING_INITIALIZED(result);
}

- (NSData *)dataUsingEncoding:(NSStringEncoding)encoding {
    CFDataRef result = CFStringCreateExternalRepresentation(kCFAllocatorDefault,
                                                            (CFStringRef)self,
                                                            __NSStringCFEncoding(encoding),
                                                            0);
    if (result == NULL) {
        return nil;
    }
    return (__bridge NSData *)CFAutorelease(result);
}

- (NSData *)dataUsingEncoding:(NSStringEncoding)encoding
        allowLossyConversion:(BOOL)allowLossyConversion {
    UInt8 lossByte = allowLossyConversion ? '?' : 0;
    CFDataRef result = CFStringCreateExternalRepresentation(kCFAllocatorDefault,
                                                            (CFStringRef)self,
                                                            __NSStringCFEncoding(encoding),
                                                            lossByte);
    if (result == NULL) {
        return nil;
    }
    return (__bridge NSData *)CFAutorelease(result);
}

- (BOOL)isEqualToString:(NSString *)aString {
    if (aString == nil) {
        return NO;
    }
    return CFStringCompare((CFStringRef)self, (CFStringRef)aString, 0) == kCFCompareEqualTo;
}

- (BOOL)hasPrefix:(NSString *)aString {
    if (aString == nil) {
        __NSStringRaiseNil(@"hasPrefix:");
    }
    return CFStringHasPrefix((CFStringRef)self, (CFStringRef)aString);
}

- (BOOL)hasSuffix:(NSString *)aString {
    if (aString == nil) {
        __NSStringRaiseNil(@"hasSuffix:");
    }
    return CFStringHasSuffix((CFStringRef)self, (CFStringRef)aString);
}

- (BOOL)containsString:(NSString *)aString {
    return [self rangeOfString:aString options:0].location != NSNotFound;
}

- (NSComparisonResult)compare:(NSString *)string {
    return [self compare:string options:0 range:NSMakeRange(0, [self length])];
}

- (NSComparisonResult)compare:(NSString *)string options:(NSStringCompareOptions)mask {
    return [self compare:string options:mask range:NSMakeRange(0, [self length])];
}

- (NSComparisonResult)compare:(NSString *)string
                      options:(NSStringCompareOptions)mask
                        range:(NSRange)range {
    if (string == nil) {
        __NSStringRaiseNil(@"compare:options:range:");
    }
    CFComparisonResult result = CFStringCompareWithOptions((CFStringRef)self,
                                                           (CFStringRef)string,
                                                           CFRangeMake((CFIndex)range.location, (CFIndex)range.length),
                                                           __NSStringCompareFlags(mask));
    return __NSStringFromCFResult(result);
}

- (NSComparisonResult)caseInsensitiveCompare:(NSString *)string {
    return [self compare:string options:NSCaseInsensitiveSearch];
}

- (NSRange)rangeOfString:(NSString *)aString {
    return [self rangeOfString:aString options:0];
}

- (NSRange)rangeOfString:(NSString *)aString options:(NSStringCompareOptions)mask {
    if (aString == nil) {
        __NSStringRaiseNil(@"rangeOfString:options:");
    }
    CFRange found = CFStringFind((CFStringRef)self, (CFStringRef)aString,
                                 __NSStringCompareFlags(mask));
    if (found.location == kCFNotFound) {
        return NSMakeRange(NSNotFound, 0);
    }
    return NSMakeRange((NSUInteger)found.location, (NSUInteger)found.length);
}

- (NSString *)stringByAppendingString:(NSString *)aString {
    if (aString == nil) {
        __NSStringRaiseNil(@"stringByAppendingString:");
    }
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault, 0, (CFStringRef)self);
    CFStringAppend(result, (CFStringRef)aString);
    return NSSTRING_FACTORY(result);
}

- (NSString *)lowercaseString {
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault, 0, (CFStringRef)self);
    CFStringLowercase(result, NULL);
    return NSSTRING_FACTORY(result);
}

- (NSString *)uppercaseString {
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault, 0, (CFStringRef)self);
    CFStringUppercase(result, NULL);
    return NSSTRING_FACTORY(result);
}

- (NSString *)stringByTrimmingCharactersInSet:(NSCharacterSet *)set {
    if (set == nil) {
        __NSStringRaiseNil(@"stringByTrimmingCharactersInSet:");
    }
    CFIndex length = CFStringGetLength((CFStringRef)self);
    if (length == 0) {
        return NSSTRING_FACTORY(CFStringCreateWithCString(kCFAllocatorDefault, "", kCFStringEncodingUTF8));
    }
    /* Trim is symmetric: the result is the span between the first character not
     * in the set and the last character not in the set. Searching for non-members
     * beats walking members, because on a fully-covering set the member search
     * would run off the end of the string. */
    CFCharacterSetRef nonMembers = CFCharacterSetCreateInvertedSet(kCFAllocatorDefault,
                                                                   (CFCharacterSetRef)set);
    CFRange range = CFRangeMake(0, length);
    CFRange probe = CFRangeMake(0, 0);
    CFStringFindCharacterFromSet((CFStringRef)self, nonMembers, range, 0, &probe);
    if (probe.location == kCFNotFound) {
        /* Every character is a member: the whole string trims away. */
        CFRelease(nonMembers);
        return NSSTRING_FACTORY(CFStringCreateWithCString(kCFAllocatorDefault, "", kCFStringEncodingUTF8));
    }
    CFIndex left = probe.location;
    probe = CFRangeMake(0, 0);
    CFStringFindCharacterFromSet((CFStringRef)self, nonMembers, range, kCFCompareBackwards, &probe);
    CFIndex right = probe.location + 1;
    CFRelease(nonMembers);
    CFStringRef result = CFStringCreateWithSubstring(kCFAllocatorDefault, (CFStringRef)self,
                                                     CFRangeMake(left, right - left));
    return NSSTRING_FACTORY(result);
}

- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)target
                                        withString:(NSString *)replacement {
    if (target == nil || replacement == nil) {
        __NSStringRaiseNil(@"stringByReplacingOccurrencesOfString:withString:");
    }
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault, 0, (CFStringRef)self);
    CFStringFindAndReplace(result, (CFStringRef)target, (CFStringRef)replacement,
                           CFRangeMake(0, CFStringGetLength(result)),
                           __NSStringCompareFlags(NSLiteralSearch));
    return NSSTRING_FACTORY(result);
}

- (nullable NSString *)stringByAddingPercentEscapesUsingEncoding:(NSStringEncoding)encoding {
    CFStringRef result = CFURLCreateStringByAddingPercentEscapes(kCFAllocatorDefault,
                                                                (CFStringRef)self,
                                                                NULL,
                                                                CFSTR("!*'();:@&=+$,/?%#[]"),
                                                                (CFStringEncoding)encoding);
    return (__bridge_transfer NSString *)result;
}

- (nullable NSString *)stringByReplacingPercentEscapesUsingEncoding:(NSStringEncoding)encoding {
    CFStringRef result = CFURLCreateStringByReplacingPercentEscapesUsingEncoding(kCFAllocatorDefault,
                                                                                 (CFStringRef)self,
                                                                                 NULL,
                                                                                 (CFStringEncoding)encoding);
    return (__bridge_transfer NSString *)result;
}

- (unichar)characterAtIndex:(NSUInteger)index {
    CFIndex length = CFStringGetLength((CFStringRef)self);
    if ((CFIndex)index >= length) {
        [NSException raise:NSRangeException
                    format:@"*** -[NSString characterAtIndex:]: index (%lu) beyond bounds (%ld)",
                           (unsigned long)index, (long)length];
    }
    return CFStringGetCharacterAtIndex((CFStringRef)self, (CFIndex)index);
}

static BOOL
__NSStringIsCFString(id object)
{
    if (object == nil) {
        return NO;
    }
    for (Class cls = object_getClass(object); cls != Nil; cls = class_getSuperclass(cls)) {
        if (cls == NSStringLocalClass) {
            return NO;
        }
    }
    return CFGetTypeID((__bridge CFTypeRef)object) == CFStringGetTypeID();
}

- (unsigned long long)_cfTypeID {
    return CFStringGetTypeID();
}

- (unsigned int)_fastestEncodingInCFStringEncoding {
    return kCFStringEncodingUTF8;
}

- (unsigned int)_smallestEncodingInCFStringEncoding {
    return kCFStringEncodingUTF8;
}

- (const char *)_fastCStringContents:(BOOL)nullTerminated {
    (void)nullTerminated;
    return [self UTF8String];
}

- (BOOL)getFileSystemRepresentation:(char *)buffer maxLength:(NSUInteger)maxLength {
    const char *utf8 = [self UTF8String];
    if (utf8 == NULL || buffer == NULL) {
        return NO;
    }
    size_t length = strlen(utf8);
    if (length >= maxLength) {
        return NO;
    }
    memcpy(buffer, utf8, length + 1);
    return YES;
}

- (const char *)UTF8String {
    CFStringRef cfString = (__bridge CFStringRef)self;
    BOOL ownsCFString = NO;

    if (!__NSStringIsCFString(self)) {
        NSUInteger length = [self length];
        unichar *characters = length == 0 ? NULL : malloc(length * sizeof(unichar));
        if (length != 0 && characters == NULL) {
            return NULL;
        }
        [self getCharacters:characters range:NSMakeRange(0, length)];
        cfString = CFStringCreateWithCharacters(kCFAllocatorDefault, characters, (CFIndex)length);
        free(characters);
        if (cfString == NULL) {
            return NULL;
        }
        ownsCFString = YES;
    }

    const char *ptr = ownsCFString ? NULL : CFStringGetCStringPtr(cfString, kCFStringEncodingUTF8);
    if (ptr != NULL) {
        return ptr;
    }
    /* Fall back to rendering into a buffer that lives as long as the
     * string, keyed by selector so repeated calls replace the old one. */
    CFIndex length = CFStringGetLength(cfString);
    CFIndex maxSize = CFStringGetMaximumSizeForEncoding(length, kCFStringEncodingUTF8);
    char *buffer = malloc((size_t)maxSize + 1);
    BOOL converted = buffer != NULL &&
        CFStringGetCString(cfString, buffer, maxSize + 1, kCFStringEncodingUTF8);
    if (ownsCFString) {
        CFRelease(cfString);
    }
    if (!converted) {
        free(buffer);
        return NULL;
    }
    NSData *data = [NSData dataWithBytesNoCopy:buffer length:(NSUInteger)(maxSize + 1) freeWhenDone:YES];
    objc_setAssociatedObject(self, _cmd, data, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return buffer;
}

@end

/* CFStringCreateMutable takes maxLength, not a capacity hint: a non-zero value
 * is a hard limit on the string's length. NSMutableString has no such limit, so
 * the requested capacity is only a hint and 0 is passed through. */
static Class NSMutableStringLocalClass = Nil;

@implementation NSMutableString

+ (void)load {
    NSMutableStringLocalClass = self;
}

+ (Class)class {
    return self == NSMutableStringLocalClass ? objc_getClass("NSMutableString") : self;
}

+ (instancetype)string {
    return [self stringWithCapacity:0];
}

+ (instancetype)stringWithFormat:(NSString *)format, ... {
    if (format == nil) {
        __NSStringRaiseNil(@"stringWithFormat:");
    }
    va_list args;
    va_start(args, format);
    CFMutableStringRef result = CFStringCreateMutable(kCFAllocatorDefault, 0);
    CFStringAppendFormatAndArguments(result, NULL, (CFStringRef)format, args);
    va_end(args);
    return NSSTRING_FACTORY(result);
}

+ (instancetype)stringWithCapacity:(NSUInteger)capacity {
    (void)capacity;
    CFMutableStringRef result = CFStringCreateMutable(kCFAllocatorDefault, 0);
    return NSSTRING_FACTORY(result);
}

- (void)appendString:(NSString *)string {
    CFStringAppend((CFMutableStringRef)self, (CFStringRef)string);
}

- (void)appendFormat:(NSString *)format, ... {
    va_list args;
    va_start(args, format);
    CFStringAppendFormatAndArguments((CFMutableStringRef)self, NULL,
                                     (CFStringRef)format, args);
    va_end(args);
}

- (void)setString:(NSString *)string {
    if (string == nil) {
        __NSStringRaiseNil(@"setString:");
    }
    CFStringReplaceAll((CFMutableStringRef)self, (CFStringRef)string);
}

- (instancetype)init {
    if (object_getClass(self) != NSMutableStringLocalClass) {
        return self;
    }
    CFMutableStringRef result = CFStringCreateMutable(kCFAllocatorDefault, 0);
    return NSSTRING_INITIALIZED(result);
}

- (nullable instancetype)initWithCapacity:(NSUInteger)capacity {
    /* Like +stringWithCapacity:, `capacity` is only a hint; CFStringCreateMutable's
     * maxLength argument is a hard limit, so pass 0 to leave the string unbounded. */
    (void)capacity;
    CFMutableStringRef result = CFStringCreateMutable(kCFAllocatorDefault, 0);
    return NSSTRING_INITIALIZED(result);
}

- (nullable instancetype)initWithString:(NSString *)string {
    if (string == nil) {
        __NSStringRaiseNil(@"initWithString:");
    }
    CFMutableStringRef result = CFStringCreateMutableCopy(kCFAllocatorDefault, 0,
                                                          (CFStringRef)string);
    return NSSTRING_INITIALIZED(result);
}

- (void)insertString:(NSString *)string atIndex:(NSUInteger)location {
    if (string == nil) {
        __NSStringRaiseNil(@"insertString:atIndex:");
    }
    CFStringInsert((CFMutableStringRef)self, (CFIndex)location, (CFStringRef)string);
}

- (void)deleteCharactersInRange:(NSRange)range {
    CFRange cfRange = CFRangeMake((CFIndex)range.location, (CFIndex)range.length);
    CFStringDelete((CFMutableStringRef)self, cfRange);
}

- (void)replaceCharactersInRange:(NSRange)range withString:(NSString *)string {
    if (string == nil) {
        __NSStringRaiseNil(@"replaceCharactersInRange:withString:");
    }
    CFRange cfRange = CFRangeMake((CFIndex)range.location, (CFIndex)range.length);
    CFStringReplace((CFMutableStringRef)self, cfRange, (CFStringRef)string);
}

- (NSUInteger)replaceOccurrencesOfString:(NSString *)target
                              withString:(NSString *)replacement
                                 options:(NSStringCompareOptions)options
                                   range:(NSRange)searchRange {
    if (target == nil || replacement == nil) {
        __NSStringRaiseNil(@"replaceOccurrencesOfString:withString:options:range:");
    }
    CFIndex count = CFStringFindAndReplace((CFMutableStringRef)self,
                                            (CFStringRef)target,
                                            (CFStringRef)replacement,
                                            CFRangeMake((CFIndex)searchRange.location, (CFIndex)searchRange.length),
                                            (CFOptionFlags)options);
    return (NSUInteger)count;
}

@end
