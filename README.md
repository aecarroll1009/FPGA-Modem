# FPGA Modem

A DBPSK voice link with the receiver in SystemVerilog on a DE1-SoC. A PC compresses a short
voice recording, frames it, and modulates it onto a 10.7 kHz audio carrier at 1500 baud. The
modulated audio is played into the board's Mic In jack. The FPGA down-converts it with a CORDIC
mixer, recovers symbol timing, detects the bits differentially, deframes the payload into
on-chip RAM, and plays the decoded voice out Line Out. A VGA display plots the received signal
at three points in the chain.

## How it works

```mermaid
flowchart LR
    subgraph pc["PC"]
        rec["voice.wav"] --> mf["make_frame.py<br/>4 kHz mu-law + header"]
        mf --> mod["dbpsk_mod.py<br/>DBPSK, 1500 baud, 10.7 kHz"]
    end
    mod -- "frame.wav into Mic In" --> codec
    subgraph fpga["DE1-SoC"]
        codec["audio_codec<br/>48 kS/s"] --> sa["sample_adapter<br/>gain, 24 to 16 bit"]
        sa --> rx["rx_top<br/>CORDIC mixer, 32-tap average, decimate by 8"]
        rx --> st["symbol_timing<br/>1 of 4 samples"]
        st --> dd["diff_detector"]
        dd --> df["deframer"]
        df --> ram[("audio_ram<br/>16K x 8")]
        ram --> ap["audio_player<br/>mu-law to PCM"]
        ap --> out["Line Out"]
        sa -. "input" .-> dm["display_mux"]
        st -. "symbols" .-> dm
        dd -. "detector" .-> dm
        dm --> vga["plotter + VGA_framebuffer"]
    end
```

| Stage | File | What it does |
|---|---|---|
| Codec | `Audio/` | WM8731 setup over I2C, Mic In with +20 dB boost, 48 kS/s. `clock_generator.v` makes a 12.288 MHz `AUD_XCK` from `CLOCK2_50`. |
| Sample adapter | `RX/sample_adapter.sv` | Takes the left channel, applies a gain of 1 to 8 from `SW[3:2]`, and clamps to 16 bits. |
| Mixer | `CORDIC/mixer_core.sv`, `cordic_core.sv` | A 24-bit phase accumulator steps the angle each sample. A quadrant swap plus a 16-step iterative CORDIC rotates the sample back by that angle, so the NCO and mixer are one block. 18 clocks per sample at 50 MHz. |
| Filter | `FIR/FIR_filter.sv` | A 32-sample moving average on I and Q. 32 samples is one symbol at 48 kS/s and 1500 baud, so it acts as a matched filter for the rectangular pulses. |
| Decimator | `FIR/decimate.sv` | Keeps every 8th sample, 48 kS/s to 6 kS/s, which is 4 samples per symbol. |
| Symbol timing | `RX/symbol_timing.sv` | Keeps 1 of every 4 samples. It compares the power of the samples on either side of the kept one, and after 16 net votes one way it moves the pick by one sample. |
| Detector | `RX/diff_detector.sv` | The bit is the sign of `I*I' + Q*Q'` against the previous symbol, so no carrier phase lock is needed. |
| Deframer | `RX/deframer.sv` | Hunts for the sync word, reads the length, and writes payload bytes to RAM. |
| Payload RAM | `Memory/audio_ram.v` | 16384 x 8 single-port RAM, readable over JTAG with the In-System Memory Content Editor (instance `AUD`). |
| Player | `Audio/audio_player.sv` | Expands each mu-law byte to 16-bit PCM and writes it 12 times, playing 4 kHz audio at 48 kS/s. |
| Display | `VGA/` | 640 x 480, 1-bit framebuffer. A scope trace of the input, or I/Q plots of the symbols and the detector output. |

Differential detection tolerates a carrier offset as long as the phase drift per symbol stays
well under 90 degrees, which is 375 Hz at 1500 baud. On the board, a transmitter at 10.5 kHz
still decoded against the receiver's 10.7 kHz LO.

### Frame format

Built by `PC/make_frame.py` and parsed by `RX/deframer.sv`. Bytes are sent most significant bit
first.

| Field | Size | Contents |
|---|---|---|
| Preamble | 32 bytes | `0xFF`. With DBPSK every symbol flips phase, which gives the symbol timing loop something to lock to. |
| Sync word | 4 bytes | `1A CF FC 1D` |
| Length | 2 bytes | Payload length in bytes, high byte first, at most 16383 |
| Payload | length bytes | 4 kHz, 8-bit G.711 mu-law audio, up to about 4.1 s |
| Tail | 4 bytes | `0x00`, flushes the last bits through the filters |

At 1500 baud a full 16383-byte payload takes about 88 s to send.

## Running it

### Make a transmission

