#!/usr/bin/env python3
"""
File: send_images.py
Description: Host UART image transmitter & Vivado co-simulation stream generator
             for the Nexys 4 DDR FPGA-Based Image Motion Detection & Speed
             Estimation System.

Packet Protocol (19,207 bytes per frame @ 115,200 baud, 8N1):
  Byte 0         : 0xA5 (Start-of-Packet sync marker)
  Byte 1         : image_id (0 = Background, 1 = Frame 1, 2 = Frame 2)
  Bytes 2..3     : elapsed_time_ms (16-bit big-endian unsigned)
  Bytes 4..5     : um_per_px       (16-bit big-endian unsigned)
  Bytes 6..19205 : 160x120 = 19,200 grayscale pixels (row-major)
  Byte 19206     : XOR checksum of Bytes 1..19205
"""

import argparse
import struct
import sys
import time
from pathlib import Path

try:
    import numpy as np
    from PIL import Image, ImageDraw
except ImportError:
    print("ERROR: Pillow and NumPy are required. Run: py -m pip install pillow numpy")
    sys.exit(1)

IMG_W = 160
IMG_H = 120
IMG_BYTES = IMG_W * IMG_H  # 19,200 bytes
SYNC_BYTE = 0xA5


def load_grayscale_160x120(image_path: str) -> bytes:
    """Load an image file, convert to 8-bit grayscale, and resize to 160x120."""
    img = Image.open(image_path).convert("L").resize((IMG_W, IMG_H), Image.Resampling.BILINEAR)
    arr = np.asarray(img, dtype=np.uint8)
    return arr.tobytes()


def generate_demo_frames() -> tuple[bytes, bytes, bytes]:
    """
    Generate synthetic 160x120 test frames:
      - Background: uniform road surface (intensity = 40)
      - Frame 1   : bright vehicle block (intensity = 220) centered at x = 35, y = 60
      - Frame 2   : bright vehicle block (intensity = 220) centered at x = 95, y = 60
      Displacement dx = 60 pixels.
      With um_per_px = 25000 (2.5 cm/px) and dt = 100 ms -> 54.0 km/h (OVERSPEED > 40.0).
      With um_per_px = 25000 (2.5 cm/px) and dt = 200 ms -> 27.0 km/h (NORMAL <= 40.0).
    """
    bg = Image.new("L", (IMG_W, IMG_H), 40)

    f1 = bg.copy()
    draw1 = ImageDraw.Draw(f1)
    draw1.rectangle([25, 50, 45, 70], fill=220)  # 21x21 px, center (35, 60)

    f2 = bg.copy()
    draw2 = ImageDraw.Draw(f2)
    draw2.rectangle([85, 50, 105, 70], fill=220)  # 21x21 px, center (95, 60)

    return bg.tobytes(), f1.tobytes(), f2.tobytes()


def build_packet(img_id: int, dt_ms: int, um_per_px: int, pixel_bytes: bytes) -> bytes:
    """Build a 19,207-byte framed UART packet with XOR checksum."""
    if len(pixel_bytes) != IMG_BYTES:
        raise ValueError(f"Expected {IMG_BYTES} bytes, got {len(pixel_bytes)}")
    if not (0 <= img_id <= 2):
        raise ValueError("img_id must be 0 (BG), 1 (Frame 1), or 2 (Frame 2)")

    header_body = struct.pack(">BHH", img_id, dt_ms & 0xFFFF, um_per_px & 0xFFFF)
    body = header_body + pixel_bytes

    checksum = 0
    for b in body:
        checksum ^= b

    return bytes([SYNC_BYTE]) + body + bytes([checksum])


def dump_uart_mem(
    out_path: str,
    bg_bytes: bytes,
    f1_bytes: bytes,
    f2_bytes: bytes,
    dt_ms: int,
    um_per_px: int,
) -> None:
    """Export the exact 3-packet UART stream (57,621 hex bytes) for Vivado $readmemh."""
    pkts = (
        build_packet(0, dt_ms, um_per_px, bg_bytes)
        + build_packet(1, dt_ms, um_per_px, f1_bytes)
        + build_packet(2, dt_ms, um_per_px, f2_bytes)
    )
    out_file = Path(out_path).resolve()
    with open(out_file, "w", encoding="ascii") as f:
        for b in pkts:
            f.write(f"{b:02X}\n")
    print(f"Exported {len(pkts):,} UART bytes to: {out_file}")
    print(f"  Parameters -> dt = {dt_ms} ms, scale = {um_per_px} um/px")
    print("  Ready for Vivado tb_python_cosim ($readmemh).")


