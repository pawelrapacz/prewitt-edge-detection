add_library(cimpl_common_cfg INTERFACE)
target_include_directories(cimpl_common_cfg INTERFACE
    ${CMAKE_CURRENT_SOURCE_DIR}
)
target_link_libraries(cimpl_common_cfg INTERFACE core)


# Scalar version with vectorization disabled
set(WORKER_NAME cDetectEdgesWorker)

add_library(cimpl_scalar OBJECT 
    cimpl_worker.c
)
target_link_libraries(cimpl_scalar PUBLIC cimpl_common_cfg)

target_compile_definitions(cimpl_scalar PRIVATE
    CIMPL_BUILDING
    CIMPL_DISABLE_VECTORIZATION
    WORKER_NAME=${WORKER_NAME}
)

target_compile_options(cimpl_scalar PRIVATE
    $<$<C_COMPILER_ID:GNU>:
        -fno-tree-vectorize
    >
    $<$<C_COMPILER_ID:Clang>:
        -fno-vectorize
    >
    $<$<C_COMPILER_ID:MSVC>:
        /Qvec-report:2
    >
)


# Vectorized version of cDetectEdges with AVX2 instructions
set(WORKER_NAME cDetectEdgesVectorizedWorker)

add_library(cimpl_vectorized OBJECT 
    cimpl_worker.c
)
target_link_libraries(cimpl_vectorized PUBLIC cimpl_common_cfg)

target_compile_definitions(cimpl_vectorized PRIVATE
    CIMPL_BUILDING
    WORKER_NAME=${WORKER_NAME}
)

target_compile_options(cimpl_vectorized PRIVATE
    $<$<C_COMPILER_ID:GNU>:
        -mavx2
        -ftree-vectorize
        -fno-math-errno
        -fopt-info-vec-optimized
    >
    $<$<C_COMPILER_ID:Clang>:
        -mavx2
        -fvectorize
        -Rpass=loop-vectorize
    >
    $<$<C_COMPILER_ID:MSVC>:
        /arch:AVX2
        /Qvec-report:2
    >
)


# This library combines the two generated versions of scalar and vectorized implementations
add_library(cimpl SHARED
    cimpl.h
    cimpl.c
    $<TARGET_OBJECTS:cimpl_scalar>
    $<TARGET_OBJECTS:cimpl_vectorized>
)
target_link_libraries(cimpl PUBLIC cimpl_common_cfg)
target_compile_definitions(cimpl PRIVATE
    CIMPL_BUILDING
)

unset(WORKER_NAME)