Needs Python with numpy and scipy, and GNU Radio 3.10 (for example radioconda) for the
modulator. The flowgraphs read and write fixed file names in `PC/`, so run them from there.

```
cd PC
python make_frame.py voice.wav -o frame.bin   # any WAV, trimmed to 4.1 s
python dbpsk_mod.py                           # frame.bin -> frame.wav, 48 kHz mono
```

`dbpsk_demod.py` is a software version of the same receive chain. It turns `frame.wav` into
`rx_bits.bin`, and `read_frame.py` turns that back into audio and compares it with the sent frame:

```
python dbpsk_demod.py
python read_frame.py rx_bits.bin --expect frame.bin
```

The `.grc` files open in GNU Radio Companion.

### Build and program the board

Open `DE1_SoC.qpf` in Quartus Prime Lite 17.0, compile, and program with
`ProgramTheDE1_SoC.cdf`, or from the command line:

```
quartus_sh --flow compile DE1_SoC
quartus_pgm -c "DE-SoC [USB-1]" ProgramTheDE1_SoC.cdf
```

### Receive

1. Connect the PC's audio output to Mic In and a speaker to Line Out.
2. Press `KEY[3]` to arm the receiver. The HEX displays read `SEArCH`.
3. Play `frame.wav`. Set `SW[3:2]` so the level bar on `LEDR[7:0]` is high without lighting
   `LEDR[8]`. The display reads `rECEI` once the sync word is found and `donE` when the
   payload is in RAM.
4. Press `KEY[2]` to play the received audio out Line Out.

| Control | Function |
|---|---|
| `KEY[0]` | Reset |
| `KEY[2]` | Play the received payload, ignored until a frame is done |
| `KEY[3]` | Arm the deframer to search for a new frame |
| `SW[1:0]` | VGA view: 0 input scope, 1 symbol I/Q, 2 detector output I/Q, 3 detector I scope |
| `SW[3:2]` | Input gain: 1, 2, 4, or 8 |
| `SW[9]` | Clear the screen, keeping the axes |
| `HEX5`-`HEX0` | Receiver state: `IdLE`, `SEArCH`, `rECEI`, `donE` |
| `LEDR[7:0]` | Input level, 6 dB per LED |
| `LEDR[8]` | Input clipping |
| `LEDR[9]` | Codec is delivering 47 to 49 kS/s |

Over JTAG, the In-System Sources and Probes instance `RATE` reports the measured codec sample
rate, and the In-System Memory Content Editor instance `AUD` reads the received payload.

## Simulation

Testbenches sit next to the modules they test, as `<module>_tb.sv`. The receive chain, audio,
IO, framebuffer, and screen clear benches check their own results, and `run_tb.sh` runs them
with Icarus Verilog:

```
./run_tb.sh             # all of them
./run_tb.sh deframer    # one
```

The `display_mux`, `line_drawer`, `plotter`, and `rate_meter` benches are for viewing waveforms.

`DE1_SoC_tb.sv` simulates the whole board: it drives a short DBPSK frame into the codec's
serial interface, checks the HEX states, the bytes written to RAM, the VGA writes, the
level meter, and the samples played out Line Out. Run it in ModelSim:

```
vsim -do DE1_SoC.do
```

### Bit-accurate model

`Model/modem_model.py` is a Python copy of the receive chain with adjustable bit widths, used to
choose the widths for a Tiny Tapeout version. It needs numpy.

```
cd Model
python check_rtl.py       # checks it gives the same numbers as the RTL, needs Icarus Verilog
python sweep.py           # bit error rates of the chip candidates
python sweep.py widths    # the effect of each width on its own
```

## Resources

Quartus Prime Lite 17.0, Cyclone V 5CSEMA5F31C6, slow 1100 mV 85 C model:

| | |
|---|---|
| Logic | 1,382 ALMs (4%) |
| Registers | 2,353 |
| Block memory | 446,848 bits (11%), mostly the 307,200-bit framebuffer and the 131,072-bit payload RAM |
| DSP blocks | 4 |
| PLLs | 1, for the codec clock |
| `CLOCK_50` Fmax | 83.31 MHz, +7.997 ns setup slack at 50 MHz |

## Layout

```
DE1_SoC.sv          top level
rx_top.sv           mixer, filters, and decimator
Audio/              codec interface, configuration, clock, and audio_player
CORDIC/             cordic_core and mixer_core
FIR/                moving average and decimator
RX/                 sample_adapter, symbol_timing, diff_detector, deframer
Memory/             payload RAM and its port mux
IO/                 HEX status, level meter, rate meter, key synchronizers
VGA/                framebuffer, line drawer, plotter, display_mux
PC/                 framing, GNU Radio modulator and demodulator
Model/              bit-accurate Python model of the receive chain
TinyTapeout/        smaller version of the receive chain for a one-tile Tiny Tapeout chip
```
