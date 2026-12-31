# SPDX-License-Identifier: MIT
find_package(BISON REQUIRED)
find_package(FLEX REQUIRED)
bison_target(kparser parser.y "${CMAKE_CURRENT_BINARY_DIR}/parser.tab.c"
    DEFINES_FILE "${CMAKE_CURRENT_BINARY_DIR}/parser.tab.h" COMPILE_FLAGS "-t")
flex_target(klexer lexer.l "${CMAKE_CURRENT_BINARY_DIR}/lexer.lex.c")
add_flex_bison_dependency(klexer kparser)
add_executable(mconf_guest confdata.c expr.c mconf.c menu.c mnconf-common.c
    preprocess.c symbol.c util.c lxdialog/checklist.c lxdialog/inputbox.c
    lxdialog/menubox.c lxdialog/textbox.c lxdialog/util.c lxdialog/yesno.c
    ${BISON_kparser_OUTPUTS} ${FLEX_klexer_OUTPUTS})
set_target_properties(mconf_guest PROPERTIES OUTPUT_NAME mconf.exe)
target_include_directories(mconf_guest PRIVATE . "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_options(mconf_guest PRIVATE -Os -U_MSC_VER)
target_compile_definitions(mconf_guest PRIVATE _GNU_SOURCE KEY_RESIZE=0632)
target_link_libraries(mconf_guest PRIVATE EFI64DOS::ncurses)
add_dependencies(mconf_guest host-tcc)
target_sources(mconf_guest PRIVATE "${EFI64DOS_WORKSPACE}/gnu/gnulib/src/pipes.c")
