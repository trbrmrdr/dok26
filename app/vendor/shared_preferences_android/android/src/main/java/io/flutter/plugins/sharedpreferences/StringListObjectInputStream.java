// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.sharedpreferences;

import java.io.IOException;
import java.io.InputStream;
import java.io.ObjectInputStream;
import java.io.ObjectStreamClass;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

/**
 * ObjectInputStream that only allows string lists, to prevent injected prefs from instantiating
 * arbitrary objects.
 */
class StringListObjectInputStream extends ObjectInputStream {
  private static final Set<String> ALLOW_LIST =
      new HashSet<>(
          Arrays.asList(
              "java.util.Arrays$ArrayList",
              "java.util.ArrayList",
              "java.lang.String",
              "[Ljava.lang.String;"));

  StringListObjectInputStream(InputStream input) throws IOException {
    super(input);
  }

  @Override
  protected Class<?> resolveClass(ObjectStreamClass desc)
      throws IOException, ClassNotFoundException {
    if (desc != null && !ALLOW_LIST.contains(desc.getName())) {
      throw new ClassNotFoundException(desc.getName());
    }
    return super.resolveClass(desc);
  }
}
