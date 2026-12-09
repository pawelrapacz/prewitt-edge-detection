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
    #ifdef CORE_STATIC
        #define CORE_API
    #elif defined(CORE_BUILDING)
        #define CORE_API __declspec(dllexport)
    #else
        #define CORE_API __declspec(dllimport)
    #endif
#else
    #define CORE_API __attribute__((visibility("default")))
#endif

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

#define CORE_WORKER_SUCCESS  0
#define CORE_WORKER_FAIL    -1

#ifdef _MSC_VER
    typedef uint32_t Format;

    enum {
        GRAY    = 1,
        RGB     = 3
    };
#else
    typedef enum : uint32_t {
        GRAY    = 1,
        RGB     = 3
    } Format;
#endif

typedef struct {            // offset
    const uint8_t* input;   //  0
    uint8_t* output;        //  8
    size_t inBytesPerLine;  // 16
    size_t outBytesPerLine; // 24
    size_t width;           // 32
    size_t height;          // 40
    size_t start;           // 48
    size_t end;             // 56
    float amount;           // 64
    Format fmt;             // 68
} detect_edges_params;

typedef int (*detect_edges_worker)(detect_edges_params*);

CORE_API bool hasAVX2Support();

CORE_API uint8_t* imageBufferAlloc(size_t width, size_t height, Format fmt, size_t* bytesPerLine);

CORE_API uint8_t* alignedImageBufferAlloc(size_t width, size_t height, Format fmt, size_t dataAlign, size_t addrAlign, size_t* bytesPerLine);

CORE_API void imageBufferFree(void* ptr);

CORE_API uint8_t* detectEdges(size_t width, size_t height, Format fmt, const uint8_t* input, size_t bytesPerLine, float amount, size_t* outBytesPerLine, detect_edges_worker worker);

CORE_API uint8_t* detectEdgesThreads(size_t width, size_t height, Format fmt, const uint8_t* input, size_t bytesPerLine, float amount, size_t* outBytesPerLine, detect_edges_worker worker, uint32_t threads);

#ifdef __cplusplus
}
#endif
