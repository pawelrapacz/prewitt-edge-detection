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

#include "bench.h"

#include <core.h>

#include <mutex>
#include <stdexcept>
#include <string>
#include <string_view>
#include <cstdio>
#include <format>
#include <vector>
#include <filesystem>
#include <unordered_set>
#include <algorithm>
#include <utility>
#include <print>

#include <QImageReader>
#include <QImage>

namespace fs = std::filesystem;

bench::ms_t bench::measureTime(std::function<void()> f) {
    auto start = std::chrono::high_resolution_clock::now();
    f();
    auto end = std::chrono::high_resolution_clock::now();
    return {end - start};
}

void bench::bench(std::string_view path, std::string_view label, uint32_t runs, const threads_array& threads, const bench::workers_array& workers, bench::csv& csv) {
    static std::once_flag once;
    std::call_once(once, QImageReader::setAllocationLimit, 1024); // 1024 MB

    QImage image(path.data());
    image.convertTo(QImage::Format_RGB888);

    if (image.isNull() || image.format() != QImage::Format_RGB888)
        throw std::runtime_error(std::format("Image \"{}\" invalid or not loaded properly: {}", label, path));
    
    const auto width = image.width();
    const auto height = image.height();
    const auto bpl = image.bytesPerLine();
    const auto input = image.constBits();
   
    runs++; // first run is skipped
    progress prog(threads.size() * workers.size() * runs, std::format("bench: {:10}", label));

    for (auto thrd : threads) {
        for (auto& w : workers) {
            for (uint32_t i = 0; i < runs; i++) {
                prog++;

                uint8_t* output;
                auto time = bench::measureTime([&] {
                    output = detectEdgesThreads(width, height, RGB, input, bpl, 1., nullptr, w.worker, thrd);
                });

                if (output == nullptr)
                    throw std::runtime_error("processing failed");

                imageBufferFree(output);

                if (i > 0)
                    csv(w.name, label, width, height, thrd, time);
            }
        }
    }
}

bench::progress::progress(uint32_t max_val, std::string_view text, char fill, uint32_t barlen)
    : val(), max_val(max_val), text(text), bar(barlen, ' '), fill(fill) {
    if (max_val == 0)
        throw std::invalid_argument("max_val has to be 0");

    std::print(stdout, "\x1b[?25l");
}

bench::progress::~progress() {
    std::println("\x1b[?25h");
}

void bench::progress::notify() {
    const auto progress = val * 100 / max_val;
    const auto len = val * bar.size() / max_val;
    std::fill_n(bar.begin(), len, fill);

    if (text.empty())
        std::print("\r[{}] {:>3}%", bar, progress);
    else
        std::print("\r{} [{}] {:>3}%", text, bar, progress);

    std::fflush(stdout);
}

void bench::progress::notify(uint32_t increment) {
    val += increment;
    if (val > max_val)
        val = max_val;
    notify();
}

void bench::progress::operator++() {
    notify(1);
}

void bench::progress::operator++(int) {
    operator++();
}


std::pair<std::vector<fs::path>, fs::path> bench::parse(int argc, char** argv) {
    static const std::unordered_set<std::string_view> ext{".bmp", ".png", ".jpg", ".jpeg"};
    
    if (argc != 3)
        throw std::runtime_error("Arguments missing, use:\nbench [input dir] [output]");
    
    std::vector<fs::path> images;
    fs::path imgdir = argv[1];
    fs::path outfile = argv[2];

    if (!fs::is_directory(imgdir))
        throw std::runtime_error("Directory not found or does not exist: " + imgdir.string());

    if(fs::exists(outfile) && !fs::is_regular_file(outfile))
        throw std::runtime_error("Given path already exists and is not a regular file: " + outfile.string());

    for (auto& entry : fs::directory_iterator(imgdir)) {
        if (
            entry.is_regular_file() &&
            ext.contains(entry.path().extension().string())
        )
            images.push_back(entry.path());       
    }

    if (images.empty())
        throw std::runtime_error("No images were found!");

    return {images, outfile};
}