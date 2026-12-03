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

#include "ThreadsSpinBox.h"

#include <QSpinBox>

ThreadsSpinBox::ThreadsSpinBox(QWidget *parent)
    : QSpinBox(parent)
{
}

ThreadsSpinBox::~ThreadsSpinBox() {
}

void ThreadsSpinBox::stepBy(int steps) {
    int val = value();

    while (steps > 0) {
        val *= 2;
        steps--;
    }

    while (steps < 0) {
        val /= 2;
        steps++;
    }

    setValue(val);
}
