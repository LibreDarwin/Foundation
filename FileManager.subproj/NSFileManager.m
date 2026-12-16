/*
 * Copyright (C) 2026, PureDarwin Project.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSFileManager.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSData.h>
#import <Foundation/NSDate.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSNumber.h>
#import <Foundation/NSPathUtilities.h>
#import <Foundation/NSString.h>
#import <Foundation/NSURL.h>
#include <CoreFoundation/CFString.h>
#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <unistd.h>

NSString *const NSFileSize = @"NSFileSize";
NSString *const NSFileType = @"NSFileType";
NSString *const NSFileTypeRegular = @"NSFileTypeRegular";
NSString *const NSFileTypeDirectory = @"NSFileTypeDirectory";
NSString *const NSFileTypeSymbolicLink = @"NSFileTypeSymbolicLink";
NSString *const NSFileTypeUnknown = @"NSFileTypeUnknown";
NSString *const NSFileModificationDate = @"NSFileModificationDate";
NSString *const NSFileCreationDate = @"NSFileCreationDate";
NSString *const NSFilePosixPermissions = @"NSFilePosixPermissions";
NSString *const NSFileOwnerAccountID = @"NSFileOwnerAccountID";
NSString *const NSFileGroupOwnerAccountID = @"NSFileGroupOwnerAccountID";

/* Paths cross into POSIX as UTF-8; PATH_MAX-bounded so nothing here allocates. */
static BOOL _fsPath(NSString *path, char *buffer, size_t size) {
    if (path == nil) {
        return NO;
    }
    return CFStringGetCString((CFStringRef)path, buffer, (CFIndex)size,
                              kCFStringEncodingUTF8) ? YES : NO;
}

static NSString *_string(const char *cString) {
    return (NSString *)CFStringCreateWithCString(kCFAllocatorDefault, cString,
                                                 kCFStringEncodingUTF8);
}

static void _setPOSIXError(NSError **error) {
    if (error != NULL) {
        *error = [NSError errorWithDomain:@"NSPOSIXErrorDomain" code:errno];
    }
}

@implementation NSFileManager

+ (NSFileManager *)defaultManager {
    static NSFileManager *shared = nil;
    if (shared == nil) {
        shared = [[self alloc] init];
    }
    return shared;
}

- (NSString *)stringWithFileSystemRepresentation:(const char *)str length:(NSUInteger)len {
    if (str == NULL || len > (NSUInteger)NSIntegerMax) {
        return nil;
    }
    CFStringRef result = CFStringCreateWithBytes(kCFAllocatorDefault,
        (const UInt8 *)str, (CFIndex)len, kCFStringEncodingUTF8, false);
    return result == NULL ? nil : [(NSString *)result autorelease];
}

- (BOOL)fileExistsAtPath:(NSString *)path {
    return [self fileExistsAtPath:path isDirectory:NULL];
}

- (BOOL)fileExistsAtPath:(NSString *)path isDirectory:(BOOL *)isDirectory {
    char buffer[PATH_MAX];
    struct stat info;

    if (!_fsPath(path, buffer, sizeof(buffer)) || stat(buffer, &info) != 0) {
        return NO;
    }
    if (isDirectory != NULL) {
        *isDirectory = S_ISDIR(info.st_mode) ? YES : NO;
    }
    return YES;
}

- (BOOL)isReadableFileAtPath:(NSString *)path {
    char buffer[PATH_MAX];
    return _fsPath(path, buffer, sizeof(buffer)) && access(buffer, R_OK) == 0;
}

- (BOOL)isWritableFileAtPath:(NSString *)path {
    char buffer[PATH_MAX];
    return _fsPath(path, buffer, sizeof(buffer)) && access(buffer, W_OK) == 0;
}

- (BOOL)isExecutableFileAtPath:(NSString *)path {
    char buffer[PATH_MAX];
    return _fsPath(path, buffer, sizeof(buffer)) && access(buffer, X_OK) == 0;
}

