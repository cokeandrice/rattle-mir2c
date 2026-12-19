cmake_minimum_required(VERSION 3.22.1)
project(mir2c LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)
add_compile_options(-Wall -Wextra -Werror)

set(GEO_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../fixed_geo")
add_library(fixed_geo SHARED "${GEO_DIR}/generated/fixed_geo.c")
target_include_directories(fixed_geo PUBLIC "${GEO_DIR}" "${GEO_DIR}/generated")

add_library(mir2c_jni SHARED src/main/jni/bridge.c)
set_target_properties(mir2c_jni PROPERTIES C_VISIBILITY_PRESET hidden)
target_link_libraries(mir2c_jni PRIVATE fixed_geo)
