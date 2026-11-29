#ifndef FrameworkCompatibility_h
#define FrameworkCompatibility_h

#import <Foundation/NSObject.h>
#import <Foundation/NSObjCRuntime.h>
#import "NSOperation.h"

@class NSArray;
@class NSMutableArray;
@class NSString;
@class NSNumber;
@class NSError;
@class NSURL;
@class NSXMLElement;

@interface NSBlockOperation : NSOperation
+ (instancetype)blockOperationWithBlock:(void (^)(void))block;
- (instancetype)initWithBlock:(void (^)(void))block;
- (void)addExecutionBlock:(void (^)(void))block;
@end

@interface NSURLQueryItem : NSObject
+ (instancetype)queryItemWithName:(NSString *)name value:(NSString *)value;
- (instancetype)initWithName:(NSString *)name value:(NSString *)value;
- (NSString *)name;
- (NSString *)value;
@end

@interface NSURLComponents : NSObject
+ (instancetype)componentsWithString:(NSString *)string;
+ (instancetype)componentsWithURL:(NSURL *)URL resolvingAgainstBaseURL:(BOOL)resolving;
- (instancetype)initWithString:(NSString *)string;
- (instancetype)initWithURL:(NSURL *)URL resolvingAgainstBaseURL:(BOOL)resolving;
- (NSString *)scheme;
- (void)setScheme:(NSString *)scheme;
- (NSString *)user;
- (void)setUser:(NSString *)user;
- (NSString *)password;
- (void)setPassword:(NSString *)password;
- (NSString *)host;
- (void)setHost:(NSString *)host;
- (NSNumber *)port;
- (void)setPort:(NSNumber *)port;
- (NSString *)path;
- (void)setPath:(NSString *)path;
- (NSString *)query;
- (void)setQuery:(NSString *)query;
- (NSString *)fragment;
- (void)setFragment:(NSString *)fragment;
- (NSString *)percentEncodedQuery;
- (void)setPercentEncodedQuery:(NSString *)query;
- (NSString *)percentEncodedFragment;
- (void)setPercentEncodedFragment:(NSString *)fragment;
- (NSArray *)queryItems;
- (void)setQueryItems:(NSArray *)queryItems;
- (NSString *)string;
- (NSURL *)URL;
@end

typedef NS_ENUM(NSUInteger, NSXMLNodeKind) {
    NSXMLInvalidKind = 0,
    NSXMLDocumentKind,
    NSXMLElementKind,
    NSXMLAttributeKind,
    NSXMLNamespaceKind,
    NSXMLProcessingInstructionKind,
    NSXMLCommentKind,
    NSXMLTextKind,
    NSXMLDTDKind,
    NSXMLEntityDeclarationKind,
    NSXMLAttributeDeclarationKind,
    NSXMLElementDeclarationKind,
    NSXMLNotationDeclarationKind
};

typedef NS_OPTIONS(NSUInteger, NSXMLNodeOptions) {
    NSXMLNodeOptionsNone = 0,
    NSXMLNodePreserveWhitespace = 1UL << 25
};

@interface NSXMLNode : NSObject {
@protected
    NSXMLNodeKind _kind;
    NSString *_name;
    NSString *_stringValue;
    NSMutableArray *_children;
    NSMutableArray *_attributes;
    NSXMLNode *_parent;
}
- (instancetype)initWithKind:(NSXMLNodeKind)kind;
- (NSXMLNodeKind)kind;
- (NSString *)name;
- (NSString *)stringValue;
- (NSArray *)children;
- (NSXMLNode *)attributeForName:(NSString *)name;
- (NSArray *)elementsForName:(NSString *)name;
- (void)detach;
@end

@interface NSXMLElement : NSXMLNode
- (instancetype)initWithName:(NSString *)name;
@end

@interface NSXMLDocument : NSXMLNode
- (instancetype)initWithXMLString:(NSString *)string options:(NSXMLNodeOptions)mask error:(NSError **)error;
- (NSXMLElement *)rootElement;
@end

@interface NSUndoManager : NSObject
- (void)registerUndoWithTarget:(id)target selector:(SEL)selector object:(id)object;
- (void)undo;
@end

#endif