- (NSArray<NSString *> *)contentsOfDirectoryAtPath:(NSString *)path error:(NSError **)error {
    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        _setPOSIXError(error);
        return nil;
    }

    DIR *dir = opendir(buffer);
    if (dir == NULL) {
        _setPOSIXError(error);
        return nil;
    }

    NSMutableArray<NSString *> *entries = [NSMutableArray arrayWithCapacity:0];
    struct dirent *entry;
    while ((entry = readdir(dir)) != NULL) {
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0) {
            continue;
        }
        [entries addObject:_string(entry->d_name)];
    }
    closedir(dir);

    return entries;
}

- (NSDictionary *)attributesOfItemAtPath:(NSString *)path error:(NSError **)error {
    char buffer[PATH_MAX];
    struct stat info;

    if (!_fsPath(path, buffer, sizeof(buffer)) || lstat(buffer, &info) != 0) {
        _setPOSIXError(error);
        return nil;
    }

    NSString *type = NSFileTypeUnknown;
    if (S_ISREG(info.st_mode)) {
        type = NSFileTypeRegular;
    } else if (S_ISDIR(info.st_mode)) {
        type = NSFileTypeDirectory;
    } else if (S_ISLNK(info.st_mode)) {
        type = NSFileTypeSymbolicLink;
    }

    NSMutableDictionary *attributes = [NSMutableDictionary dictionaryWithCapacity:2];
    [attributes setObject:[NSNumber numberWithUnsignedLongLong:(unsigned long long)info.st_size]
                   forKey:NSFileSize];
    [attributes setObject:type forKey:NSFileType];
    [attributes setObject:[NSNumber numberWithUnsignedLong:(unsigned long)(info.st_mode & 07777)]
                   forKey:NSFilePosixPermissions];
    [attributes setObject:[NSNumber numberWithUnsignedLong:(unsigned long)info.st_uid]
                   forKey:NSFileOwnerAccountID];
    [attributes setObject:[NSNumber numberWithUnsignedLong:(unsigned long)info.st_gid]
                   forKey:NSFileGroupOwnerAccountID];
    return attributes;
}

- (BOOL)setAttributes:(NSDictionary *)attributes
          ofItemAtPath:(NSString *)path
                 error:(NSError **)error {
    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        _setPOSIXError(error);
        return NO;
    }

    id permissions = [attributes objectForKey:NSFilePosixPermissions];
    if (permissions != nil) {
        if (chmod(buffer, (mode_t)([permissions unsignedLongValue] & 07777)) != 0) {
            _setPOSIXError(error);
            return NO;
        }
    }

    id owner = [attributes objectForKey:NSFileOwnerAccountID];
    id group = [attributes objectForKey:NSFileGroupOwnerAccountID];
    if (owner != nil || group != nil) {
        uid_t uid = owner != nil ? (uid_t)[owner unsignedLongValue] : (uid_t)-1;
        gid_t gid = group != nil ? (gid_t)[group unsignedLongValue] : (gid_t)-1;
        if (chown(buffer, uid, gid) != 0) {
            _setPOSIXError(error);
            return NO;
        }
    }

    id modificationDate = [attributes objectForKey:NSFileModificationDate];
    if (modificationDate != nil) {
        struct timeval times[2];
        long seconds = (long)[modificationDate timeIntervalSince1970];
        times[0].tv_sec = seconds;
        times[0].tv_usec = 0;
        times[1] = times[0];
        if (utimes(buffer, times) != 0) {
            _setPOSIXError(error);
            return NO;
        }
    }

    return YES;
}

- (NSData *)contentsAtPath:(NSString *)path {
    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        return nil;
    }

    FILE *file = fopen(buffer, "rb");
    if (file == NULL) {
        return nil;
    }

    CFMutableDataRef data = CFDataCreateMutable(kCFAllocatorDefault, 0);
    unsigned char chunk[65536];
    size_t got;
    while ((got = fread(chunk, 1, sizeof(chunk), file)) > 0) {
        CFDataAppendBytes(data, chunk, (CFIndex)got);
    }
    fclose(file);

    return (NSData *)data;
}

