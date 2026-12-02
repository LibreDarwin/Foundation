/* Copyright (c) 2006-2007 Christopher J. W. Lloyd
   Copyright (c) 2025 xnuports project

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE. */

/* NSRegularExpression.m */

#import <Foundation/NSRegularExpression.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSTextCheckingResult.h>
#import <objc/runtime.h>
#include <string.h>

static Class NSRegularExpressionPeerClass(Class selected)
{
    if (selected == Nil) {
        return Nil;
    }
    const char *wanted = class_getName(selected);
    Class found = Nil;
    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    for (unsigned int index = 0; index < count; index++) {
        if (classes[index] != selected && strcmp(class_getName(classes[index]), wanted) == 0) {
            found = classes[index];
            break;
        }
    }
    free(classes);
    return found;
}

static Class NSRegularExpressionPeer(void)
{
    return NSRegularExpressionPeerClass([NSRegularExpression class]);
}

static Class NSDataDetectorPeer(void)
{
    return NSRegularExpressionPeerClass([NSDataDetector class]);
}

@implementation NSRegularExpression

+ (NSRegularExpression *)regularExpressionWithPattern:(NSString *)pattern options:(NSRegularExpressionOptions)options error:(NSError **)error {
    Class peer = NSRegularExpressionPeer();
    if (peer != Nil && peer != self) {
        return [peer regularExpressionWithPattern:pattern options:options error:error];
    }
    return [[self alloc] initWithPattern:pattern options:options error:error];
}

- (instancetype)initWithPattern:(NSString *)pattern options:(NSRegularExpressionOptions)options error:(NSError **)error {
    Class peer = NSRegularExpressionPeer();
    if (peer != Nil && peer != [NSRegularExpression class]) {
        return (id)[[peer alloc] initWithPattern:pattern options:options error:error];
    }
    self = [super init];
    if (self != nil) {
        _pattern = [pattern copy];
        _options = options;
    }
    return self;
}

- (NSString *)pattern {
    return _pattern;
}

- (NSRegularExpressionOptions)options {
    return (NSRegularExpressionOptions)_options;
}

- (NSUInteger)numberOfCaptureGroups {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        return 0;
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    return [expression numberOfCaptureGroups];
}

+ (NSString *)escapedPatternForString:(NSString *)string {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == self) {
        return string;
    }
    return [peer escapedPatternForString:string];
}

@end

@implementation NSRegularExpression (NSMatching)

- (void)enumerateMatchesInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range usingBlock:(void (^)(NSTextCheckingResult * _Nullable, NSMatchingFlags, BOOL *))block {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        if (block != NULL) {
            BOOL stop = NO;
            block(nil, NSMatchingInternalError, &stop);
        }
        return;
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    [expression enumerateMatchesInString:string options:options range:range usingBlock:block];
}

- (NSArray *)matchesInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        return [NSArray array];
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    return [expression matchesInString:string options:options range:range];
}

- (NSUInteger)numberOfMatchesInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range {
    return [[self matchesInString:string options:options range:range] count];
}

- (NSTextCheckingResult *)firstMatchInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range {
    NSArray *matches = [self matchesInString:string options:options range:range];
    return matches.count > 0 ? [matches objectAtIndex:0] : nil;
}

- (NSRange)rangeOfFirstMatchInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range {
    NSTextCheckingResult *match = [self firstMatchInString:string options:options range:range];
    return match != nil ? [match range] : NSMakeRange(NSNotFound, 0);
}

@end

@implementation NSRegularExpression (NSReplacement)

- (NSString *)stringByReplacingMatchesInString:(NSString *)string options:(NSMatchingOptions)options range:(NSRange)range withTemplate:(NSString *)templ {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        return string;
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    return [expression stringByReplacingMatchesInString:string options:options range:range withTemplate:templ];
}

- (NSUInteger)replaceMatchesInString:(NSMutableString *)string options:(NSMatchingOptions)options range:(NSRange)range withTemplate:(NSString *)templ {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        return 0;
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    return [expression replaceMatchesInString:string options:options range:range withTemplate:templ];
}

- (NSString *)replacementStringForResult:(NSTextCheckingResult *)result inString:(NSString *)string offset:(NSInteger)offset template:(NSString *)templ {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == [NSRegularExpression class]) {
        return templ;
    }
    NSRegularExpression *expression = [[peer alloc] initWithPattern:_pattern
                                                            options:(NSRegularExpressionOptions)_options
                                                              error:NULL];
    return [expression replacementStringForResult:result inString:string offset:offset template:templ];
}

+ (NSString *)escapedTemplateForString:(NSString *)string {
    Class peer = NSRegularExpressionPeer();
    if (peer == Nil || peer == self) {
        return string;
    }
    return [peer escapedTemplateForString:string];
}

@end

@implementation NSDataDetector

+ (nullable NSDataDetector *)dataDetectorWithTypes:(NSTextCheckingTypes)checkingTypes error:(NSError **)error {
    Class peer = NSDataDetectorPeer();
    if (peer != Nil && peer != self) {
        return [peer dataDetectorWithTypes:checkingTypes error:error];
    }
    return [[self alloc] initWithTypes:checkingTypes error:error];
}

- (nullable instancetype)initWithTypes:(NSTextCheckingTypes)checkingTypes error:(NSError **)error {
    Class peer = NSDataDetectorPeer();
    if (peer != Nil && peer != [NSDataDetector class]) {
        return (id)[[peer alloc] initWithTypes:checkingTypes error:error];
    }
    self = [super init];
    if (self != nil) {
        _types = checkingTypes;
    }
    return self;
}

- (NSTextCheckingTypes)checkingTypes {
    return _types;
}

@end
