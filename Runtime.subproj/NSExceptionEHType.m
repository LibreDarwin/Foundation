/*
 * Copyright (C) 2026, LibreDarwin.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

#import <Foundation/NSException.h>

/* Force a strong EH type symbol so typed @catch(NSException*) in linked
 * binaries binds to this Foundation class image. */
extern void *NSExceptionEHTypeSymbol __asm("_OBJC_EHTYPE_$_NSException");
__attribute__((used, visibility("default")))
void *NSExceptionEHTypeAnchor = &NSExceptionEHTypeSymbol;
