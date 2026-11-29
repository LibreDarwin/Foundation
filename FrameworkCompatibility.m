#import "FrameworkCompatibility.h"
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSNull.h>
#import <Foundation/NSNumber.h>
#import <Foundation/NSString.h>
#import <Foundation/NSURL.h>
#include <ctype.h>
#include <stdlib.h>
#include <objc/message.h>

@interface NSURLComponents ()
- (void)_parseString:(NSString *)value;
- (void)_parseAuthority:(NSString *)authority;
@end

static NSInteger DVIntegerValue(NSString *value) {
    if (value == nil) {
        return 0;
    }
    return (NSInteger)strtol([value UTF8String], NULL, 10);
}

@interface NSXMLNode ()
- (void)_setName:(NSString *)name;
- (void)_setStringValue:(NSString *)value;
- (void)_addChild:(NSXMLNode *)node;
- (void)_addAttribute:(NSXMLNode *)node;
@end

@interface NSXMLDocument () {
    NSXMLElement *_rootElement;
}
- (void)_setRootElement:(NSXMLElement *)element;
@end

@implementation NSBlockOperation {
    NSMutableArray *_blocks;
}

+ (instancetype)blockOperationWithBlock:(void (^)(void))block {
    return [[self alloc] initWithBlock:block];
}

- (instancetype)initWithBlock:(void (^)(void))block {
    self = [self init];
    if (self != nil && block != nil) {
        [_blocks addObject:[block copy]];
    }
    return self;
}

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        _blocks = [NSMutableArray array];
    }
    return self;
}

- (void)addExecutionBlock:(void (^)(void))block {
    if (block != nil) {
        [_blocks addObject:[block copy]];
    }
}

- (void)main {
    for (id item in _blocks) {
        void (^block)(void) = item;
        block();
    }
}

@end

@implementation NSURLQueryItem {
    NSString *_name;
    NSString *_value;
}

+ (instancetype)queryItemWithName:(NSString *)name value:(NSString *)value {
    return [[self alloc] initWithName:name value:value];
}

- (instancetype)initWithName:(NSString *)name value:(NSString *)value {
    self = [super init];
    if (self != nil) {
        _name = [name copy];
        _value = [value copy];
    }
    return self;
}

- (NSString *)name {
    return _name;
}

- (NSString *)value {
    return _value;
}

@end

@implementation NSURLComponents {
    NSString *_scheme;
    NSString *_user;
    NSString *_password;
    NSString *_host;
    NSNumber *_port;
    NSString *_path;
    NSString *_percentEncodedQuery;
    NSString *_percentEncodedFragment;
}

+ (instancetype)componentsWithString:(NSString *)string {
    return [[self alloc] initWithString:string];
}

+ (instancetype)componentsWithURL:(NSURL *)URL resolvingAgainstBaseURL:(BOOL)resolving {
    return [[self alloc] initWithURL:URL resolvingAgainstBaseURL:resolving];
}

- (instancetype)initWithString:(NSString *)string {
    self = [self init];
    if (self != nil && string != nil) {
        [self _parseString:string];
    }
    return self;
}

- (instancetype)initWithURL:(NSURL *)URL resolvingAgainstBaseURL:(BOOL)resolving {
    if (URL == nil) {
        return nil;
    }
    self = [self init];
    if (self != nil) {
        [self _parseString:[URL absoluteString]];
    }
    return self;
}

- (void)_parseAuthority:(NSString *)authority {
    if (authority.length == 0) {
        _host = [@"" copy];
        return;
    }
    NSString *hostPort = authority;
    NSRange at = [authority rangeOfString:@"@"];
    if (at.location != NSNotFound) {
        NSString *userInfo = [authority substringToIndex:at.location];
        hostPort = [authority substringFromIndex:NSMaxRange(at)];
        NSRange userInfoColon = [userInfo rangeOfString:@":"];
        if (userInfoColon.location == NSNotFound) {
            _user = [userInfo copy];
        } else {
            _user = [[userInfo substringToIndex:userInfoColon.location] copy];
            _password = [[userInfo substringFromIndex:NSMaxRange(userInfoColon)] copy];
        }
    }
    NSRange colon = [hostPort rangeOfString:@":"];
    if (colon.location == NSNotFound) {
        _host = [hostPort copy];
    } else {
        _host = [[hostPort substringToIndex:colon.location] copy];
        NSString *port = [hostPort substringFromIndex:NSMaxRange(colon)];
        _port = [NSNumber numberWithInteger:DVIntegerValue(port)];
    }
}

