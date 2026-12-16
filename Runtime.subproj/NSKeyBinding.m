/*
 * Copyright (C) 2026, PureDarwin Project.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>

@interface NSKeyBinding : NSObject {
    Class _class;
    NSString *_key;
    void *_funcP;
}

- (NSString *)key;
- (Class)targetClass;
- (void)setKey:(NSString *)key;

@end

@interface NSKeyGetBinding : NSKeyBinding
- (id)getValueFromObject:(id)object;
@end

@interface NSKeySetBinding : NSKeyBinding
- (BOOL)isScalarProperty;
- (void)setValue:(id)value inObject:(id)object;
@end

@interface _NSSelectorGetBinding : NSKeyGetBinding {
    SEL getSel;
    IMP getMethod;
    void *get;
}
- (instancetype)initWithFunc:(void *)function forImp:(IMP)implementation selector:(SEL)selector;
@end

@interface _NSKVCPIvarGetBinding : NSKeyGetBinding {
    long offset;
    void *get;
}
- (instancetype)initWithFunc:(void *)function ivarOffset:(long)ivarOffset;
@end

@interface _NSSelectorSetBinding : NSKeySetBinding {
    SEL setSel;
    IMP setMethod;
    void *set;
}
- (instancetype)initWithSetFunc:(void *)function forImp:(IMP)implementation selector:(SEL)selector;
@end

@interface _NSKVCPIvarSetBinding : NSKeySetBinding {
    long offset;
    void *set;
}
- (instancetype)initWithSetFunc:(void *)function ivarOffset:(long)ivarOffset;
@end

@implementation NSKeyBinding

- (NSString *)key {
    return _key;
}

- (Class)targetClass {
    return _class;
}

- (void)setKey:(NSString *)key {
    _key = [key copy];
}

@end

@implementation NSKeyGetBinding

- (id)getValueFromObject:(id)object {
    (void)object;
    return nil;
}

@end

@implementation NSKeySetBinding

- (BOOL)isScalarProperty {
    return YES;
}

- (void)setValue:(id)value inObject:(id)object {
    (void)value;
    (void)object;
}

@end

@implementation _NSSelectorGetBinding

- (instancetype)initWithFunc:(void *)function forImp:(IMP)implementation selector:(SEL)selector {
    self = [super init];
    if (self != nil) {
        get = function;
        getMethod = implementation;
        getSel = selector;
    }
    return self;
}

- (id)getValueFromObject:(id)object {
    typedef __unsafe_unretained id (*GetFunc)(id, SEL, IMP);
    return ((GetFunc)get)(object, getSel, getMethod);
}

@end

@implementation _NSKVCPIvarGetBinding

- (instancetype)initWithFunc:(void *)function ivarOffset:(long)ivarOffset {
    self = [super init];
    if (self != nil) {
        get = function;
        offset = ivarOffset;
    }
    return self;
}

- (id)getValueFromObject:(id)object {
    typedef __unsafe_unretained id (*IvarGetFunc)(void *, void *, id, id);
    if (object == nil) {
        return nil;
    }
    void *slot = (void *)((char *)(__bridge void *)object + offset);
    return ((IvarGetFunc)get)(slot, (__bridge void *)self, object, nil);
}

@end

@implementation _NSSelectorSetBinding

- (instancetype)initWithSetFunc:(void *)function forImp:(IMP)implementation selector:(SEL)selector {
    self = [super init];
    if (self != nil) {
        set = function;
        setMethod = implementation;
        setSel = selector;
    }
    return self;
}

- (void)setValue:(id)value inObject:(id)object {
    typedef void (*SetFunc)(id, SEL, id, IMP);
    ((SetFunc)set)(object, setSel, value, setMethod);
}

@end

@implementation _NSKVCPIvarSetBinding

- (instancetype)initWithSetFunc:(void *)function ivarOffset:(long)ivarOffset {
    self = [super init];
    if (self != nil) {
        set = function;
        offset = ivarOffset;
    }
    return self;
}

- (void)setValue:(id)value inObject:(id)object {
    typedef void (*IvarSetFunc)(id, void *, id, id);
    if (object == nil) {
        return;
    }
    void *slot = (void *)((char *)(__bridge void *)object + offset);
    ((IvarSetFunc)set)(value, slot, value, object);
}

@end
