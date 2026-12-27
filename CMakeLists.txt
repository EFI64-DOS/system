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
set(components shared boot newlib curses kernel emu2 zlib avian)
if(BUILD_BUNDLED_APPS)
    list(APPEND components test doom quake)
endif()
list(APPEND components legacy)
foreach(component IN LISTS components)
    add_subdirectory("${EFI64DOS_WORKSPACE}/${component}" "${component}")
endforeach()

include(cmake/InstallSDK.cmake)