- (void)_parseString:(NSString *)value {
    NSUInteger position = 0;
    NSUInteger length = value.length;
    NSRange scheme = [value rangeOfString:@"://"];
    if (scheme.location != NSNotFound) {
        _scheme = [[value substringToIndex:scheme.location] copy];
        position = NSMaxRange(scheme);
        NSUInteger authorityStart = position;
        while (position < length) {
            unichar c = [value characterAtIndex:position];
            if (c == '/' || c == '?' || c == '#') {
                break;
            }
            position++;
        }
        [self _parseAuthority:[value substringWithRange:NSMakeRange(authorityStart, position - authorityStart)]];
    }
    NSString *remainder = [value substringFromIndex:position];
    NSRange hash = [remainder rangeOfString:@"#"];
    NSString *beforeFragment = remainder;
    if (hash.location != NSNotFound) {
        beforeFragment = [remainder substringToIndex:hash.location];
        _percentEncodedFragment = [[remainder substringFromIndex:NSMaxRange(hash)] copy];
    }
    NSRange question = [beforeFragment rangeOfString:@"?"];
    NSString *pathPart = beforeFragment;
    if (question.location != NSNotFound) {
        pathPart = [beforeFragment substringToIndex:question.location];
        _percentEncodedQuery = [[beforeFragment substringFromIndex:NSMaxRange(question)] copy];
    }
    if (pathPart.length != 0) {
        _path = [pathPart copy];
    }
}

- (NSString *)scheme {
    return _scheme;
}

- (void)setScheme:(NSString *)scheme {
    _scheme = [scheme copy];
}

- (NSString *)user {
    return _user;
}

- (void)setUser:(NSString *)user {
    _user = [user copy];
}

- (NSString *)password {
    return _password;
}

- (void)setPassword:(NSString *)password {
    _password = [password copy];
}

- (NSString *)host {
    return _host;
}

- (void)setHost:(NSString *)host {
    _host = [host copy];
}

- (NSNumber *)port {
    return _port;
}

- (void)setPort:(NSNumber *)port {
    _port = [port copy];
}

- (NSString *)path {
    return _path;
}

- (void)setPath:(NSString *)path {
    _path = [path copy];
}

- (NSString *)query {
    return _percentEncodedQuery;
}

- (void)setQuery:(NSString *)query {
    [self setPercentEncodedQuery:query];
}

- (NSString *)fragment {
    return _percentEncodedFragment;
}

- (void)setFragment:(NSString *)fragment {
    [self setPercentEncodedFragment:fragment];
}

- (NSString *)percentEncodedQuery {
    return _percentEncodedQuery;
}

- (void)setPercentEncodedQuery:(NSString *)query {
    _percentEncodedQuery = [query copy];
}

- (NSString *)percentEncodedFragment {
    return _percentEncodedFragment;
}

- (void)setPercentEncodedFragment:(NSString *)fragment {
    _percentEncodedFragment = [fragment copy];
}

- (NSArray *)queryItems {
    NSMutableArray *items = [NSMutableArray array];
    if (_percentEncodedQuery.length == 0) {
        return items;
    }
    for (NSString *pair in [_percentEncodedQuery componentsSeparatedByString:@"&"]) {
        NSRange equals = [pair rangeOfString:@"="];
        NSString *name = equals.location == NSNotFound ? pair : [pair substringToIndex:equals.location];
        NSString *value = equals.location == NSNotFound ? nil : [pair substringFromIndex:NSMaxRange(equals)];
        [items addObject:[[NSURLQueryItem alloc] initWithName:name value:value]];
    }
    return items;
}

