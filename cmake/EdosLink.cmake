# Clang produces MS x64 COFF objects. edos-tcc resolves their references and
# writes the final EDOS header, payload and relocation table directly.
set(CMAKE_LINKER "${EFI64DOS_EDOS_LINKER}")
set(CMAKE_C_LINK_EXECUTABLE
    "<CMAKE_LINKER> <LINK_FLAGS> <OBJECTS> <LINK_LIBRARIES> -o <TARGET>")
