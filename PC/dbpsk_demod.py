#!/usr/bin/env python3
# -*- coding: utf-8 -*-

#
# SPDX-License-Identifier: GPL-3.0
#
# GNU Radio Python Flow Graph
# Title: DBPSK demodulator
# Description: Turns a DBPSK WAV back into bits, one per byte, for read_frame.py
# GNU Radio version: 3.10.12.0

from gnuradio import analog
from gnuradio import blocks
from gnuradio import digital
from gnuradio import filter
from gnuradio import gr
from gnuradio.filter import firdes
from gnuradio.fft import window
import sys
import signal
from argparse import ArgumentParser
from gnuradio.eng_arg import eng_float, intx
from gnuradio import eng_notation
import threading




class dbpsk_demod(gr.top_block):

    def __init__(self):
        gr.top_block.__init__(self, "DBPSK demodulator", catch_exceptions=True)
        self.flowgraph_started = threading.Event()

        ##################################################
        # Variables
        ##################################################
        self.samp_rate = samp_rate = 48000
        self.out_file = out_file = 'rx_bits.bin'
        self.in_file = in_file = 'frame.wav'
        self.fc = fc = 10700

        ##################################################
        # Blocks
        ##################################################

        self.sync = digital.symbol_sync_cc(
            digital.TED_MUELLER_AND_MULLER,
            4,
            0.045,
            1.0,
            1.0,
            1.5,
            1,
            digital.constellation_bpsk().base(),
            digital.IR_MMSE_8TAP,
            128,
            [])
        self.src = blocks.wavfile_source(in_file, False)
        self.slicer = digital.binary_slicer_fb()
        self.sink = blocks.file_sink(gr.sizeof_char*1, out_file, False)
        self.sink.set_unbuffered(False)
        self.neg = blocks.multiply_const_ff(-1, 1)
        self.mix = blocks.multiply_vcc(1)
        self.lo = analog.sig_source_c(samp_rate, analog.GR_COS_WAVE, (-fc), 1, 0, 0)
        self.f2c = blocks.float_to_complex(1)
        self.dph = digital.diff_phasor_cc()
        self.dec = blocks.keep_one_in_n(gr.sizeof_gr_complex*1, 8)
        self.c2r = blocks.complex_to_real(1)
        self.avg = blocks.moving_average_cc(32, 1/32, 4000, 1)


        ##################################################
        # Connections
        ##################################################
        self.connect((self.avg, 0), (self.dec, 0))
        self.connect((self.c2r, 0), (self.neg, 0))
        self.connect((self.dec, 0), (self.sync, 0))
        self.connect((self.dph, 0), (self.c2r, 0))
        self.connect((self.f2c, 0), (self.mix, 0))
        self.connect((self.lo, 0), (self.mix, 1))
        self.connect((self.mix, 0), (self.avg, 0))
        self.connect((self.neg, 0), (self.slicer, 0))
        self.connect((self.slicer, 0), (self.sink, 0))
        self.connect((self.src, 0), (self.f2c, 0))
        self.connect((self.sync, 0), (self.dph, 0))


    def get_samp_rate(self):
        return self.samp_rate

    def set_samp_rate(self, samp_rate):
        self.samp_rate = samp_rate
        self.lo.set_sampling_freq(self.samp_rate)

    def get_out_file(self):
        return self.out_file

    def set_out_file(self, out_file):
        self.out_file = out_file
        self.sink.open(self.out_file)

    def get_in_file(self):
        return self.in_file

    def set_in_file(self, in_file):
        self.in_file = in_file

    def get_fc(self):
        return self.fc

    def set_fc(self, fc):
        self.fc = fc
        self.lo.set_frequency((-self.fc))




def main(top_block_cls=dbpsk_demod, options=None):
    tb = top_block_cls()

    def sig_handler(sig=None, frame=None):
        tb.stop()
        tb.wait()

        sys.exit(0)

    signal.signal(signal.SIGINT, sig_handler)
    signal.signal(signal.SIGTERM, sig_handler)

    tb.start()
    tb.flowgraph_started.set()

    tb.wait()


if __name__ == '__main__':
    main()