- (void)setQueryItems:(NSArray *)queryItems {
    NSMutableArray *pairs = [NSMutableArray array];
    for (NSURLQueryItem *item in queryItems) {
        NSString *pair = item.name != nil ? item.name : @"";
        if (item.value != nil) {
            pair = [pair stringByAppendingFormat:@"=%@", item.value];
        }
        [pairs addObject:pair];
    }
    if ([pairs count] == 0) {
        _percentEncodedQuery = nil;
    } else {
        NSMutableString *joined = [NSMutableString string];
        for (NSUInteger index = 0; index < [pairs count]; index++) {
            if (index != 0) {
                [joined appendString:@"&"];
            }
            [joined appendString:pairs[index]];
        }
        _percentEncodedQuery = [joined copy];
    }
}

- (NSString *)string {
    NSMutableString *result = [NSMutableString string];
    if (_scheme.length != 0) {
        [result appendFormat:@"%@:", _scheme];
    }
    if (_host != nil) {
        [result appendString:@"//"];
        if (_user != nil) {
            [result appendString:_user];
            if (_password != nil) {
                [result appendFormat:@":%@", _password];
            }
            [result appendString:@"@"];
        }
        [result appendString:_host];
        if (_port != nil) {
            [result appendFormat:@":%@", [_port stringValue]];
        }
    }
    if (_path != nil) {
        [result appendString:_path];
    }
    if (_percentEncodedQuery != nil) {
        [result appendFormat:@"?%@", _percentEncodedQuery];
    }
    if (_percentEncodedFragment != nil) {
        [result appendFormat:@"#%@", _percentEncodedFragment];
    }
    return result;
}

- (NSURL *)URL {
    return [NSURL URLWithString:[self string]];
}

@end

static void DVXMLSetError(NSError **error, NSString *message) {
    if (error != NULL) {
        *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                   code:4
                               userInfo:@{NSLocalizedDescriptionKey: message}];
    }
}

static void DVXMLSkipWhitespace(NSString *text, NSUInteger *cursor, NSUInteger end) {
    while (*cursor < end && isspace((int)[text characterAtIndex:*cursor])) {
        (*cursor)++;
    }
}

static BOOL DVXMLNameCharacter(unichar c) {
    if (c >= 128) {
        return YES;
    }
    return isalnum((int)c) || c == '_' || c == '-' || c == '.' || c == ':';
}

static NSString *DVXMLParseName(NSString *text, NSUInteger *cursor, NSUInteger end) {
    NSUInteger start = *cursor;
    while (*cursor < end && DVXMLNameCharacter([text characterAtIndex:*cursor])) {
        (*cursor)++;
    }
    if (*cursor == start) {
        return nil;
    }
    return [text substringWithRange:NSMakeRange(start, *cursor - start)];
}

static NSUInteger DVXMLFindString(NSString *text, NSString *needle, NSUInteger start, NSUInteger end) {
    if (start >= end) {
        return NSNotFound;
    }
    NSRange range = [[text substringFromIndex:start] rangeOfString:needle];
    if (range.location == NSNotFound) {
        return NSNotFound;
    }
    NSUInteger result = start + range.location;
    if (result + needle.length > end) {
        return NSNotFound;
    }
    return result;
}

static NSXMLNode *DVXMLAttribute(NSString *name, NSString *value) {
    NSXMLNode *node = [[NSXMLNode alloc] initWithKind:NSXMLAttributeKind];
    [node _setName:name];
    [node _setStringValue:value];
    return node;
}