- (BOOL)createFileAtPath:(NSString *)path
                contents:(NSData *)contents
              attributes:(NSDictionary *)attributes {
    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        return NO;
    }

    FILE *file = fopen(buffer, "wb");
    if (file == NULL) {
        return NO;
    }

    BOOL ok = YES;
    NSUInteger length = [contents length];
    if (length > 0) {
        ok = fwrite([contents bytes], 1, length, file) == length;
    }
    fclose(file);

    return ok;
}

- (BOOL)createDirectoryAtPath:(NSString *)path
  withIntermediateDirectories:(BOOL)createIntermediates
                   attributes:(NSDictionary *)attributes
                        error:(NSError **)error {
    if (createIntermediates) {
        NSString *parent = [path stringByDeletingLastPathComponent];
        if ([parent length] > 0 && ![self fileExistsAtPath:parent]) {
            if (![self createDirectoryAtPath:parent
                 withIntermediateDirectories:YES
                                  attributes:attributes
                                       error:error]) {
                return NO;
            }
        }
    }

    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        _setPOSIXError(error);
        return NO;
    }

    if (mkdir(buffer, 0777) != 0) {
        if (createIntermediates && errno == EEXIST) {
            return YES;
        }
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (BOOL)createDirectoryAtURL:(NSURL *)url
withIntermediateDirectories:(BOOL)createIntermediates
                  attributes:(NSDictionary *)attributes
                       error:(NSError **)error {
    if (url == nil) {
        if (error != NULL) {
            *error = nil;
        }
        return NO;
    }
    return [self createDirectoryAtPath:[url path]
          withIntermediateDirectories:createIntermediates
                           attributes:attributes
                                error:error];
}

- (BOOL)createSymbolicLinkAtURL:(NSURL *)url
             withDestinationURL:(NSURL *)destinationURL
                          error:(NSError **)error {
    char path[PATH_MAX];
    char destination[PATH_MAX];

    if (url == nil || destinationURL == nil ||
        !_fsPath([url path], path, sizeof(path)) ||
        !_fsPath([destinationURL path], destination, sizeof(destination))) {
        if (error != NULL) {
            *error = nil;
        }
        return NO;
    }
    if (symlink(destination, path) != 0) {
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (BOOL)copyItemAtPath:(NSString *)sourcePath
                 toPath:(NSString *)destinationPath
                  error:(NSError **)error {
    char source[PATH_MAX];
    char destination[PATH_MAX];
    struct stat info;

    if (!_fsPath(sourcePath, source, sizeof(source)) ||
        !_fsPath(destinationPath, destination, sizeof(destination)) ||
        lstat(source, &info) != 0) {
        _setPOSIXError(error);
        return NO;
    }

    if (S_ISDIR(info.st_mode)) {
        if (mkdir(destination, info.st_mode & 07777) != 0) {
            _setPOSIXError(error);
            return NO;
        }
        NSArray<NSString *> *entries = [self contentsOfDirectoryAtPath:sourcePath error:error];
        if (entries == nil) {
            return NO;
        }
        NSUInteger count = [entries count];
        for (NSUInteger i = 0; i < count; i++) {
            NSString *name = [entries objectAtIndex:i];
            NSString *from = [sourcePath stringByAppendingPathComponent:name];
            NSString *to = [destinationPath stringByAppendingPathComponent:name];
            if (![self copyItemAtPath:from toPath:to error:error]) {
                return NO;
            }
        }
        return YES;
    }

    if (S_ISLNK(info.st_mode)) {
        char target[PATH_MAX];
        ssize_t length = readlink(source, target, sizeof(target) - 1);
        if (length < 0) {
            _setPOSIXError(error);
            return NO;
        }
        target[length] = '\0';
        if (symlink(target, destination) != 0) {
            _setPOSIXError(error);
            return NO;
        }
        return YES;
    }

    FILE *input = fopen(source, "rb");
    if (input == NULL) {
        _setPOSIXError(error);
        return NO;
    }
    int output = open(destination, O_WRONLY | O_CREAT | O_TRUNC, info.st_mode & 07777);
    if (output < 0) {
        fclose(input);
        _setPOSIXError(error);
        return NO;
    }
    unsigned char buffer[65536];
    size_t got;
    BOOL ok = YES;
    while ((got = fread(buffer, 1, sizeof(buffer), input)) > 0) {
        size_t offset = 0;
        while (offset < got) {
            ssize_t written = write(output, buffer + offset, got - offset);
            if (written < 0) {
                ok = NO;
                break;
            }
            offset += (size_t)written;
        }
        if (!ok) {
            break;
        }
    }
    if (ferror(input)) {
        ok = NO;
    }
    fclose(input);
    if (close(output) != 0) {
        ok = NO;
    }
    if (!ok) {
        _setPOSIXError(error);
        unlink(destination);
        return NO;
    }
    return YES;
}

- (BOOL)moveItemAtPath:(NSString *)sourcePath
                 toPath:(NSString *)destinationPath
                  error:(NSError **)error {
    char source[PATH_MAX];
    char destination[PATH_MAX];
    if (!_fsPath(sourcePath, source, sizeof(source)) ||
        !_fsPath(destinationPath, destination, sizeof(destination))) {
        _setPOSIXError(error);
        return NO;
    }
    if (rename(source, destination) != 0) {
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (BOOL)linkItemAtPath:(NSString *)sourcePath
                toPath:(NSString *)destinationPath
                 error:(NSError **)error {
    char source[PATH_MAX];
    char destination[PATH_MAX];
    if (!_fsPath(sourcePath, source, sizeof(source)) ||
        !_fsPath(destinationPath, destination, sizeof(destination))) {
        _setPOSIXError(error);
        return NO;
    }
    if (link(source, destination) != 0) {
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (BOOL)createSymbolicLinkAtPath:(NSString *)path
             withDestinationPath:(NSString *)destinationPath
                           error:(NSError **)error {
    char linkPath[PATH_MAX];
    char destination[PATH_MAX];
    if (!_fsPath(path, linkPath, sizeof(linkPath)) ||
        !_fsPath(destinationPath, destination, sizeof(destination))) {
        _setPOSIXError(error);
        return NO;
    }
    if (symlink(destination, linkPath) != 0) {
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (BOOL)removeItemAtPath:(NSString *)path error:(NSError **)error {
    char buffer[PATH_MAX];
    if (!_fsPath(path, buffer, sizeof(buffer))) {
        _setPOSIXError(error);
        return NO;
    }

    struct stat info;
    if (lstat(buffer, &info) != 0) {
        _setPOSIXError(error);
        return NO;
    }

    if (S_ISDIR(info.st_mode)) {
        NSArray<NSString *> *entries = [self contentsOfDirectoryAtPath:path error:error];
        NSUInteger count = [entries count];
        for (NSUInteger i = 0; i < count; i++) {
            NSString *child = [path stringByAppendingPathComponent:[entries objectAtIndex:i]];
            if (![self removeItemAtPath:child error:error]) {
                return NO;
            }
        }
        if (rmdir(buffer) != 0) {
            _setPOSIXError(error);
            return NO;
        }
        return YES;
    }

    if (unlink(buffer) != 0) {
        _setPOSIXError(error);
        return NO;
    }
    return YES;
}

- (NSString *)currentDirectoryPath {
    char buffer[PATH_MAX];
    if (getcwd(buffer, sizeof(buffer)) == NULL) {
        return nil;
    }
    return _string(buffer);
}

- (BOOL)changeCurrentDirectoryPath:(NSString *)path {
    char buffer[PATH_MAX];
    return _fsPath(path, buffer, sizeof(buffer)) && chdir(buffer) == 0;
}

@end
