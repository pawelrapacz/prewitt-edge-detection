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

#include "cimpl.h"

#include <core.h>

#include <stddef.h>
#include <stdint.h>
#include <math.h>

#ifndef WORKER_NAME
    #error "WORKER_NAME has to be defined at compile time."
#endif

#ifdef CIMPL_DISABLE_VECTORIZATION
    // ensure that loop is not vectorized
    // it is also controlled by compiler flags
    #if defined(__clang__)
        #define DISABLE_VECTORIZATION _Pragma("clang loop vectorize(disable)")
    #elif defined(_MSC_VER)
        #define DISABLE_VECTORIZATION _Pragma("loop(no_vector)")
    #elif defined(__GNUC__)
        #define DISABLE_VECTORIZATION _Pragma("GCC novector")
    #else
        #error "Unsupported compiler."
    #endif
#else
    #define DISABLE_VECTORIZATION
#endif


// This is  the implementation for cDetectEdgesWorker and cDetectEdgesVectorizedWorker.
// The difference of these two functions boils down to compiler flags (see ./CMakeLists.txt).
int WORKER_NAME(detect_edges_params* p) {
    if (p->input == NULL)
        return CORE_WORKER_FAIL;

    if (p->output == NULL)
        return CORE_WORKER_FAIL;

    if (p->width * p->height == 0)
        return CORE_WORKER_FAIL;
    
    const float amount = p->amount;
    const size_t shift = p->inBytesPerLine;
    const size_t out_shift = p->outBytesPerLine;
    
    const size_t ch = p->fmt; // channels
    const size_t endRow = (p->width - 1) * ch;
    
    const size_t start = p->start;
    const size_t end = p->end;

    DISABLE_VECTORIZATION
    for (size_t j = start; j < end; j++) {
        // top row ptr
        const uint8_t* restrict  top = p->input + shift * (j - 1);
        // center row ptr
        const uint8_t* restrict cnt = p->input + shift * j;
        // bottom row ptr
        const uint8_t* restrict bot = p->input + shift * (j + 1);
        uint8_t* restrict out = p->output + out_shift * j;

        DISABLE_VECTORIZATION
        for (size_t i = ch; i < endRow; i++) {
            uint8_t tl = top[i - ch];
            uint8_t tc = top[i];
            uint8_t tr = top[i + ch];

            uint8_t cl = cnt[i - ch];
            uint8_t cr = cnt[i + ch];

            uint8_t bl = bot[i - ch];
            uint8_t bc = bot[i];
            uint8_t br = bot[i + ch];

            int32_t gy = tl + tc + tr - bl - bc - br;
            int32_t gx = tl + cl + bl - tr - cr - br;

            int32_t magnitude = sqrtf(gx * gx + gy * gy) * amount;

            if (magnitude > 255)
                magnitude = 255;

            out[i] = magnitude;
        }
    }

    return CORE_WORKER_SUCCESS;
}
