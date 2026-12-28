cmake_minimum_required(VERSION 4.4)
project(EFI64_DOS C CXX ASM)

if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "/usr/local/efi64dos-sdk" CACHE PATH "EFI64-DOS SDK prefix" FORCE)
endif()
option(BUILD_BUNDLED_APPS "Build native examples and game ports" ON)

include(cmake/Platform.cmake)
include(cmake/Dependencies.cmake)

# Each component is a sibling checkout with its own build directory.
get_filename_component(EFI64DOS_WORKSPACE "${CMAKE_CURRENT_SOURCE_DIR}/.." ABSOLUTE)
foreach(component shared boot newlib curses kernel installer net lwip emu2 zlib avian tinycc)
    add_subdirectory("${EFI64DOS_WORKSPACE}/${component}" "${component}")
endforeach()

# Only switch linker after defining the firmware and kernel targets.
set(EFI64DOS_EDOS_LINKER "${CMAKE_BINARY_DIR}/tinycc/edos-tcc")
include(cmake/EdosLink.cmake)
foreach(tool dmesg login passwd su)
    string(TOUPPER "${tool}" name)
    add_executable(${name}.EXE utils/${tool}.c)
    target_link_libraries(${name}.EXE PRIVATE EFI64DOS::runtime)
    add_dependencies(${name}.EXE host-tcc)
endforeach()
add_subdirectory("${EFI64DOS_WORKSPACE}/busybox" busybox)
add_subdirectory("${EFI64DOS_WORKSPACE}/installer/launcher" setup)
if(BUILD_BUNDLED_APPS)
    foreach(component test doom quake nano)
        add_subdirectory("${EFI64DOS_WORKSPACE}/${component}" "${component}")
    endforeach()
    foreach(app HELLO SKETCH CURSES DOOM QUAKE NANO)
        add_dependencies(${app}.EXE host-tcc)
    endforeach()
endif()
add_subdirectory("${EFI64DOS_WORKSPACE}/legacy" legacy)

include(cmake/InstallSDK.cmake)
