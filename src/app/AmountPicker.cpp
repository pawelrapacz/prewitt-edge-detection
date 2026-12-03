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

#include "AmountPicker.h"
#include "ui_AmountPicker.h"

#include <QWidget>
#include <QPoint>
#include <QSize>
#include <QCursor>

AmountPicker::AmountPicker(QWidget *parent)
    : QWidget(parent), _ui(new Ui::AmountPicker)
{
    _ui->setupUi(this);

    _ui->spinBox->setDecimals(3);
    _ui->spinBox->setSingleStep(0.5);

    _ui->slider->setRange(1000, 10000);
    _ui->spinBox->setRange(1, 10);
    
    connect(_ui->slider, &QSlider::actionTriggered, this, &AmountPicker::sliderToClickPosition);
    connect(_ui->slider, &QSlider::valueChanged, this, [this] (int val) {
        _ui->spinBox->setValue(val / 1000.0);
    });

    connect(_ui->spinBox, &QDoubleSpinBox::valueChanged, this, [this] (double val) {
        _ui->slider->setValue(val * 1000);
    });
}

AmountPicker::~AmountPicker() {
    delete _ui;
}

double AmountPicker::value() const {
    return _ui->spinBox->value();
}

void AmountPicker::sliderToClickPosition(int action) {
    if(action == QAbstractSlider::SliderPageStepAdd || action == QAbstractSlider::SliderPageStepSub){
        QPoint pos = _ui->slider->mapFromGlobal(QCursor::pos());
        QSize size = _ui->slider->size();
        float ratio = pos.x() / (float)size.width();
        int sliderRange = _ui->slider->maximum() - _ui->slider->minimum();
        int sliderPosUnderMouse = _ui->slider->minimum() + sliderRange * ratio;
        _ui->slider->setValue(sliderPosUnderMouse);
    }
}