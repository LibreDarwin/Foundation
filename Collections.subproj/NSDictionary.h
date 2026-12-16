/*
 * Copyright (C) 2026, Samuel Zormeister.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#ifndef NSDictionary_h
#define NSDictionary_h

#import <Foundation/NSObject.h>
#import <Foundation/NSObjCRuntime.h>
#import <Foundation/NSArray.h>

@class NSURL, NSError, NSString;

@interface NSDictionary<__covariant KeyType, __covariant ObjectType> : NSObject <NSCopying, NSMutableCopying, NSFastEnumeration>

/* CoreFoundation owns every dictionary this Foundation hands out, so -class names * the __NSCF* cluster class and isKindOfClass: walks its chain.  +class is
 * overridden to report CF's class so both agree.  See NSString.h. */
+ (Class)class;

+ (instancetype)dictionary;
+ (instancetype)dictionaryWithDictionary:(NSDictionary *)otherDictionary;
+ (instancetype)dictionaryWithObject:(ObjectType)object forKey:(id<NSCopying>)key;
/* The compiler emits +dictionaryWithObjects:forKeys:count: for a @{...}
 * literal, so it is API rather than convenience. */
+ (instancetype)dictionaryWithObjects:(const ObjectType _Nonnull [_Nullable])objects
                              forKeys:(const KeyType _Nonnull [_Nullable])keys
                                count:(NSUInteger)count;
+ (instancetype)dictionaryWithObjectsAndKeys:(ObjectType)firstObject, ... NS_REQUIRES_NIL_TERMINATION;

/* The plist readers. -contentsOfURL: is what NSProcessInfo-free code uses to
 * read SystemVersion.plist and friends; both go through CFPropertyList. */
+ (nullable instancetype)dictionaryWithContentsOfURL:(NSURL *)url
                                               error:(NSError **)error;
+ (nullable instancetype)dictionaryWithContentsOfFile:(NSString *)path;

- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary;

- (NSUInteger)count;
- (NSEnumerator *)keyEnumerator;
- (NSEnumerator *)objectEnumerator;
- (nullable id)objectForKey:(id)key;
- (nullable id)objectForKeyedSubscript:(id)key;
- (nullable id)valueForKey:(NSString *)key;
- (BOOL)isEqualToDictionary:(NSDictionary<KeyType, ObjectType> *)dictionary;
- (NSUInteger)hash;
- (id)copyWithZone:(NSZone *)zone;
- (id)mutableCopyWithZone:(NSZone *)zone;
- (NSArray<KeyType> *)allKeys;
- (void)enumerateKeysAndObjectsUsingBlock:(void (^)(KeyType key, ObjectType obj, BOOL *stop))block;

@end

@interface NSMutableDictionary<KeyType, ObjectType> : NSDictionary<KeyType, ObjectType>

+ (instancetype)dictionary;
+ (instancetype)dictionaryWithCapacity:(NSUInteger)capacity;
+ (instancetype)dictionaryWithDictionary:(NSDictionary *)otherDictionary;
+ (instancetype)dictionaryWithObject:(ObjectType)object forKey:(id<NSCopying>)key;
+ (instancetype)dictionaryWithObjects:(const ObjectType _Nonnull [_Nullable])objects
                              forKeys:(const KeyType _Nonnull [_Nullable])keys
                                count:(NSUInteger)count;
+ (instancetype)dictionaryWithObjectsAndKeys:(ObjectType)firstObject, ... NS_REQUIRES_NIL_TERMINATION;

- (instancetype)initWithCapacity:(NSUInteger)capacity;
- (instancetype)initWithObjectsAndKeys:(ObjectType)firstObject, ... NS_REQUIRES_NIL_TERMINATION;
- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary;
- (instancetype)initWithDictionary:(NSDictionary *)otherDictionary copyItems:(BOOL)flag;
- (void)setObject:(id)object forKey:(id)key;
- (void)setObject:(id)object forKeyedSubscript:(id)key;
- (void)removeObjectForKey:(id)key;

@end

#endif /* NSDictionary_h */
