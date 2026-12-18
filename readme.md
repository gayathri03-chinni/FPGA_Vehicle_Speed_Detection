# FPGA-Based Vehicle Motion Detection and Speed Estimation

An FPGA-based image-processing system developed using Verilog HDL and implemented on the  Nexys 4 DDR development board, featuring the Xilinx Artix-7 XC7A100T FPGA.

The system processes grayscale image sequences transferred from a PC through UART, detects moving objects, tracks their positions, estimates their speed using fixed-point arithmetic, and identifies overspeed conditions against a configurable threshold of 40 km/h.

## 1. Project Overview

This project implements an FPGA-based vehicle motion detection and speed estimation system using a modular RTL architecture.

The FPGA processing pipeline includes:

- Grayscale image acquisition and storage.
- Background subtraction and frame differencing.
- Foreground detection using pixel-intensity thresholding.
- 8-connected component labelling.
- Object tracking across consecutive frames.
- Fixed-point speed computation.
- Overspeed detection using a 40 km/h threshold.

## 2. Hardware and Software Requirements

### Hardware

| Component | Specification |
|---|---|
| FPGA Board | Digilent Nexys 4 DDR |
| FPGA Device | Xilinx Artix-7 XC7A100T-CSG324-1 |
| System Clock | 100 MHz |
| Communication | UART |
| Outputs | LEDs and seven-segment display |

### Software and Development Tools

- Xilinx Vivado 
- Verilog HDL
- Python 3.x

## 3. System Architecture and Processing Flow

The system consists of the following processing stages.

### 3.1 Image Preprocessing

Python scripts prepare the input image sequences before FPGA processing.

The preprocessing workflow includes:

- Loading selected input images.
- Converting images into 8-bit grayscale format.
- Resizing images to 160 × 120 pixels.
- Preparing the required background and subsequent frames.
- Generating memory initialization files for FPGA image storage.
- Preparing image data for UART-based transfer.

The generated `.mem` files are used as input data for simulation and FPGA processing.

### 3.2 UART-Based Frame Acquisition

The UART interface enables image data transfer between the PC and FPGA.

**Communication configuration:**

| Parameter | Value |
| Baud Rate | 115200 |
| Data Bits | 8 |
| Parity | None |
| Stop Bits | 1 |

The UART receiver accepts incoming data, while the packet parser extracts frame information. The frame acquisition logic stores the received pixel data in image memory.

### 3.3 Frame Differencing and Motion Detection

The FPGA compares the current frame with the reference background frame to identify moving regions.

For each pixel, the absolute intensity difference is calculated:

\[
D(x,y)=|I(x,y)-B(x,y)|
\]

Where:

- \(I(x,y)\) represents the current frame pixel.
- \(B(x,y)\) represents the corresponding background pixel.
- \(D(x,y)\) represents the absolute pixel difference.

A pixel is classified as foreground when its intensity difference exceeds the configured threshold.

This operation generates a binary foreground representation for subsequent object analysis.

### 3.4 Connected-Component Labelling

The foreground pixels are processed using **8-connected component labelling (CCL)**.

The algorithm identifies connected foreground regions by considering horizontal, vertical, and diagonal pixel neighbours.

This allows the system to group foreground pixels into individual detected components and extract their spatial information for tracking.

### 3.5 Object Tracking

The multi-object tracking module processes detected components across consecutive frames.

Object position information is used to associate detections between frames and estimate object displacement.

This provides the positional information required by the speed estimation stage.

### 3.6 Fixed-Point Speed Estimation

The speed estimation stage uses object displacement, spatial scaling, and elapsed time between frames.
Fixed-point arithmetic is used to perform the speed calculation in hardware.

A sequential division unit performs the division operation over multiple clock cycles.
The estimated speed is compared against the configured overspeed threshold:

\[
v_{\text{threshold}}=40\text{ km/h}
\]

An overspeed indication is generated when the estimated speed exceeds the threshold.

**Note:** The accuracy of real-world speed estimation depends on spatial calibration, frame timestamps, object association, and camera perspective.

### 3.7 Output Display

The output stage provides visual feedback through the available display interfaces.
- The seven-segment display presents the estimated speed.
- LEDs indicate system or overspeed status.

## 4. Image Input and Data Format

The system operates on grayscale image data.

