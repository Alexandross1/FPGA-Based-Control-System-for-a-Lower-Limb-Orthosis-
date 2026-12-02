# FPGA-Based Control System for a Lower Limb Orthosis

This project focuses on the design and implementation of an FPGA-based control system for a lower limb orthosis. The system uses an incremental optical encoder to measure angular position and a servo motor to control the movement of the orthosis.

## Implemented Features

- **Encoder Decoding:** Implemented logic to process quadrature encoder signals (A and B), determine rotation direction and track angular position.
- **Invalid Transition Handling:** Implemented validation to detect and reject invalid encoder state transitions.
- **Angular Position Calculation:** Developed logic to calculate angular position based on encoder readings.
- **Servo Motor Control:** Implemented an FSM-based control algorithm to manage servo motor positioning.
- **PWM Generation:** Developed dynamic PWM signal generation to control the servo motor position.

## Hardware and Tools

- FPGA development board based on Intel (Altera) Cyclone IV
- Incremental optical encoder (720 pulses per revolution, A/B/Z outputs)
- SG90 and HITEC HS-805BB servo motor
- Voltage divider (10 kΩ and 20 kΩ resistors)
- Intel Quartus Prime
- Visual Studio Code

## Testing

The system was tested on a gait-training device designed for children learning to walk. The PWM parameters were adapted to meet the requirements of the HITEC HS-805BB servo motor installed in the device.