def transmit_sequence(
    port: str,
    baud: int,
    bg_bytes: bytes,
    f1_bytes: bytes,
    f2_bytes: bytes,
    dt_ms: int,
    um_per_px: int,
    inter_frame_delay: float = 0.25,
) -> None:
    """Transmit Background, Frame 1, and Frame 2 over UART to the Nexys 4 DDR."""
    try:
        import serial
    except ImportError:
        print("ERROR: pyserial is not installed. Run: py -m pip install pyserial")
        sys.exit(1)

    frames = [
        (0, "Background (ID 0)", bg_bytes),
        (1, "Frame 1    (ID 1)", f1_bytes),
        (2, "Frame 2    (ID 2)", f2_bytes),
    ]

    print(f"Opening {port} at {baud} baud (8N1)...")
    with serial.Serial(
        port=port,
        baudrate=baud,
        bytesize=serial.EIGHTBITS,
        parity=serial.PARITY_NONE,
        stopbits=serial.STOPBITS_ONE,
        timeout=2.0,
    ) as ser:
        time.sleep(0.2)
        ser.reset_input_buffer()
        ser.reset_output_buffer()

        for img_id, label, payload in frames:
            pkt = build_packet(img_id, dt_ms, um_per_px, payload)
            t0 = time.perf_counter()
            written = ser.write(pkt)
            ser.flush()
            elapsed = time.perf_counter() - t0
            print(
                f"  Sent {label}: {written:,} bytes in {elapsed:.2f} s "
                f"(checksum=0x{pkt[-1]:02X})"
            )
            time.sleep(inter_frame_delay)

    print("\nAll 3 frames transmitted successfully!")
    print(f"  Parameters sent -> dt = {dt_ms} ms, scale = {um_per_px} um/px")
    print("  Check Nexys 4 DDR 7-segment display, LED[0] overspeed alert, and VGA monitor.")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Send Background, Frame 1, and Frame 2 to Nexys 4 DDR or export for Vivado simulation."
    )
    parser.add_argument("--port", help="Serial COM port (e.g., COM4) for hardware mode")
    parser.add_argument("--dump-mem", help="Export hex byte stream file (e.g., uart_stream.mem) for Vivado simulation")
    parser.add_argument("--baud", type=int, default=115200, help="UART baud rate (default: 115200)")
    parser.add_argument("--bg", help="Path to Background image")
    parser.add_argument("--f1", help="Path to Frame 1 image")
    parser.add_argument("--f2", help="Path to Frame 2 image")
    parser.add_argument(
        "--demo",
        action="store_true",
        help="Generate synthetic test frames (dx=60 px) instead of loading image files",
    )
    parser.add_argument(
        "--dt-ms",
        type=int,
        default=100,
        help="Elapsed time between Frame 1 and Frame 2 in ms (default: 100)",
    )
    parser.add_argument(
        "--um-per-px",
        type=int,
        default=25000,
        help="Physical pixel calibration in micrometers/pixel (default: 25000 = 2.5 cm/px)",
    )

    args = parser.parse_args()

    if not args.port and not args.dump_mem:
        parser.error("Specify either --port COMx (for FPGA board) or --dump-mem uart_stream.mem (for Vivado sim).")

    if args.demo:
        print("Generating synthetic 160x120 test frames (dx = 60 px)...")
        bg_bytes, f1_bytes, f2_bytes = generate_demo_frames()
    else:
        if not (args.bg and args.f1 and args.f2):
            parser.error("Provide --bg, --f1, and --f2 image paths, or use --demo.")
        for p in (args.bg, args.f1, args.f2):
            if not Path(p).is_file():
                parser.error(f"Image file not found: {p}")
        bg_bytes = load_grayscale_160x120(args.bg)
        f1_bytes = load_grayscale_160x120(args.f1)
        f2_bytes = load_grayscale_160x120(args.f2)

    if args.dump_mem:
        dump_uart_mem(
            out_path=args.dump_mem,
            bg_bytes=bg_bytes,
            f1_bytes=f1_bytes,
            f2_bytes=f2_bytes,
            dt_ms=args.dt_ms,
            um_per_px=args.um_per_px,
        )

    if args.port:
        transmit_sequence(
            port=args.port,
            baud=args.baud,
            bg_bytes=bg_bytes,
            f1_bytes=f1_bytes,
            f2_bytes=f2_bytes,
            dt_ms=args.dt_ms,
            um_per_px=args.um_per_px,
        )


if __name__ == "__main__":
    main()