/*
 * Project: Prewitt edge detection
 * 
 * The Prewitt algorithm detects edges in images by calculating
 * intensity changes in horizontal and vertical directions using
 * two convolution kernels.
 * 
 * 2026/2027 sem. 5
 * Author: Paweł Rapacz
 * 
 * Version: 1.0
 * 
 * Version history:
 * 1.0 - Initial version of the application.
 *      Implemented Prewitt edge detection in C and x86-64 ASM.
 *      Created GUI app and benchmark with core functionality.
 */

#pragma once

#ifdef _WIN32
    #ifdef CIMPL_STATIC
        #define CIMPL_API
    #elif defined(CIMPL_BUILDING)
        #define CIMPL_API __declspec(dllexport)
    #else
        #define CIMPL_API __declspec(dllimport)
    #endif
#else
    #define CIMPL_API __attribute__((visibility("default")))
#endif

#include <core.h>

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

CIMPL_API uint8_t* cDetectEdges(size_t width, size_t height, Format fmt, const uint8_t* input, size_t bytesPerLine, float amount, size_t* outBytesPerLine);

// Standard scalar implementation.
// This implementation uses restrict pointers and is not vectorized.
CIMPL_API int cDetectEdgesWorker(detect_edges_params* params);

// This iplementation uses restrict pointers and is possibly vectorized.
// GCC and Clang vectorize the loop,
// MSVC generated assembly has not been verified.
//
// Uses AVX2 instructions.
CIMPL_API int cDetectEdgesVectorizedWorker(detect_edges_params* params);

// This is the first "naive" scalar iplementation of the prewitt algorithm.
// It is slow compared to others
CIMPL_API int cDetectEdgesNaiveWorker(detect_edges_params* params);

#ifdef __cplusplus
}
#endif