| Parameter | Value |
|---|---|
| Image Width | 160 pixels |
| Image Height | 120 pixels |
| Pixel Depth | 8 bits |
| Pixels per Frame | 19,200 |
| Image Format | Grayscale |
| Input Method | Python preprocessing / UART transfer |

The Python preprocessing workflow prepares the required reference and subsequent frames. The corresponding memory files are generated for FPGA processing.

## 5. FPGA Implementation and Results

The design targets the Digilent Nexys 4 DDR development board with the Xilinx Artix-7 XC7A100T FPGA.

The primary system clock is 100 MHz. A Clocking Wizard IP generates a 25 MHz pixel clock for VGA timing.

### 6.1 Post-Synthesis Resource Utilization

The following figures were obtained from the Vivado synthesis report.

| FPGA Resource | Used | Device Utilization |
|---|---:|---:|
| Slice LUTs | 1,087 | 1.71% |
| Slice Registers | 1,045 | 0.82% |
| BRAM Tiles | 28 | 20.74% |
| DSP48E1 | 2 | 0.83% |

### 6.2 Post-Route Timing Results

The following results were obtained from the Vivado post-route timing analysis.

| Timing Parameter | Result |
|---|---:|
| Primary Clock | 100 MHz |
| Clock Period | 10 ns |
| Worst Negative Slack (WNS) | +0.054 ns |
| Worst Hold Slack (WHS) | +0.122 ns |
| Failing Setup Endpoints | 0 |
| Failing Hold Endpoints | 0 |

The design met the reported internal setup and hold timing requirements at the 100 MHz primary clock.

## 7. Running the Project

### Step 1: Set Up the Environment

Install:

- Xilinx Vivado 2025.2
- Python 3.x
Install the required Python libraries:

```bash
pip install pillow pyserial
```

### Step 2: Prepare Input Images

Place the selected input images in the input image directory.

Configure the preprocessing script with the appropriate input and output paths.

### Step 3: Generate Memory Files

Execute the Python preprocessing script:

```bash
python frame_preprocessing.py
```

The script prepares the grayscale image data and generates the required `.mem` files.

Verify the generated image dimensions and memory file paths.

### Step 4: Configure the Vivado Project

Create a Vivado project targeting:

```text
Board: Digilent Nexys 4 DDR
Device: XC7A100T-CSG324-1
```

Add the RTL source files and XDC constraints.

Import the Clocking Wizard IP configuration and ensure the generated IP is available to the project.

### Step 5: Run Simulation

Compile the RTL design and testbenches.

Open simulation waveforms  to inspect module operation and debug the design.

### Step 6: Run FPGA Implementation

Execute the following stages in Vivado:

1. RTL elaboration.
2. Synthesis.
3. Implementation.
4. Timing analysis.
5. Bitstream generation.

### Step 7: Program the FPGA

Connect the Nexys 4 DDR board to the PC.

Program the FPGA using the generated bitstream and configure the UART communication interface.

### Step 8: Test the System

Transfer the prepared image data and examine the detection, tracking, speed estimation, and display outputs.

## 9. Key Features

- Modular Verilog RTL architecture.
- Python-based grayscale image preprocessing.
- UART-based image data transfer.
- Background subtraction and frame differencing.
- 8-connected component labelling.
- Multi-object tracking.
- Fixed-point speed computation.
- Sequential division hardware.
- Configurable 40 km/h overspeed threshold.
- FPGA resource utilization and post-route timing analysis.

## 10. Limitations

- The system processes prepared image sequences rather than a live camera stream.
- Motion detection performance depends on the selected background and intensity threshold.
- Object tracking can be affected by overlapping or merging foreground regions.
- Speed accuracy depends on spatial calibration and accurate timestamps.
- Camera perspective and environmental changes can affect measurement accuracy.
- External I/O timing constraints require further completion.

## 11. Future Improvements

- Live camera-based image acquisition.
- Improved foreground segmentation and noise filtering.
- More robust multi-object tracking.
- Perspective-aware spatial calibration.
- Optimization of image-processing throughput and memory bandwidth.
- Further reduction of FPGA resource utilization and critical-path delay.
- Validation against calibrated real-world vehicle-speed measurements.

---

**Technologies:** Verilog HDL | Python | Xilinx Vivado 2025.2 

**Target Platform:** Digilent Nexys 4 DDR — Xilinx Artix-7 XC7A100T


<img width="752" height="657" alt="image" src="https://github.com/user-attachments/assets/13e1499d-165d-4b12-8bba-0cd17a6d6349" />
