# SPDX-License-Identifier: MIT
include(CMakePackageConfigHelpers)
set(SDK_CMAKE_DIR lib/cmake/efi64dos)
configure_package_config_file(cmake/efi64dosConfig.cmake.in
    "${PROJECT_BINARY_DIR}/efi64dosConfig.cmake" INSTALL_DESTINATION "${SDK_CMAKE_DIR}")
install(EXPORT efi64dosTargets NAMESPACE EFI64DOS:: DESTINATION "${SDK_CMAKE_DIR}")
install(FILES "${PROJECT_BINARY_DIR}/efi64dosConfig.cmake" cmake/efi64dos-toolchain.cmake cmake/Dependencies.cmake cmake/EdosLink.cmake
    "${EFI64DOS_WORKSPACE}/gnu/gcc/efi64dos-gcc.cmake"
    DESTINATION "${SDK_CMAKE_DIR}")
install(FILES LICENSE.MIT DESTINATION share/doc/efi64dos RENAME LICENSE)
install(FILES LICENSE.MIT SDK-LICENSE.md THIRD_PARTY.md NATIVE_C.md DESTINATION share/doc/efi64dos)
install(FILES LICENSE.GPL-2.0 LICENSE.GPL-3.0 DESTINATION share/doc/efi64dos)
install(DIRECTORY licenses/ DESTINATION share/doc/efi64dos/licenses)
install(PROGRAMS "${EFI64DOS_EDOS_LINKER}" "${EFI64DOS_WORKSPACE}/gnu/gcc/edos-gcc" DESTINATION bin)
install(FILES "${EFI64DOS_WORKSPACE}/shared/include/edos.h"
    "${EFI64DOS_WORKSPACE}/kernel/common/include/console_glyphs.h" DESTINATION include)