static NSXMLElement *DVXMLParseElement(NSString *text, NSUInteger *cursor, NSUInteger end, NSError **error) {
    NSUInteger position = *cursor;
    if (position >= end || [text characterAtIndex:position] != '<') {
        DVXMLSetError(error, @"Expected an element.");
        return nil;
    }
    position++;
    NSString *name = DVXMLParseName(text, &position, end);
    if (name == nil) {
        DVXMLSetError(error, @"Expected an element name.");
        return nil;
    }
    NSXMLElement *element = [[NSXMLElement alloc] initWithKind:NSXMLElementKind];
    [element _setName:name];
    BOOL selfClosing = NO;
    for (;;) {
        DVXMLSkipWhitespace(text, &position, end);
        if (position >= end) {
            DVXMLSetError(error, @"Unterminated element.");
            return nil;
        }
        unichar c = [text characterAtIndex:position];
        if (c == '>') {
            position++;
            break;
        }
        if (c == '/' && position + 1 < end && [text characterAtIndex:position + 1] == '>') {
            position += 2;
            selfClosing = YES;
            break;
        }
        NSString *attributeName = DVXMLParseName(text, &position, end);
        if (attributeName == nil) {
            DVXMLSetError(error, @"Expected an attribute name.");
            return nil;
        }
        DVXMLSkipWhitespace(text, &position, end);
        if (position >= end || [text characterAtIndex:position] != '=') {
            DVXMLSetError(error, @"Expected an attribute value.");
            return nil;
        }
        position++;
        DVXMLSkipWhitespace(text, &position, end);
        if (position >= end) {
            DVXMLSetError(error, @"Expected an attribute value.");
            return nil;
        }
        unichar quote = [text characterAtIndex:position];
        if (quote != '"' && quote != '\'') {
            DVXMLSetError(error, @"Expected a quoted attribute value.");
            return nil;
        }
        position++;
        NSUInteger valueStart = position;
        while (position < end && [text characterAtIndex:position] != quote) {
            position++;
        }
        if (position >= end) {
            DVXMLSetError(error, @"Unterminated attribute value.");
            return nil;
        }
        NSString *attributeValue = [text substringWithRange:NSMakeRange(valueStart, position - valueStart)];
        position++;
        [element _addAttribute:DVXMLAttribute(attributeName, attributeValue)];
    }
    if (selfClosing) {
        *cursor = position;
        return element;
    }
    while (position < end) {
        if ([text characterAtIndex:position] != '<') {
            NSUInteger textStart = position;
            while (position < end && [text characterAtIndex:position] != '<') {
                position++;
            }
            NSString *value = [text substringWithRange:NSMakeRange(textStart, position - textStart)];
            if (value.length != 0) {
                NSXMLNode *node = [[NSXMLNode alloc] initWithKind:NSXMLTextKind];
                [node _setStringValue:value];
                [element _addChild:node];
            }
            continue;
        }
        if (position + 1 < end && [text characterAtIndex:position + 1] == '/') {
            position += 2;
            NSString *closingName = DVXMLParseName(text, &position, end);
            DVXMLSkipWhitespace(text, &position, end);
            if (position >= end || [text characterAtIndex:position] != '>') {
                DVXMLSetError(error, @"Unterminated closing element.");
                return nil;
            }
            position++;
            if (closingName == nil || ![closingName isEqualToString:name]) {
                DVXMLSetError(error, @"Mismatched closing element.");
                return nil;
            }
            *cursor = position;
            return element;
        }
        if (position + 3 < end && [[text substringFromIndex:position] hasPrefix:@"<!--"]) {
            NSUInteger marker = DVXMLFindString(text, @"-->", position + 4, end);
            if (marker == NSNotFound) {
                DVXMLSetError(error, @"Unterminated comment.");
                return nil;
            }
            position = marker + 3;
            continue;
        }
        if (position + 1 < end && [text characterAtIndex:position + 1] == '?') {
            NSUInteger marker = DVXMLFindString(text, @"?>", position + 2, end);
            if (marker == NSNotFound) {
                DVXMLSetError(error, @"Unterminated processing instruction.");
                return nil;
            }
            position = marker + 2;
            continue;
        }
        NSXMLElement *child = DVXMLParseElement(text, &position, end, error);
        if (child == nil) {
            return nil;
        }
        [element _addChild:child];
    }
    DVXMLSetError(error, @"Unclosed element.");
    return nil;
}

@implementation NSXMLNode

- (instancetype)initWithKind:(NSXMLNodeKind)kind {
    self = [super init];
    if (self != nil) {
        _kind = kind;
        _children = [NSMutableArray array];
        _attributes = [NSMutableArray array];
    }
    return self;
}

- (void)_setName:(NSString *)name {
    _name = [name copy];
}

- (void)_setStringValue:(NSString *)value {
    _stringValue = [value copy];
}

