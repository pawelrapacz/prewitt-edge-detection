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

#include <QWidget>

QT_BEGIN_NAMESPACE
namespace Ui {
    class AmountPicker;
}
QT_END_NAMESPACE

class AmountPicker : public QWidget {
    Q_OBJECT

public:
    explicit AmountPicker(QWidget *parent = nullptr);
    ~AmountPicker();

    double value() const;

private slots:
    void sliderToClickPosition(int action);

private:
    Ui::AmountPicker *_ui = nullptr;
};
