cmake_minimum_required(VERSION 3.22)
project(asura_liquid VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick Qml)

qt_standard_project_setup(REQUIRES 6.5)

find_program(QSB_EXECUTABLE NAMES qsb qsb-qt6 HINTS /usr/lib64/qt6/bin /usr/lib/qt6/bin REQUIRED)

set(GEN_SHADER_DIR "${CMAKE_CURRENT_BINARY_DIR}/shaders")
file(MAKE_DIRECTORY "${GEN_SHADER_DIR}")

set(VERT_QSB "${GEN_SHADER_DIR}/liquid_blob.vert.qsb")
set(FRAG_QSB "${GEN_SHADER_DIR}/liquid_blob.frag.qsb")

add_custom_command(
    OUTPUT "${VERT_QSB}"
    COMMAND "${QSB_EXECUTABLE}" --glsl "100es,120,150" --hlsl 50 --msl 12 -o "${VERT_QSB}" "${CMAKE_CURRENT_SOURCE_DIR}/shaders/liquid_blob.vert"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/liquid_blob.vert"
    COMMENT "Compiling liquid_blob.vert -> .qsb"
)

add_custom_command(
    OUTPUT "${FRAG_QSB}"
    COMMAND "${QSB_EXECUTABLE}" --glsl "100es,120,150" --hlsl 50 --msl 12 -o "${FRAG_QSB}" "${CMAKE_CURRENT_SOURCE_DIR}/shaders/liquid_blob.frag"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/liquid_blob.frag"
    COMMENT "Compiling liquid_blob.frag -> .qsb"
)

# Core pure-C++ geometry & spring math library (also linked by unit tests)
add_library(asura_liquid_core STATIC
    src/popoutlayout.cpp
    src/popoutlayout.hpp
    src/springtensor.hpp
)
target_link_libraries(asura_liquid_core PUBLIC Qt6::Core Qt6::Gui Qt6::Qml)
target_include_directories(asura_liquid_core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src)
set_target_properties(asura_liquid_core PROPERTIES POSITION_INDEPENDENT_CODE ON)

qt_add_qml_module(asura_liquid
    URI Asura.Liquid
    VERSION 1.0
    RESOURCE_PREFIX /
    SOURCES
        src/popoutlayout.hpp
        src/popoutlayout.cpp
        src/liquidmaterial.hpp
        src/liquidmaterial.cpp
        src/liquidsurfaceitem.hpp
        src/liquidsurfaceitem.cpp
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/Asura/Liquid
)

target_link_libraries(asura_liquid
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Quick
        Qt6::Qml
)
target_include_directories(asura_liquid PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
set_target_properties(asura_liquidplugin PROPERTIES
    BUILD_RPATH "$ORIGIN"
    INSTALL_RPATH "$ORIGIN"
)

qt_add_resources(asura_liquid "asura_liquid_shaders"
    PREFIX "/shaders"
    BASE "${GEN_SHADER_DIR}"
    FILES
        "${VERT_QSB}"
        "${FRAG_QSB}"
)

enable_testing()
add_executable(test_asura_liquid tests/test_asura_liquid.cpp)
target_link_libraries(test_asura_liquid PRIVATE asura_liquid_core Qt6::Core Qt6::Gui)
add_test(NAME test_asura_liquid COMMAND test_asura_liquid)
