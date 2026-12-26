cmake_minimum_required(VERSION 3.14)
project(LogosPalaceUiPlugin LANGUAGES CXX)

if(NOT DEFINED ENV{LOGOS_MODULE_BUILDER_ROOT})
    message(FATAL_ERROR "Set LOGOS_MODULE_BUILDER_ROOT to build Logos Palace UI")
endif()
include($ENV{LOGOS_MODULE_BUILDER_ROOT}/cmake/LogosModule.cmake)

file(READ "${CMAKE_CURRENT_SOURCE_DIR}/metadata.json" METADATA_JSON)
string(JSON MODULE_NAME GET ${METADATA_JSON} name)

if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    find_package(Qt6 REQUIRED COMPONENTS DBus)
    set(PALACE_DIRECT_LIBRARIES Qt6::DBus)
elseif(APPLE)
    find_library(CORE_FOUNDATION CoreFoundation REQUIRED)
    find_library(CORE_SERVICES CoreServices REQUIRED)
    set(PALACE_DIRECT_LIBRARIES ${CORE_FOUNDATION} ${CORE_SERVICES})
elseif(WIN32)
    set(PALACE_DIRECT_LIBRARIES shell32)
endif()

logos_module(
    NAME ${MODULE_NAME}
    REP_FILE src/logos_palace_ui.rep
    SOURCES
        src/logos_palace_ui_backend.h
        src/logos_palace_ui_backend.cpp
    INCLUDE_DIRS src
    LINK_LIBRARIES ${PALACE_DIRECT_LIBRARIES}
)
