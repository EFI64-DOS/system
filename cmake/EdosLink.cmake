# SPDX-License-Identifier: MIT
# Clang produces MS x64 COFF objects. edos-tcc resolves their references and
# writes the final EDOS header, payload and relocation table directly.
set(CMAKE_LINKER "${EFI64DOS_EDOS_LINKER}")
set(CMAKE_C_LINK_EXECUTABLE
    "<CMAKE_LINKER> <LINK_FLAGS> <OBJECTS> <LINK_LIBRARIES> -o <TARGET>")

# Generic defaults to static-only. Native EDOS libraries carry their own
# import/export trailer and do not use ELF sonames, RPATH or import archives.
set_property(GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS TRUE)
set(CMAKE_SHARED_LIBRARY_PREFIX "lib")
set(CMAKE_SHARED_LIBRARY_SUFFIX ".dynll")
set(CMAKE_SHARED_MODULE_PREFIX "lib")
set(CMAKE_SHARED_MODULE_SUFFIX ".dynll")
set(CMAKE_C_CREATE_SHARED_LIBRARY
    "<CMAKE_LINKER> -shared <LINK_FLAGS> <OBJECTS> <LINK_LIBRARIES> -o <TARGET>")
set(CMAKE_C_CREATE_SHARED_MODULE "${CMAKE_C_CREATE_SHARED_LIBRARY}")
set(CMAKE_SHARED_LIBRARY_RUNTIME_C_FLAG "")
set(CMAKE_SHARED_LIBRARY_SONAME_C_FLAG "")