- (void)_addChild:(NSXMLNode *)node {
    if (node != nil) {
        node->_parent = self;
        [_children addObject:node];
    }
}

- (void)_addAttribute:(NSXMLNode *)node {
    if (node != nil) {
        node->_parent = self;
        [_attributes addObject:node];
    }
}

- (NSXMLNodeKind)kind {
    return _kind;
}

- (NSString *)name {
    return _name;
}

- (NSString *)stringValue {
    return _stringValue;
}

- (NSArray *)children {
    return _children;
}

- (NSXMLNode *)attributeForName:(NSString *)name {
    for (NSXMLNode *attribute in _attributes) {
        if ([attribute.name isEqualToString:name]) {
            return attribute;
        }
    }
    return nil;
}

- (NSArray *)elementsForName:(NSString *)name {
    NSMutableArray *result = [NSMutableArray array];
    for (NSXMLNode *child in _children) {
        if (child.kind == NSXMLElementKind && [child.name isEqualToString:name]) {
            [result addObject:child];
        }
    }
    return result;
}

- (void)detach {
    [(NSMutableArray *)[_parent children] removeObject:self];
    _parent = nil;
}

@end

@implementation NSXMLElement

- (instancetype)initWithName:(NSString *)name {
    self = [self initWithKind:NSXMLElementKind];
    if (self != nil) {
        [self _setName:name];
    }
    return self;
}

@end

@implementation NSXMLDocument

- (instancetype)initWithXMLString:(NSString *)string options:(NSXMLNodeOptions)mask error:(NSError **)error {
    self = [self initWithKind:NSXMLDocumentKind];
    if (self == nil || string == nil) {
        DVXMLSetError(error, @"Expected XML text.");
        return nil;
    }
    NSUInteger position = 0;
    NSUInteger end = string.length;
    for (;;) {
        DVXMLSkipWhitespace(string, &position, end);
        if (position >= end) {
            break;
        }
        NSString *tail = [string substringFromIndex:position];
        if ([tail hasPrefix:@"<?"]) {
            NSUInteger marker = DVXMLFindString(string, @"?>", position + 2, end);
            if (marker == NSNotFound) {
                DVXMLSetError(error, @"Unterminated XML declaration.");
                return nil;
            }
            position = marker + 2;
            continue;
        }
        if ([tail hasPrefix:@"<!--"]) {
            NSUInteger marker = DVXMLFindString(string, @"-->", position + 4, end);
            if (marker == NSNotFound) {
                DVXMLSetError(error, @"Unterminated comment.");
                return nil;
            }
            position = marker + 3;
            continue;
        }
        break;
    }
    if (position >= end) {
        DVXMLSetError(error, @"Expected a root element.");
        return nil;
    }
    NSXMLElement *root = DVXMLParseElement(string, &position, end, error);
    if (root == nil) {
        return nil;
    }
    DVXMLSkipWhitespace(string, &position, end);
    if (position != end) {
        DVXMLSetError(error, @"Unexpected text after the root element.");
        return nil;
    }
    [self _setRootElement:root];
    [self _addChild:root];
    return self;
}

- (void)_setRootElement:(NSXMLElement *)element {
    _rootElement = element;
}

- (NSXMLElement *)rootElement {
    return _rootElement;
}

@end

@implementation NSUndoManager {
    NSMutableArray *_actions;
}

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        _actions = [NSMutableArray array];
    }
    return self;
}

- (void)registerUndoWithTarget:(id)target selector:(SEL)selector object:(id)object {
    if (target == nil || selector == NULL) {
        return;
    }
    id storedObject = object != nil ? object : [NSNull null];
    [_actions addObject:@[target, NSStringFromSelector(selector), storedObject]];
}

- (void)undo {
    NSArray *action = [_actions lastObject];
    if (action == nil) {
        return;
    }
    [_actions removeLastObject];
    id target = action[0];
    SEL selector = NSSelectorFromString(action[1]);
    id object = action[2];
    if (object == [NSNull null]) {
        object = nil;
    }
    if (target != nil && selector != NULL) {
        ((void (*)(id, SEL, id))objc_msgSend)(target, selector, object);
    }
}

@end
